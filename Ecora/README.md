# Ecora Smart Contract

A comprehensive environmental conservation and carbon offset tracking system built on the Stacks blockchain using Clarity smart contracts.

## Overview

Ecora enables transparent, verifiable environmental conservation initiatives with built-in certification, milestone tracking, and community funding mechanisms. The platform connects conservationists, backers, and certified auditors to ensure accountability in environmental projects.

## Features

### Core Functionality

- **Conservation Initiatives**: Launch and manage environmental projects with funding goals
- **Community Funding**: Support initiatives with STX contributions
- **Milestone Tracking**: Log and verify environmental achievements
- **Certification System**: Third-party auditor verification for completed projects
- **Eco Profiles**: Track user contributions and environmental impact scores
- **Multi-State Workflow**: Draft → Live → Finished → Certified lifecycle

### Key Capabilities

- Transparent fund management with on-chain tracking
- Auditor certification for milestone verification
- Automated eco-score calculation based on contributions
- Emergency system lock mechanism for admin control
- Comprehensive initiative lifecycle management

## Architecture

### Data Structures

#### Conservation Initiatives
Stores project details including coordinator, funding goals, current status, and certification information.

#### Initiative Milestones
Tracks specific environmental achievements with quantities, measurements, and auditor verification.

#### Initiative Backers
Records individual contributions to initiatives with timestamp tracking.

#### Eco Profiles
User profiles tracking display names, eco-scores, contributions, and initiative statistics.

#### Environmental Auditors
Authorization map for approved third-party auditors.

## Contract States

### Initiative States

- **Draft (0)**: Initial state, not yet accepting contributions
- **Live (1)**: Active and accepting contributions
- **Finished (2)**: Completed, ready for certification
- **Certified (3)**: Verified by authorized auditor
- **Declined (4)**: Rejected (future state)

## Public Functions

### Initiative Management

#### `launch-initiative`
```clarity
(launch-initiative (name (string-ascii 100)) 
                   (details (string-ascii 500)) 
                   (eco-type (string-ascii 50)) 
                   (goal-amount uint))
```
Creates a new conservation initiative in draft state.

**Parameters:**
- `name`: Initiative name (max 100 characters)
- `details`: Project description (max 500 characters)
- `eco-type`: Category of environmental work (max 50 characters)
- `goal-amount`: Funding target in microSTX

**Returns:** Initiative ID

#### `make-initiative-live`
```clarity
(make-initiative-live (initiative-id uint))
```
Transitions initiative from draft to live state. Only coordinator can execute.

#### `finish-initiative`
```clarity
(finish-initiative (initiative-id uint))
```
Marks initiative as finished and ready for certification. Only coordinator can execute.

### Funding Functions

#### `support-initiative`
```clarity
(support-initiative (initiative-id uint) (contribution uint))
```
Contribute STX to an active initiative.

**Requirements:**
- Initiative must be in live state
- Contribution must be greater than 0
- Transfers STX from sender to contract

#### `release-funds`
```clarity
(release-funds (initiative-id uint) (amount uint))
```
Withdraw funds from finished initiative. Only coordinator can execute.

**Requirements:**
- Initiative must be finished or certified
- Amount must not exceed current balance
- Transfers STX from contract to coordinator

### Milestone Functions

#### `log-milestone`
```clarity
(log-milestone (initiative-id uint) 
               (achievement (string-ascii 100)) 
               (quantity uint) 
               (measurement (string-ascii 20)))
```
Record an environmental achievement for an initiative.

**Parameters:**
- `achievement`: Description of milestone
- `quantity`: Numerical measure of achievement
- `measurement`: Unit of measurement (e.g., "tons", "hectares")

**Returns:** Milestone ID

#### `certify-milestone`
```clarity
(certify-milestone (initiative-id uint) (milestone-id uint))
```
Verify a milestone as authentic. Only approved auditors can execute.

### Certification Functions

#### `certify-initiative`
```clarity
(certify-initiative (initiative-id uint))
```
Certify a completed initiative. Only approved auditors can execute.

**Requirements:**
- Initiative must be in finished state
- Auditor pays certification fee
- Coordinator receives +10 eco-score points

### Profile Management

#### `register-eco-profile`
```clarity
(register-eco-profile (display-name (string-ascii 100)))
```
Create a user eco-profile for tracking environmental impact.

## Admin Functions

### Auditor Management

#### `approve-auditor`
```clarity
(approve-auditor (auditor principal))
```
Grant auditor privileges to an address. Contract admin only.

#### `revoke-auditor`
```clarity
(revoke-auditor (auditor principal))
```
Remove auditor privileges from an address. Contract admin only.

### System Configuration

#### `update-auditor-fee`
```clarity
(update-auditor-fee (fee uint))
```
Modify certification fee amount. Contract admin only.

**Default:** 1,000,000 microSTX (1 STX)

#### `toggle-system-lock`
```clarity
(toggle-system-lock (locked bool))
```
Emergency function to freeze all contract operations. Contract admin only.

## Read-Only Functions

### Data Queries

#### `get-initiative`
```clarity
(get-initiative (initiative-id uint))
```
Retrieve full initiative details.

#### `get-milestone`
```clarity
(get-milestone (initiative-id uint) (milestone-id uint))
```
Retrieve milestone information.

#### `get-backer-contribution`
```clarity
(get-backer-contribution (initiative-id uint) (backer principal))
```
Check backing amount for specific user.

#### `get-eco-profile`
```clarity
(get-eco-profile (eco-user principal))
```
Retrieve user's environmental profile.

#### `is-approved-auditor`
```clarity
(is-approved-auditor (auditor principal))
```
Check if address has auditor privileges.

#### `get-system-stats`
```clarity
(get-system-stats)
```
Retrieve contract-wide statistics including total initiatives, milestones, and fees.

#### `get-contract-reserves`
```clarity
(get-contract-reserves)
```
Check total STX held by contract.

## Eco-Score System

Users earn eco-score points through various activities:

- **+1 point**: Each contribution to an initiative
- **+5 points**: Completing an initiative as coordinator
- **+10 points**: Receiving certification for an initiative

Eco-scores provide gamification and reputation metrics for environmental impact.

## Error Codes

- `u200`: Admin-only operation
- `u201`: Resource not found
- `u202`: Forbidden action (wrong permissions)
- `u203`: Invalid input value
- `u204`: Duplicate entry
- `u205`: Invalid state for operation
- `u206`: Insufficient balance
- `u207`: System locked

## Usage Example

### Launching an Initiative

```clarity
;; 1. Register eco profile
(contract-call? .ecotracker register-eco-profile "Green Earth Foundation")

;; 2. Launch initiative
(contract-call? .ecotracker launch-initiative 
  "Ocean Cleanup Project"
  "Remove plastic waste from coastal areas in Southeast Asia"
  "Ocean Conservation"
  u100000000) ;; 100 STX goal

;; 3. Make it live
(contract-call? .ecotracker make-initiative-live u1)

;; 4. Supporters contribute
(contract-call? .ecotracker support-initiative u1 u10000000) ;; 10 STX

;; 5. Log milestones
(contract-call? .ecotracker log-milestone 
  u1 
  "Removed plastic from 5km coastline" 
  u500 
  "kilograms")

;; 6. Mark as finished
(contract-call? .ecotracker finish-initiative u1)

;; 7. Auditor certifies (if approved)
(contract-call? .ecotracker certify-initiative u1)

;; 8. Release funds for implementation
(contract-call? .ecotracker release-funds u1 u50000000) ;; 50 STX
```

## Security Considerations

- **Admin Control**: Contract admin has privileged access for auditor management and emergency locks
- **Fund Safety**: STX transfers are atomic and reversible only within function execution
- **State Validation**: Strict state machine prevents invalid transitions
- **Access Control**: Role-based permissions for coordinators, auditors, and admin
- **No Reentrancy**: Uses built-in Clarity protections against reentrancy attacks

## Best Practices

1. **Always register an eco-profile** before launching initiatives
2. **Keep initiatives in draft** until fully planned and ready
3. **Log milestones regularly** for transparency
4. **Seek certification** to boost credibility and eco-score
5. **Release funds incrementally** as milestones complete
6. **Auditors should verify** milestones before certifying initiatives

## Development & Testing

### Prerequisites

- Clarinet CLI for testing
- Stacks wallet for deployment
- STX tokens for transaction fees

### Testing Workflow

```bash
# Run unit tests
clarinet test

# Check contract syntax
clarinet check

# Open console for interactive testing
clarinet console
```

## Deployment

1. Deploy contract to testnet/mainnet using Clarinet
2. Admin should immediately approve initial auditors
3. Configure auditor fee if different from default
4. Announce contract address to community

## Future Enhancements

- NFT minting for certified initiatives
- Automated fund distribution based on milestone completion
- Integration with carbon credit registries
- Multi-signature coordinator support
- Initiative categories and filtering
- Reputation decay over time for inactive users