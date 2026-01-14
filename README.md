# RefVote

On-chain referendum contract enabling public ballot measures and constitutional amendment voting through oracle-verified eligibility and unanimous aggregation logic.

## Table of Contents

- [Overview](#overview)
- [Features](#features)
- [Technical Specifications](#technical-specifications)
- [Installation](#installation)
- [Usage Examples](#usage-examples)
- [Contract Functions](#contract-functions)
- [Deployment Guide](#deployment-guide)
- [Security Notes](#security-notes)
- [License](#license)

## Overview

RefVote is a decentralized voting smart contract built on the Stacks blockchain using Clarity. It provides a secure, transparent mechanism for conducting public referendums, ballot measures, and constitutional amendment votes. The contract leverages oracle-verified voter eligibility to ensure only authorized participants can cast votes, while supporting both simple majority and unanimous approval voting mechanisms.

## Features

- **Dual Referendum Types**: Support for standard ballot measures and constitutional amendments
- **Oracle-Verified Eligibility**: External oracle integration for voter verification before participation
- **Flexible Voting Options**: Three-way voting (Yes/No/Abstain) for nuanced decision-making
- **Unanimous Aggregation Logic**: Constitutional amendments require unanimous approval (zero "no" votes)
- **Simple Majority Voting**: Standard ballot measures pass with more "yes" than "no" votes
- **Block-Based Timing**: Referendum periods defined by Stacks block heights for deterministic timing
- **Vote Immutability**: Once cast, votes cannot be changed, ensuring integrity
- **Real-Time Tallying**: Vote counts updated immediately upon each vote cast
- **Finalization Controls**: Referendums must be explicitly finalized after the voting period ends
- **Comprehensive Read Functions**: Full transparency with multiple query functions for referendum state

## Technical Specifications

| Specification | Value |
|---------------|-------|
| Blockchain | Stacks |
| Language | Clarity |
| Clarity Version | 3 |
| Contract Version | 1.0.0 |
| Title Max Length | 100 characters (ASCII) |
| Description Max Length | 500 characters (ASCII) |

### Data Structures

**Referendum Record**
- `title`: Referendum title (string-ascii 100)
- `description`: Detailed description (string-ascii 500)
- `referendum-type`: Type identifier (1 = Ballot, 2 = Amendment)
- `creator`: Principal who created the referendum
- `start-block`: Block height when voting begins
- `end-block`: Block height when voting ends
- `is-finalized`: Whether results have been finalized
- `total-yes`: Count of "yes" votes
- `total-no`: Count of "no" votes
- `total-abstain`: Count of "abstain" votes
- `unanimous-required`: Whether unanimous approval is needed
- `passed`: Final result after finalization

### Error Codes

| Code | Constant | Description |
|------|----------|-------------|
| u100 | ERR-NOT-AUTHORIZED | Caller lacks required permissions |
| u101 | ERR-REFERENDUM-NOT-FOUND | Specified referendum does not exist |
| u102 | ERR-REFERENDUM-CLOSED | Referendum is not in active voting period |
| u103 | ERR-ALREADY-VOTED | Voter has already cast a vote |
| u104 | ERR-NOT-ELIGIBLE | Voter has not been verified by oracle |
| u105 | ERR-INVALID-REFERENDUM-TYPE | Invalid referendum type specified |
| u106 | ERR-REFERENDUM-NOT-ENDED | Voting period has not concluded |
| u107 | ERR-ALREADY-FINALIZED | Referendum has already been finalized |
| u108 | ERR-INVALID-VOTE-OPTION | Vote option must be 1, 2, or 3 |
| u109 | ERR-ORACLE-NOT-SET | Oracle address has not been configured |
| u110 | ERR-INVALID-TITLE | Title cannot be empty |
| u111 | ERR-INVALID-DURATION | Duration must be greater than zero |

### Vote Options

| Value | Constant | Description |
|-------|----------|-------------|
| u1 | VOTE-YES | Vote in favor |
| u2 | VOTE-NO | Vote against |
| u3 | VOTE-ABSTAIN | Abstain from decision |

## Installation

### Prerequisites

- [Clarinet](https://github.com/hirosystems/clarinet) (v2.0.0 or later)
- [Node.js](https://nodejs.org/) (v18 or later)
- [Stacks CLI](https://docs.stacks.co/references/stacks-cli) (optional, for deployment)

### Setup

1. Clone the repository:

```bash
git clone https://github.com/your-org/RefVote.git
cd RefVote
```

2. Navigate to the contract directory:

```bash
cd RefVote_contract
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

Execute the test suite using Vitest:

```bash
npm test
```

Or use Clarinet directly:

```bash
clarinet test
```

## Usage Examples

### Setting Up the Oracle

Before voters can participate, the contract owner must configure the oracle address:

```clarity
(contract-call? .RefVote set-oracle 'SP2J6ZY48GV1EZ5V2V5RB9MP66SW86PYKKNRV9EJ7)
```

### Creating a Ballot Measure

Create a standard ballot measure with simple majority voting:

```clarity
(contract-call? .RefVote create-ballot-measure
  "Infrastructure Investment Proposal"
  "Proposal to allocate 500 STX for community infrastructure improvements"
  u1440  ;; Duration in blocks (~10 days at ~10 min/block)
  false  ;; Simple majority (not unanimous)
)
```

### Creating a Constitutional Amendment

Create an amendment referendum (automatically requires unanimous approval):

```clarity
(contract-call? .RefVote create-amendment-referendum
  "Governance Structure Amendment"
  "Proposal to modify the core governance voting thresholds"
  u2880  ;; Duration in blocks (~20 days)
)
```

### Verifying Voter Eligibility (Oracle Only)

The oracle verifies eligible voters:

```clarity
(contract-call? .RefVote verify-voter-eligibility
  'SP1VOTER123ADDRESS
  u1  ;; Referendum ID
)
```

### Casting a Vote

Eligible voters can cast their vote:

```clarity
;; Vote YES
(contract-call? .RefVote cast-vote u1 u1)

;; Vote NO
(contract-call? .RefVote cast-vote u1 u2)

;; Vote ABSTAIN
(contract-call? .RefVote cast-vote u1 u3)
```

### Finalizing a Referendum

After the voting period ends, finalize to determine the result:

```clarity
(contract-call? .RefVote finalize-referendum u1)
```

### Querying Referendum State

```clarity
;; Get full referendum details
(contract-call? .RefVote get-referendum u1)

;; Check if referendum is active
(contract-call? .RefVote is-referendum-active u1)

;; Get vote tallies
(contract-call? .RefVote get-vote-tallies u1)

;; Check voter eligibility
(contract-call? .RefVote is-eligible 'SP1VOTER123ADDRESS u1)

;; Check if voter has voted
(contract-call? .RefVote has-voted 'SP1VOTER123ADDRESS u1)
```

## Contract Functions

### Public Functions

#### `set-oracle`
```clarity
(define-public (set-oracle (oracle principal)) (response bool uint))
```
Sets the oracle address authorized to verify voter eligibility. Only callable by the contract owner.

**Parameters:**
- `oracle`: Principal address of the oracle

**Returns:** `(ok true)` on success

---

#### `create-ballot-measure`
```clarity
(define-public (create-ballot-measure
  (title (string-ascii 100))
  (description (string-ascii 500))
  (duration uint)
  (unanimous-required bool)
) (response uint uint))
```
Creates a new ballot measure referendum.

**Parameters:**
- `title`: Short title for the ballot measure
- `description`: Detailed description of the proposal
- `duration`: Number of blocks the voting period will last
- `unanimous-required`: Whether unanimous approval is required

**Returns:** `(ok referendum-id)` on success

---

#### `create-amendment-referendum`
```clarity
(define-public (create-amendment-referendum
  (title (string-ascii 100))
  (description (string-ascii 500))
  (duration uint)
) (response uint uint))
```
Creates a constitutional amendment referendum. Unanimous approval is automatically required.

**Parameters:**
- `title`: Short title for the amendment
- `description`: Detailed description of the constitutional change
- `duration`: Number of blocks the voting period will last

**Returns:** `(ok referendum-id)` on success

---

#### `verify-voter-eligibility`
```clarity
(define-public (verify-voter-eligibility (voter principal) (referendum-id uint)) (response bool uint))
```
Oracle function to mark a voter as eligible for a specific referendum.

**Parameters:**
- `voter`: Principal address of the voter
- `referendum-id`: ID of the referendum

**Returns:** `(ok true)` on success

---

#### `revoke-voter-eligibility`
```clarity
(define-public (revoke-voter-eligibility (voter principal) (referendum-id uint)) (response bool uint))
```
Oracle function to revoke a voter's eligibility for a specific referendum.

**Parameters:**
- `voter`: Principal address of the voter
- `referendum-id`: ID of the referendum

**Returns:** `(ok true)` on success

---

#### `cast-vote`
```clarity
(define-public (cast-vote (referendum-id uint) (vote-option uint)) (response bool uint))
```
Cast a vote on an active referendum. Requires oracle-verified eligibility.

**Parameters:**
- `referendum-id`: ID of the referendum
- `vote-option`: Vote choice (1=Yes, 2=No, 3=Abstain)

**Returns:** `(ok true)` on success

---

#### `finalize-referendum`
```clarity
(define-public (finalize-referendum (referendum-id uint)) (response bool uint))
```
Finalize a referendum after the voting period has ended. Calculates and stores the final result.

**Parameters:**
- `referendum-id`: ID of the referendum to finalize

**Returns:** `(ok passed)` where `passed` is a boolean indicating if the referendum passed

### Read-Only Functions

| Function | Parameters | Returns | Description |
|----------|------------|---------|-------------|
| `get-referendum` | `referendum-id: uint` | `(optional {...})` | Get full referendum details |
| `get-voter-eligibility` | `voter: principal, referendum-id: uint` | `(optional {...})` | Get voter eligibility record |
| `get-vote` | `voter: principal, referendum-id: uint` | `(optional {...})` | Get a voter's vote record |
| `has-voted` | `voter: principal, referendum-id: uint` | `bool` | Check if voter has voted |
| `is-eligible` | `voter: principal, referendum-id: uint` | `bool` | Check if voter is eligible |
| `get-referendum-count` | none | `uint` | Get total number of referendums |
| `get-oracle` | none | `(optional principal)` | Get current oracle address |
| `is-referendum-active` | `referendum-id: uint` | `bool` | Check if referendum is in voting period |
| `get-vote-tallies` | `referendum-id: uint` | `(optional {...})` | Get current vote counts |
| `requires-unanimous` | `referendum-id: uint` | `bool` | Check if unanimous approval required |

## Deployment Guide

### Testnet Deployment

1. Configure your Stacks wallet and ensure you have testnet STX.

2. Deploy using Clarinet:

```bash
cd RefVote_contract
clarinet deployments generate --testnet
clarinet deployments apply -p deployments/default.testnet-plan.yaml
```

3. Alternatively, deploy using Stacks CLI:

```bash
stx deploy_contract RefVote.clar RefVote 0 <YOUR_PRIVATE_KEY> -t
```

### Mainnet Deployment

1. Generate a mainnet deployment plan:

```bash
clarinet deployments generate --mainnet
```

2. Review the deployment plan carefully in `deployments/default.mainnet-plan.yaml`.

3. Apply the deployment:

```bash
clarinet deployments apply -p deployments/default.mainnet-plan.yaml
```

### Post-Deployment Configuration

1. Set the oracle address:

```clarity
(contract-call? '<DEPLOYER_ADDRESS>.RefVote set-oracle '<ORACLE_ADDRESS>)
```

2. Verify the configuration:

```clarity
(contract-call? '<DEPLOYER_ADDRESS>.RefVote get-oracle)
```

## Security Notes

### Access Control

- **Contract Owner**: Only the deploying address can set the oracle. This is immutably set at deployment time via `CONTRACT-OWNER`.
- **Oracle**: Only the configured oracle can verify or revoke voter eligibility. Ensure the oracle private key is securely managed.
- **Voters**: Any principal can create referendums, but only oracle-verified addresses can vote.

### Voting Integrity

- **One Vote Per Voter**: Each voter can only vote once per referendum. Subsequent vote attempts will fail with `ERR-ALREADY-VOTED`.
- **Vote Immutability**: Once cast, votes cannot be changed or deleted.
- **Eligibility Verification**: Votes are only accepted from addresses marked as eligible by the oracle.

### Timing Security

- **Block-Based Timing**: Referendum periods use Stacks block heights, providing deterministic and manipulation-resistant timing.
- **Finalization Requirements**: Referendums can only be finalized after the `end-block` has passed.

### Oracle Considerations

- The oracle is a critical security component. Compromise of the oracle could allow unauthorized voting.
- Consider implementing a multi-signature oracle or decentralized oracle network for production use.
- The oracle should implement off-chain voter verification (e.g., KYC, identity verification) before marking voters as eligible.

### Recommended Practices

1. **Audit**: Have the contract audited by a professional security firm before mainnet deployment.
2. **Gradual Rollout**: Test thoroughly on testnet before mainnet deployment.
3. **Oracle Security**: Use hardware wallets or multi-sig for the oracle address.
4. **Monitoring**: Implement off-chain monitoring for unusual voting patterns.
5. **Upgrade Path**: Consider implementing a proxy pattern if future upgrades may be needed.

### Known Limitations

- Vote options are limited to Yes/No/Abstain; ranked-choice or weighted voting is not supported.
- Referendums cannot be cancelled once created.
- There is no quorum requirement; referendums pass/fail based solely on vote ratios.
- Abstain votes do not affect the pass/fail calculation.

## License

This project is open source. See the LICENSE file for details.
