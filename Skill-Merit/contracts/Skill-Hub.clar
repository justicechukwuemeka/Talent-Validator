;; Decentralized Skill Verification Platform Smart Contract
;; A peer-to-peer credential validation system enabling transparent skill assessment through
;; consensus-based evaluation. Evaluators build reputation through accurate assessments while
;; candidates earn verifiable competency credentials on the Stacks blockchain.

;; Contract administrator with permission to define new skill categories
(define-constant contract-owner tx-sender)

;; Evaluation process configuration parameters
(define-constant min-evaluators-required u3)
(define-constant passing-score-threshold u70)
(define-constant max-evaluators-allowed u20)
(define-constant consensus-variance-limit u15)

;; Reputation scoring parameters
(define-constant reputation-penalty-amount u5)
(define-constant reputation-reward-amount u2)

;; Error constants for operation validation
(define-constant ERR-UNAUTHORIZED-ACCESS (err u100))
(define-constant ERR-USER-ALREADY-REGISTERED (err u101))
(define-constant ERR-USER-NOT-REGISTERED (err u102))
(define-constant ERR-INSUFFICIENT-EVALUATORS (err u103))
(define-constant ERR-EVALUATION-EXISTS (err u104))
(define-constant ERR-MAX-EVALUATORS-REACHED (err u105))
(define-constant ERR-INVALID-SCORE-RANGE (err u106))
(define-constant ERR-SKILL-NOT-FOUND (err u107))
(define-constant ERR-INVALID-INPUT (err u108))

;; User profile data structure tracking achievements and reputation
(define-map user-profiles 
    principal 
    {
        is-active: bool,
        certified-skills: (list 20 uint),
        global-reputation: uint,
        total-evaluations-given: uint,
        outlier-evaluation-count: uint
    }
)

;; Skill-specific evaluator credibility tracking
(define-map evaluator-skill-reputation
    {evaluator: principal, skill-id: uint}
    {
        domain-reputation: uint,
        domain-evaluation-count: uint,
        consensus-evaluation-count: uint
    }
)

;; Skill definition registry with metadata
(define-map skill-definitions 
    uint 
    {
        skill-title: (string-ascii 50),
        skill-details: (string-ascii 200),
        passing-threshold: uint,
        skill-category: (string-ascii 50)
    }
)

;; Active evaluation tracking for candidates
(define-map active-evaluations
    {skill-id: uint, candidate: principal}
    {
        evaluator-list: (list 20 principal),
        score-list: (list 20 uint),
        is-certified: bool,
        started-at-block: uint,
        average-score: uint,
        score-variance: uint
    }
)

;; Auto-incrementing skill identifier
(define-data-var skill-id-counter uint u0)

;; Validates that a skill exists in the registry
(define-private (is-valid-skill (skill-id uint))
    (is-some (map-get? skill-definitions skill-id))
)

;; Validates string is non-empty and within length limit
(define-private (is-valid-long-string (text (string-ascii 200)))
    (and 
        (> (len text) u0)
        (<= (len text) u200)
    )
)

;; Validates standard string length
(define-private (is-valid-short-string (text (string-ascii 50)))
    (and 
        (> (len text) u0)
        (<= (len text) u50)
    )
)

;; Validates skill title format
(define-private (is-valid-skill-title (title (string-ascii 50)))
    (and 
        (> (len title) u0)
        (<= (len title) u50)
    )
)

;; Validates category name format
(define-private (is-valid-category (category (string-ascii 50)))
    (and 
        (> (len category) u0)
        (<= (len category) u50)
    )
)

;; Validates description format
(define-private (is-valid-description (description (string-ascii 200)))
    (and 
        (> (len description) u0)
        (<= (len description) u200)
    )
)

;; Squares a number for statistical calculations
(define-private (square-number (value uint))
    (* value value)
)

;; Calculates arithmetic mean of a list of scores
(define-private (compute-mean (scores (list 20 uint)))
    (let (
        (sum (fold + scores u0))
        (count (len scores))
    )
    (if (> count u0)
        (/ sum count)
        u0
    ))
)

;; Calculates squared deviation from mean
(define-private (squared-deviation (score uint) (mean uint))
    (square-number (if (> score mean) 
        (- score mean)
        (- mean score)
    ))
)

;; Calculates standard deviation for score variance
(define-private (compute-standard-deviation (scores (list 20 uint)) (mean uint))
    (let (
        (count (len scores))
        (deviations (map squared-deviation scores (list count mean)))
        (variance (fold + deviations u0))
    )
    (if (> count u1)
        (integer-sqrt (/ variance (- count u1)))
        u0
    ))
)

;; Integer square root approximation
(define-private (integer-sqrt (number uint))
    (let ((initial-guess (/ number u2)))
        (if (>= initial-guess number)
            u1
            initial-guess
        )
    )
)

;; Updates evaluator reputation based on consensus participation
(define-private (update-evaluator-reputation (evaluator principal) (skill-id uint) (in-consensus bool))
    (begin
        (let (
            (user-profile (unwrap! (map-get? user-profiles evaluator) false))
            (skill-reputation (default-to 
                {domain-reputation: u0, domain-evaluation-count: u0, consensus-evaluation-count: u0}
                (map-get? evaluator-skill-reputation {evaluator: evaluator, skill-id: skill-id})))
        )
            ;; Update global user profile
            (map-set user-profiles evaluator
                (merge user-profile {
                    global-reputation: (if in-consensus
                        (+ (get global-reputation user-profile) reputation-reward-amount)
                        (if (> (get global-reputation user-profile) reputation-penalty-amount)
                            (- (get global-reputation user-profile) reputation-penalty-amount)
                            u0
                        )),
                    total-evaluations-given: (+ (get total-evaluations-given user-profile) u1),
                    outlier-evaluation-count: (if in-consensus
                        (get outlier-evaluation-count user-profile)
                        (+ (get outlier-evaluation-count user-profile) u1)
                    )
                })
            )
            
            ;; Update skill-specific reputation
            (map-set evaluator-skill-reputation
                {evaluator: evaluator, skill-id: skill-id}
                {
                    domain-reputation: (if in-consensus
                        (+ (get domain-reputation skill-reputation) reputation-reward-amount)
                        (if (> (get domain-reputation skill-reputation) reputation-penalty-amount)
                            (- (get domain-reputation skill-reputation) reputation-penalty-amount)
                            u0
                        )),
                    domain-evaluation-count: (+ (get domain-evaluation-count skill-reputation) u1),
                    consensus-evaluation-count: (if in-consensus
                        (+ (get consensus-evaluation-count skill-reputation) u1)
                        (get consensus-evaluation-count skill-reputation)
                    )
                }
            )
        )
        true
    )
)

;; Generates next available skill identifier
(define-private (get-next-skill-id)
    (let ((current-id (var-get skill-id-counter)))
        (var-set skill-id-counter (+ current-id u1))
        current-id
    )
)

;; Determines if evaluator score is within consensus range
(define-private (process-consensus-check (evaluator principal) (score uint) (mean uint) (variance uint) (skill-id uint))
    (let (
        (score-difference (if (> score mean)
            (- score mean)
            (- mean score)
        ))
    )
        (update-evaluator-reputation 
            evaluator 
            skill-id
            (< score-difference consensus-variance-limit)
        )
    )
)

;; Registers a new user on the platform
(define-public (register-user)
    (let ((user tx-sender))
        (asserts! (is-none (map-get? user-profiles user)) ERR-USER-ALREADY-REGISTERED)
        (ok (map-set user-profiles 
            user
            {
                is-active: true,
                certified-skills: (list ),
                global-reputation: u0,
                total-evaluations-given: u0,
                outlier-evaluation-count: u0
            }
        ))
    )
)

;; Creates a new skill definition (admin only)
(define-public (create-skill (title (string-ascii 50)) (details (string-ascii 200)) (threshold uint) (category (string-ascii 50)))
    (let ((new-skill-id (get-next-skill-id)))
        (asserts! (is-eq tx-sender contract-owner) ERR-UNAUTHORIZED-ACCESS)
        (asserts! (is-valid-skill-title title) ERR-INVALID-INPUT)
        (asserts! (is-valid-description details) ERR-INVALID-INPUT)
        (asserts! (is-valid-category category) ERR-INVALID-INPUT)
        (asserts! (<= threshold max-evaluators-allowed) ERR-INVALID-SCORE-RANGE)
        (asserts! (> threshold u0) ERR-INVALID-INPUT)
        
        (ok (map-set skill-definitions 
            new-skill-id
            {
                skill-title: title,
                skill-details: details,
                passing-threshold: threshold,
                skill-category: category
            }
        ))
    )
)

;; Initiates evaluation process for a skill
(define-public (request-evaluation (skill-id uint))
    (let ((candidate tx-sender))
        (asserts! (is-valid-skill skill-id) ERR-SKILL-NOT-FOUND)
        (asserts! (is-some (map-get? user-profiles candidate)) ERR-USER-NOT-REGISTERED)
        (asserts! (is-none (map-get? active-evaluations {skill-id: skill-id, candidate: candidate})) ERR-EVALUATION-EXISTS)
        
        (ok (map-set active-evaluations
            {skill-id: skill-id, candidate: candidate}
            {
                evaluator-list: (list ),
                score-list: (list ),
                is-certified: false,
                started-at-block: block-height,
                average-score: u0,
                score-variance: u0
            }
        ))
    )
)

;; Submits an evaluation score for a candidate
(define-public (submit-evaluation (skill-id uint) (candidate principal) (score uint))
    (let (
        (evaluator tx-sender)
        (evaluation (unwrap! (map-get? active-evaluations {skill-id: skill-id, candidate: candidate}) ERR-USER-NOT-REGISTERED))
        (current-evaluators (get evaluator-list evaluation))
        (current-scores (get score-list evaluation))
        )
        (asserts! (is-valid-skill skill-id) ERR-SKILL-NOT-FOUND)
        (asserts! (is-some (map-get? user-profiles evaluator)) ERR-USER-NOT-REGISTERED)
        (asserts! (not (is-eq evaluator candidate)) ERR-UNAUTHORIZED-ACCESS)
        (asserts! (<= score u100) ERR-INVALID-SCORE-RANGE)
        (asserts! (is-none (index-of current-evaluators evaluator)) ERR-EVALUATION-EXISTS)
        (asserts! (< (len current-evaluators) max-evaluators-allowed) ERR-MAX-EVALUATORS-REACHED)
        
        (asserts! (< (len current-evaluators) u20) ERR-MAX-EVALUATORS-REACHED)
        (asserts! (< (len current-scores) u20) ERR-MAX-EVALUATORS-REACHED)
        
        (let (
            (new-evaluators (unwrap! (as-max-len? (append current-evaluators evaluator) u20) ERR-MAX-EVALUATORS-REACHED))
            (new-scores (unwrap! (as-max-len? (append current-scores score) u20) ERR-MAX-EVALUATORS-REACHED))
            (new-mean (compute-mean new-scores))
        )
            (ok (map-set active-evaluations
                {skill-id: skill-id, candidate: candidate}
                (merge evaluation {
                    evaluator-list: new-evaluators,
                    score-list: new-scores,
                    average-score: new-mean,
                    score-variance: (compute-standard-deviation new-scores new-mean)
                })
            ))
        )
    )
)

;; Finalizes evaluation and determines certification
(define-public (finalize-evaluation (skill-id uint))
    (let (
        (candidate tx-sender)
        (evaluation (unwrap! (map-get? active-evaluations {skill-id: skill-id, candidate: candidate}) ERR-USER-NOT-REGISTERED))
        (final-scores (get score-list evaluation))
        (final-evaluators (get evaluator-list evaluation))
        (final-mean (get average-score evaluation))
        (final-variance (get score-variance evaluation))
        (evaluator-count (len final-evaluators))
        )
        (asserts! (is-valid-skill skill-id) ERR-SKILL-NOT-FOUND)
        (asserts! (>= evaluator-count min-evaluators-required) ERR-INSUFFICIENT-EVALUATORS)
        
        ;; Process reputation updates for all evaluators
        (map process-consensus-check 
            final-evaluators 
            final-scores
            (list evaluator-count final-mean)
            (list evaluator-count final-variance)
            (list evaluator-count skill-id)
        )
        
        ;; Update evaluation with certification result
        (ok (map-set active-evaluations
            {skill-id: skill-id, candidate: candidate}
            (merge evaluation {
                is-certified: (>= final-mean passing-score-threshold)
            })
        ))
    )
)

;; Retrieves user profile information
(define-read-only (get-user-profile (user principal))
    (map-get? user-profiles user)
)

;; Retrieves skill definition details
(define-read-only (get-skill-info (skill-id uint))
    (map-get? skill-definitions skill-id)
)

;; Retrieves evaluation status and results
(define-read-only (get-evaluation-status (skill-id uint) (candidate principal))
    (map-get? active-evaluations {skill-id: skill-id, candidate: candidate})
)

;; Returns number of evaluators for an evaluation
(define-read-only (get-evaluator-count (skill-id uint) (candidate principal))
    (match (map-get? active-evaluations {skill-id: skill-id, candidate: candidate})
        evaluation (len (get evaluator-list evaluation))
        u0
    )
)

;; Returns user's global reputation score
(define-read-only (get-user-reputation (user principal))
    (match (map-get? user-profiles user)
        profile (get global-reputation profile)
        u0
    )
)

;; Returns user's skill-specific reputation
(define-read-only (get-skill-reputation (user principal) (skill-id uint))
    (get domain-reputation (default-to 
        {domain-reputation: u0, domain-evaluation-count: u0, consensus-evaluation-count: u0}
        (map-get? evaluator-skill-reputation {evaluator: user, skill-id: skill-id})))
)

;; Returns complete evaluation analytics
(define-read-only (get-evaluation-details (skill-id uint) (candidate principal))
    (map-get? active-evaluations {skill-id: skill-id, candidate: candidate})
)