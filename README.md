# AutVote

Transparent decision-making contract for decentralized organization governance featuring stake-weighted voting, delegation, and on-chain proposal settlement.

## Table of Contents

- [Overview](#overview)
- [Features](#features)
- [Technical Specifications](#technical-specifications)
- [Installation](#installation)
- [Usage](#usage)
- [Contract Functions](#contract-functions)
- [Deployment](#deployment)
- [Security Considerations](#security-considerations)
- [License](#license)

## Overview

AutVote is a Clarity smart contract designed for the Stacks blockchain that enables decentralized organizations to conduct transparent, stake-weighted governance. Members stake STX tokens to gain voting power, create proposals, and participate in collective decision-making with full on-chain transparency.

## Features

- **Stake-Weighted Voting**: Voting power is proportional to the amount of STX tokens staked
- **Vote Delegation**: Members can delegate their voting power to trusted representatives
- **Proposal Management**: Create, track, and settle proposals with configurable durations
- **Quorum Requirements**: Proposals must meet a minimum participation threshold to pass
- **Circular Delegation Prevention**: Built-in safeguards against delegation loops
- **On-Chain Settlement**: Transparent proposal outcomes determined by smart contract logic
- **Read-Only Queries**: Comprehensive view functions for governance transparency

## Technical Specifications

| Parameter | Value | Description |
|-----------|-------|-------------|
| Blockchain | Stacks | Layer 2 Bitcoin blockchain |
| Language | Clarity | Smart contract language |
| Min Proposal Duration | 144 blocks | Approximately 1 day |
| Max Proposal Duration | 4320 blocks | Approximately 30 days |
| Quorum Percentage | 10% | Minimum participation required |
| Min Stake to Propose | 1,000,000 micro-STX | 1 STX (6 decimals) |

### Proposal Statuses

| Status | Value | Description |
|--------|-------|-------------|
| Active | 1 | Proposal is open for voting |
| Passed | 2 | Proposal met quorum and majority voted in favor |
| Rejected | 3 | Proposal failed to pass |
| Settled | 4 | Proposal has been finalized |

### Error Codes

| Code | Constant | Description |
|------|----------|-------------|
| u100 | ERR-NOT-AUTHORIZED | Caller lacks required permissions |
| u101 | ERR-PROPOSAL-NOT-FOUND | Specified proposal does not exist |
| u102 | ERR-PROPOSAL-EXPIRED | Voting period has ended |
| u103 | ERR-PROPOSAL-NOT-ACTIVE | Proposal is not in active status |
| u104 | ERR-ALREADY-VOTED | Member has already cast a vote |
| u105 | ERR-INSUFFICIENT-STAKE | Insufficient staked tokens |
| u106 | ERR-INVALID-PROPOSAL | Proposal parameters are invalid |
| u107 | ERR-SELF-DELEGATION | Cannot delegate to yourself |
| u108 | ERR-DELEGATION-NOT-FOUND | No active delegation exists |
| u109 | ERR-PROPOSAL-STILL-ACTIVE | Cannot settle while voting is ongoing |
| u110 | ERR-ALREADY-SETTLED | Proposal has already been settled |
| u111 | ERR-INVALID-DURATION | Duration outside allowed range |
| u112 | ERR-CIRCULAR-DELEGATION | Delegation would create a loop |

## Installation

### Prerequisites

- [Clarinet](https://github.com/hirosystems/clarinet) - Clarity development environment
- [Node.js](https://nodejs.org/) (v16 or higher)

### Setup

1. Clone the repository:
```bash
git clone https://github.com/your-username/AutVote.git
cd AutVote
```

2. Navigate to the contract directory:
```bash
cd AutVote_contract
```

3. Install dependencies:
```bash
npm install
```

4. Verify the installation:
```bash
clarinet check
```

### Running Tests

Execute the test suite:
```bash
clarinet test
```

Or using npm:
```bash
npm test
```

## Usage

### Staking Tokens

Stake STX tokens to gain voting power:

```clarity
(contract-call? .AutVote stake u1000000)
```

### Creating a Proposal

Create a new governance proposal (requires minimum stake):

```clarity
(contract-call? .AutVote create-proposal
    "Upgrade Treasury"
    "Proposal to upgrade the treasury contract to v2 with multi-sig support"
    u288)
```

### Voting on a Proposal

Cast a vote on an active proposal:

```clarity
;; Vote in favor
(contract-call? .AutVote vote u1 true)

;; Vote against
(contract-call? .AutVote vote u1 false)
```

### Delegating Voting Power

Delegate your voting power to another member:

```clarity
(contract-call? .AutVote delegate 'SP2J6ZY48GV1EZ5V2V5RB9MP66SW86PYKKNRV9EJ7)
```

### Voting with Delegated Power

Vote on behalf of a delegator:

```clarity
(contract-call? .AutVote vote-with-delegation u1 true 'SP1234567890DELEGATOR)
```

### Settling a Proposal

Finalize a proposal after the voting period ends:

```clarity
(contract-call? .AutVote settle-proposal u1)
```

## Contract Functions

### Public Functions

#### stake
```clarity
(define-public (stake (amount uint)) (response uint uint))
```
Stakes STX tokens to gain voting power. Tokens are transferred to the contract.

**Parameters:**
- `amount`: Number of micro-STX to stake

**Returns:** New total stake balance

---

#### unstake
```clarity
(define-public (unstake (amount uint)) (response uint uint))
```
Withdraws staked tokens from the contract.

**Parameters:**
- `amount`: Number of micro-STX to withdraw

**Returns:** Remaining stake balance

---

#### delegate
```clarity
(define-public (delegate (delegate-to principal)) (response bool uint))
```
Delegates voting power to another member. Prevents self-delegation and circular delegation.

**Parameters:**
- `delegate-to`: Principal address of the delegate

**Returns:** Success boolean

---

#### revoke-delegation
```clarity
(define-public (revoke-delegation) (response bool uint))
```
Removes an active delegation, reclaiming direct voting power.

**Returns:** Success boolean

---

#### create-proposal
```clarity
(define-public (create-proposal (title (string-ascii 100)) (description (string-ascii 500)) (duration uint)) (response uint uint))
```
Creates a new governance proposal. Requires minimum stake.

**Parameters:**
- `title`: Proposal title (max 100 ASCII characters)
- `description`: Proposal description (max 500 ASCII characters)
- `duration`: Voting period in blocks (144-4320)

**Returns:** New proposal ID

---

#### vote
```clarity
(define-public (vote (proposal-id uint) (vote-for bool)) (response bool uint))
```
Casts a stake-weighted vote on an active proposal.

**Parameters:**
- `proposal-id`: ID of the proposal to vote on
- `vote-for`: `true` for yes, `false` for no

**Returns:** Success boolean

---

#### vote-with-delegation
```clarity
(define-public (vote-with-delegation (proposal-id uint) (vote-for bool) (delegator principal)) (response bool uint))
```
Casts a vote on behalf of a member who delegated to the caller.

**Parameters:**
- `proposal-id`: ID of the proposal
- `vote-for`: `true` for yes, `false` for no
- `delegator`: Principal who delegated their vote

**Returns:** Success boolean

---

#### settle-proposal
```clarity
(define-public (settle-proposal (proposal-id uint)) (response {passed: bool, votes-for: uint, votes-against: uint} uint))
```
Finalizes a proposal after the voting period ends. Determines pass/fail based on quorum and majority.

**Parameters:**
- `proposal-id`: ID of the proposal to settle

**Returns:** Settlement result with pass status and vote counts

### Read-Only Functions

#### get-proposal
```clarity
(define-read-only (get-proposal (proposal-id uint)) (optional {...}))
```
Retrieves full proposal details including votes and status.

---

#### get-stake
```clarity
(define-read-only (get-stake (member principal)) uint)
```
Returns the staked balance for a member.

---

#### get-total-staked
```clarity
(define-read-only (get-total-staked) uint)
```
Returns the total amount of STX staked in the contract.

---

#### get-proposal-count
```clarity
(define-read-only (get-proposal-count) uint)
```
Returns the total number of proposals created.

---

#### get-vote-record
```clarity
(define-read-only (get-vote-record (proposal-id uint) (voter principal)) (optional {...}))
```
Returns a member's vote record for a specific proposal.

---

#### get-delegate
```clarity
(define-read-only (get-delegate (member principal)) (optional principal))
```
Returns the delegate for a member, if any.

---

#### is-proposal-active
```clarity
(define-read-only (is-proposal-active (proposal-id uint)) bool)
```
Checks if a proposal is currently open for voting.

---

#### get-voting-power
```clarity
(define-read-only (get-voting-power (member principal)) uint)
```
Returns the effective voting power for a member.

---

#### get-quorum-threshold
```clarity
(define-read-only (get-quorum-threshold) uint)
```
Calculates the current quorum threshold based on total staked tokens.

---

#### get-governance-params
```clarity
(define-read-only (get-governance-params) {...})
```
Returns all governance configuration parameters.

## Deployment

### Local Development

1. Start a local Clarinet console:
```bash
clarinet console
```

2. The contract will be automatically deployed. Test functions interactively:
```clarity
(contract-call? .AutVote get-governance-params)
```

### Testnet Deployment

1. Configure your deployment settings in `settings/Devnet.toml` or create a testnet configuration.

2. Deploy using Clarinet:
```bash
clarinet deploy --testnet
```

3. Alternatively, use the Hiro Platform for managed deployments.

### Mainnet Deployment

1. Ensure thorough testing on testnet before mainnet deployment.

2. Configure mainnet settings in `settings/Mainnet.toml`.

3. Deploy using Clarinet with mainnet configuration:
```bash
clarinet deploy --mainnet
```

**Important:** Mainnet deployment is irreversible. Verify all contract logic and governance parameters before deployment.

## Security Considerations

### Access Control

- Only staked members can vote on proposals
- Minimum stake requirement prevents spam proposals
- Delegation system includes circular delegation prevention

### Vote Integrity

- Each address can only vote once per proposal
- Delegated votes are tracked separately to prevent double-voting
- Vote weights are recorded at time of voting

### Economic Security

- Quorum requirements prevent low-participation manipulation
- Stake-weighted voting aligns incentives with token holdings
- Unstaking is available but does not affect active votes

### Known Limitations

- Tokens staked during an active proposal can still be used to vote
- No time-lock on unstaking after voting
- Single-level delegation only (no transitive delegation)

### Recommendations

- Conduct a professional security audit before mainnet deployment
- Implement off-chain monitoring for governance activity
- Consider implementing proposal execution delays for critical decisions
- Evaluate flash loan attack vectors if integrating with DeFi protocols

## Project Structure

```
AutVote/
├── README.md
├── .gitignore
└── AutVote_contract/
    ├── Clarinet.toml
    ├── package.json
    ├── tsconfig.json
    ├── vitest.config.js
    ├── contracts/
    │   └── AutVote.clar
    ├── settings/
    └── tests/
```

## License

This project is open source. Please review the license file for terms of use.

---

Built for transparent decentralized governance on Stacks.
