# StakeScore

A staking behavior reputation oracle for the Stacks blockchain that tracks commitment duration, early withdrawal penalties, and compound participation with time-lock weighted scoring.

## Overview

StakeScore is a Clarity smart contract that implements a reputation system for staking behavior. It incentivizes long-term commitment and penalizes early withdrawals, providing a transparent and verifiable reputation score for stakers on the Stacks blockchain.

## Features

- **Time-Lock Staking**: Users commit STX tokens for a specified duration with minimum requirements
- **Reputation Scoring**: Dynamic scoring system that rewards commitment and penalizes early withdrawals
- **Compound Staking**: Ability to compound existing stakes with bonus rewards
- **Early Withdrawal Penalties**: 20% penalty applied for withdrawals before commitment completion
- **Time-Weighted Scoring**: Score increases based on commitment duration and time staked
- **Historical Tracking**: Complete stake history for analytics and verification
- **Transparent Metrics**: Public read-only functions for checking scores and stake status

## Technical Specifications

### Blockchain
- **Platform**: Stacks
- **Language**: Clarity 3
- **Contract Version**: 1.0.0

### Key Parameters

| Parameter | Value | Description |
|-----------|-------|-------------|
| Base Score | 100 | Initial reputation score for new stakers |
| Early Withdrawal Penalty | 20% | Percentage deducted from stake for early withdrawal |
| Compound Bonus | 10% | Reputation score bonus per compound action |
| Time Weight Multiplier | 5 | Points earned per block committed |
| Minimum Stake Amount | 1,000,000 micro-STX | Minimum stake (1 STX) |
| Minimum Commitment | 144 blocks | Minimum commitment period (~1 day) |

### Data Structures

#### Stake Position
```clarity
{
  amount: uint,              // Staked amount in micro-STX
  start-block: uint,         // Block height when stake started
  commitment-blocks: uint,   // Number of blocks committed
  compound-count: uint,      // Number of times compounded
  total-commitment-time: uint // Accumulated commitment time
}
```

#### Reputation Score
```clarity
{
  score: uint,                    // Current reputation score
  total-stakes: uint,             // Total number of stakes created
  early-withdrawals: uint,        // Number of early withdrawals
  successful-completions: uint,   // Number of completed commitments
  last-updated: uint             // Block height of last update
}
```

#### Stake History
```clarity
{
  amount: uint,           // Staked amount
  duration: uint,         // Total duration staked
  completed: bool,        // Whether commitment was completed
  early-withdrawal: bool, // Whether withdrawn early
  compound-count: uint,   // Number of compounds
  final-score: uint      // Final score at withdrawal
}
```

## Installation

### Prerequisites

- [Clarinet](https://github.com/hirosystems/clarinet) installed
- [Node.js](https://nodejs.org/) (optional, for additional tooling)
- Stacks wallet for deployment

### Setup

1. Clone the repository:
```bash
git clone <repository-url>
cd StakeScore
```

2. Navigate to the contract directory:
```bash
cd StakeScore_contract
```

3. Install dependencies (if using package.json):
```bash
npm install
```

4. Test the contract:
```bash
clarinet test
```

5. Check the contract:
```bash
clarinet check
```

## Usage Examples

### Creating a Stake

To stake 10 STX for 1000 blocks:

```clarity
(contract-call? .StakeScore stake u10000000 u1000)
```

Parameters:
- `amount`: Amount in micro-STX (10 STX = 10,000,000 micro-STX)
- `commitment-blocks`: Number of blocks to commit (1000 blocks ~7 days)

### Compounding a Stake

To compound your existing stake and earn bonus points:

```clarity
(contract-call? .StakeScore compound-stake)
```

This resets the commitment timer, increments the compound counter, and adds a 10% reputation bonus.

### Withdrawing a Stake

To withdraw your stake:

```clarity
(contract-call? .StakeScore withdraw)
```

If withdrawn before commitment completion, a 20% penalty is applied to the staked amount.

### Checking Reputation Score

To view a user's reputation score:

```clarity
(contract-call? .StakeScore get-reputation 'ST1PQHQKV0RJXZFY1DGX8MNSNYVE3VGZJSRTPGZGM)
```

### Calculating Current Score

To calculate the current reputation score including time-weighted components:

```clarity
(contract-call? .StakeScore calculate-current-score 'ST1PQHQKV0RJXZFY1DGX8MNSNYVE3VGZJSRTPGZGM)
```

Returns:
- `total-score`: Complete score including all factors
- `time-contribution`: Points from time staked
- `compound-contribution`: Points from compounds
- `penalty-applied`: Total penalty factor
- `base-score`: Base reputation score

### Checking Commitment Status

To check if a commitment period is complete:

```clarity
(contract-call? .StakeScore is-commitment-complete 'ST1PQHQKV0RJXZFY1DGX8MNSNYVE3VGZJSRTPGZGM)
```

To check blocks remaining until commitment completion:

```clarity
(contract-call? .StakeScore get-blocks-until-commitment-end 'ST1PQHQKV0RJXZFY1DGX8MNSNYVE3VGZJSRTPGZGM)
```

### Viewing Stake History

To retrieve historical stake data:

```clarity
(contract-call? .StakeScore get-stake-history 'ST1PQHQKV0RJXZFY1DGX8MNSNYVE3VGZJSRTPGZGM u0)
```

Parameters:
- `user`: Principal address
- `stake-id`: Sequential stake identifier (0, 1, 2, ...)

## Contract Functions Documentation

### Public Functions

#### `stake`
```clarity
(define-public (stake (amount uint) (commitment-blocks uint)))
```
Creates a new stake position with specified amount and commitment duration.

**Parameters:**
- `amount`: Amount to stake in micro-STX (minimum 1,000,000)
- `commitment-blocks`: Number of blocks to commit (minimum 144)

**Returns:** `(ok true)` on success

**Error Codes:**
- `ERR_INVALID_AMOUNT (u103)`: Amount below minimum
- `ERR_INVALID_DURATION (u104)`: Duration below minimum
- `ERR_ALREADY_STAKED (u101)`: User already has an active stake

#### `compound-stake`
```clarity
(define-public (compound-stake))
```
Compounds the existing stake, resetting the commitment timer and adding reputation bonus.

**Returns:** `(ok true)` on success

**Error Codes:**
- `ERR_NOT_STAKED (u102)`: No active stake found

#### `withdraw`
```clarity
(define-public (withdraw))
```
Withdraws the staked amount, applying early withdrawal penalty if applicable.

**Returns:** `(ok withdrawal-amount)` with the amount transferred

**Error Codes:**
- `ERR_NOT_STAKED (u102)`: No active stake found

### Read-Only Functions

#### `get-stake`
```clarity
(define-read-only (get-stake (user principal)))
```
Returns the current stake position for a user.

#### `get-reputation`
```clarity
(define-read-only (get-reputation (user principal)))
```
Returns the reputation data for a user.

#### `calculate-current-score`
```clarity
(define-read-only (calculate-current-score (user principal)))
```
Calculates the current reputation score with breakdown of components.

#### `get-stake-history`
```clarity
(define-read-only (get-stake-history (user principal) (stake-id uint)))
```
Returns historical data for a specific stake.

#### `get-user-stake-count`
```clarity
(define-read-only (get-user-stake-count (user principal)))
```
Returns the total number of stakes created by a user.

#### `get-total-staked`
```clarity
(define-read-only (get-total-staked))
```
Returns the total amount of STX currently staked in the contract.

#### `is-commitment-complete`
```clarity
(define-read-only (is-commitment-complete (user principal)))
```
Checks whether a user's commitment period has been completed.

#### `get-blocks-until-commitment-end`
```clarity
(define-read-only (get-blocks-until-commitment-end (user principal)))
```
Returns the number of blocks remaining until commitment completion.

## Deployment Guide

### Using Clarinet (Testnet)

1. Configure your deployment settings in `settings/Testnet.toml`:
```toml
[network]
name = "testnet"
```

2. Deploy the contract:
```bash
clarinet deployments apply -p testnet
```

### Using Clarinet (Mainnet)

1. Configure your deployment settings in `settings/Mainnet.toml`:
```toml
[network]
name = "mainnet"
```

2. Deploy the contract:
```bash
clarinet deployments apply -p mainnet
```

### Manual Deployment

1. Generate the deployment transaction:
```bash
clarinet deployments generate --mainnet
```

2. Sign and broadcast the transaction using your preferred Stacks wallet or CLI tool.

### Post-Deployment Verification

After deployment, verify the contract:

1. Check contract deployment on explorer:
   - Testnet: https://explorer.hiro.so/?chain=testnet
   - Mainnet: https://explorer.hiro.so/

2. Test basic functionality:
```clarity
(contract-call? '<deployer>.<contract-name> get-total-staked)
```

## Security Notes

### Important Considerations

1. **Smart Contract Auditing**: This contract has not been professionally audited. Use at your own risk and consider a security audit before mainnet deployment.

2. **Early Withdrawal Penalties**: Users should be aware that withdrawing before commitment completion results in a 20% penalty on the staked amount. This is enforced at the contract level and cannot be reversed.

3. **Single Active Stake**: Users can only have one active stake at a time. Attempting to create a second stake will fail with `ERR_ALREADY_STAKED`.

4. **Immutable Contract Owner**: The contract owner is set at deployment and cannot be changed. The current implementation does not include privileged owner functions.

5. **No Emergency Withdraw**: There is no emergency withdrawal mechanism. Funds are locked until withdrawal is called by the staker.

6. **Block Height Dependency**: All timing is based on Stacks block height. Network conditions may affect actual time duration.

7. **Integer Overflow Protection**: Clarity provides built-in overflow protection, but extreme values should still be avoided.

8. **STX Transfer Security**: The contract uses standard STX transfer functions. Ensure sufficient balance before staking.

### Best Practices for Users

- **Verify Commitment Period**: Always verify the commitment duration before staking to avoid unintended penalties.
- **Check Balance**: Ensure your wallet has sufficient STX before attempting to stake.
- **Monitor Reputation**: Regularly check your reputation score to track staking performance.
- **Understand Penalties**: Be aware that early withdrawals significantly impact both withdrawn amount and reputation score.
- **Use Compound Wisely**: Compounding resets the commitment timer, so plan accordingly.

### Best Practices for Integrators

- **Error Handling**: Implement proper error handling for all possible error codes.
- **Block Height Monitoring**: Track block heights to provide accurate time estimates to users.
- **Read Before Write**: Always read current stake status before attempting modifications.
- **User Notifications**: Warn users about penalties before early withdrawal attempts.

## Error Codes Reference

| Code | Constant | Description |
|------|----------|-------------|
| u100 | ERR_UNAUTHORIZED | User not authorized for operation |
| u101 | ERR_ALREADY_STAKED | User already has an active stake |
| u102 | ERR_NOT_STAKED | No active stake found for user |
| u103 | ERR_INVALID_AMOUNT | Stake amount below minimum |
| u104 | ERR_INVALID_DURATION | Commitment duration below minimum |
| u105 | ERR_EARLY_WITHDRAWAL | Early withdrawal attempted (informational) |
| u106 | ERR_INSUFFICIENT_BALANCE | Insufficient balance for operation |

## Scoring System Details

### Base Score Calculation

New stakers receive a base score of 100 points upon their first stake.

### Time-Weighted Score

Time contribution is calculated as:
```
time_score = total_commitment_time × 5 points/block
```

Where `total_commitment_time` includes all accumulated time across compounds.

### Compound Bonus

Each compound action adds:
```
compound_bonus = compound_count × 10 points
```

### Early Withdrawal Penalty

Early withdrawals result in:
- **20% deduction** from staked amount returned
- **20 points deducted** from reputation score
- **Increment** of early-withdrawals counter

### Successful Completion Bonus

Completing a commitment without early withdrawal adds:
- **5 points** to reputation score
- **Increment** of successful-completions counter

## License

This project is provided as-is without warranty. Review all code before deployment.

## Contributing

Contributions are welcome. Please ensure all changes include appropriate tests and documentation.

## Support

For questions or issues, please open an issue in the repository.
