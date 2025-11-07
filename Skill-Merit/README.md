# Decentralized Skill Verification Contract

A peer-to-peer credential validation system built on the Stacks blockchain that enables transparent skill assessment through consensus-based evaluation.

## Overview

This smart contract implements a decentralized platform where users can earn verifiable competency credentials through peer evaluation. Evaluators build reputation through accurate assessments, creating a trustworthy skill verification ecosystem without centralized authority.

## Key Features

### Consensus-Based Evaluation
- Multiple evaluators assess each candidate to ensure fairness
- Minimum of 3 evaluators required per assessment
- Statistical analysis of score variance to detect outliers
- Reputation system rewards evaluators who align with consensus

### Reputation Management
- Global reputation tracking across all evaluations
- Skill-specific domain reputation for specialized expertise
- Automatic reputation adjustments based on evaluation accuracy
- Penalties for outlier assessments that deviate from consensus

### Transparent Credentialing
- On-chain verification of skills and competencies
- Immutable record of evaluation results
- Public access to evaluation statistics and outcomes
- Candidates can display verified credentials

## Contract Architecture

### Data Structures

**User Profiles**
- Active status indicator
- List of certified skills
- Global reputation score
- Total evaluations given
- Count of outlier evaluations

**Skill Definitions**
- Skill title and detailed description
- Passing score threshold
- Skill category classification
- Unique identifier

**Active Evaluations**
- List of evaluators and their scores
- Certification status
- Block height timestamp
- Statistical metrics (mean, variance)

**Evaluator Skill Reputation**
- Domain-specific reputation score
- Count of evaluations in domain
- Count of consensus evaluations

## Configuration Parameters

### Evaluation Settings
- Minimum evaluators required: 3
- Maximum evaluators allowed: 20
- Passing score threshold: 70 points
- Consensus variance limit: 15 points

### Reputation Parameters
- Reputation reward for consensus: 2 points
- Reputation penalty for outliers: 5 points

## Core Functions

### User Registration

**register-user**
```clarity
(register-user)
```
Registers a new user on the platform with initial profile settings.

### Skill Management

**create-skill** (Admin Only)
```clarity
(create-skill (title (string-ascii 50)) 
              (details (string-ascii 200)) 
              (threshold uint) 
              (category (string-ascii 50)))
```
Creates a new skill definition in the registry. Only the contract owner can execute this function.

Parameters:
- title: Skill name (max 50 characters)
- details: Skill description (max 200 characters)
- threshold: Passing score threshold (1-100)
- category: Skill category classification

### Evaluation Workflow

**request-evaluation**
```clarity
(request-evaluation (skill-id uint))
```
Initiates an evaluation process for a specific skill. The candidate must be registered and cannot have an active evaluation for the same skill.

**submit-evaluation**
```clarity
(submit-evaluation (skill-id uint) 
                   (candidate principal) 
                   (score uint))
```
Submits an evaluation score for a candidate. Evaluators cannot evaluate themselves, and scores must be between 0-100.

**finalize-evaluation**
```clarity
(finalize-evaluation (skill-id uint))
```
Finalizes the evaluation process once the minimum number of evaluators has been reached. This function:
- Calculates final statistics
- Updates evaluator reputations based on consensus
- Determines certification status
- Records final results on-chain

### Read-Only Functions

**get-user-profile**
```clarity
(get-user-profile (user principal))
```
Retrieves complete profile information for a user.

**get-skill-info**
```clarity
(get-skill-info (skill-id uint))
```
Returns details about a specific skill definition.

**get-evaluation-status**
```clarity
(get-evaluation-status (skill-id uint) (candidate principal))
```
Retrieves current status and results of an evaluation.

**get-evaluator-count**
```clarity
(get-evaluator-count (skill-id uint) (candidate principal))
```
Returns the number of evaluators who have submitted scores.

**get-user-reputation**
```clarity
(get-user-reputation (user principal))
```
Returns the global reputation score for a user.

**get-skill-reputation**
```clarity
(get-skill-reputation (user principal) (skill-id uint))
```
Returns domain-specific reputation for a user in a particular skill.

**get-evaluation-details**
```clarity
(get-evaluation-details (skill-id uint) (candidate principal))
```
Returns comprehensive evaluation analytics including all scores and statistics.

## Reputation System

### How Reputation Works

Evaluators earn or lose reputation based on how their scores align with the consensus:

**Consensus Evaluation**
- Score within 15 points of the mean
- Earns 2 reputation points
- Increases consensus evaluation count

**Outlier Evaluation**
- Score deviates more than 15 points from mean
- Loses 5 reputation points
- Increases outlier evaluation count
- Minimum reputation is 0 (cannot go negative)

### Reputation Types

**Global Reputation**
Tracks overall accuracy across all skill domains. Used to identify reliable evaluators.

**Domain Reputation**
Skill-specific reputation indicating expertise in particular areas. Allows evaluation of evaluator credibility within their specialization.

## Statistical Analysis

The contract performs real-time statistical analysis on evaluation scores:

**Mean Calculation**
- Average of all submitted scores
- Used as the consensus benchmark

**Standard Deviation**
- Measures score variance among evaluators
- Helps identify outlier evaluations
- Ensures quality control in assessment process

## Error Codes

- ERR-UNAUTHORIZED-ACCESS (100): User lacks required permissions
- ERR-USER-ALREADY-REGISTERED (101): User already has an active profile
- ERR-USER-NOT-REGISTERED (102): User must register before participating
- ERR-INSUFFICIENT-EVALUATORS (103): Minimum evaluators not reached
- ERR-EVALUATION-EXISTS (104): Evaluation already active or score already submitted
- ERR-MAX-EVALUATORS-REACHED (105): Maximum evaluator limit reached
- ERR-INVALID-SCORE-RANGE (106): Score must be between 0-100
- ERR-SKILL-NOT-FOUND (107): Skill ID does not exist
- ERR-INVALID-INPUT (108): Input validation failed

## Use Cases

### Professional Certification
Organizations can use the platform to verify employee skills through peer assessment, creating transparent and trustworthy credentials.

### Educational Assessment
Educational institutions can implement decentralized skill verification for students, reducing administrative overhead and increasing credibility.

### Freelance Marketplaces
Platforms can integrate this contract to verify freelancer competencies, helping clients make informed hiring decisions.

### Community Skill Sharing
Communities can create skill verification systems without centralized authority, enabling peer-to-peer learning validation.

## Security Considerations

### Access Control
- Only contract owner can create skills
- Users cannot evaluate themselves
- Evaluators must be registered users
- One evaluation per evaluator per candidate

### Data Validation
- All inputs validated for type and range
- String length limits enforced
- Score bounds checked (0-100)
- List size constraints prevent overflow

### Reputation Integrity
- Reputation cannot go below zero
- Statistical methods detect manipulation
- Consensus mechanisms prevent collusion
- On-chain transparency enables auditing