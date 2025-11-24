# SeedFund

An investment escrow smart contract for startup funding, releasing tokenized capital to founders upon verifiable achievement of predetermined on-chain milestones.

## Overview

SeedFund is a Clarity smart contract deployed on the Stacks blockchain that provides a transparent, trustless escrow mechanism for startup funding. The contract enables investors to contribute funds to startup campaigns while ensuring that capital is released incrementally only when founders achieve verifiable milestones.

## Features

- **Campaign Management**: Founders can create funding campaigns with specified total funding goals
- **Milestone-Based Releases**: Funds are released incrementally as milestones are completed
- **Investor Protection**: Funds remain in escrow until milestone verification
- **Flexible Verification**: Support for designated third-party verifiers or founder self-verification
- **Transparent Tracking**: All investments, milestones, and releases are recorded on-chain
- **Multi-Investor Support**: Multiple investors can contribute to a single campaign
- **Campaign Control**: Founders can manage and close their campaigns

## Technical Specifications

- **Blockchain**: Stacks
- **Language**: Clarity
- **Version**: 1.0.0
- **Clarity Version**: 3
- **Token Standard**: STX (native Stacks token)

## Installation

### Prerequisites

- [Clarinet](https://github.com/hirosystems/clarinet) - Clarity development tool
- Node.js (v14 or higher)
- Git

### Setup

1. Clone the repository:
```bash
git clone <repository-url>
cd SeedFund
```

2. Navigate to the contract directory:
```bash
cd SeedFund_contract
```

3. Install dependencies:
```bash
npm install
```

4. Verify the installation:
```bash
clarinet --version
```

## Usage Examples

### Creating a Campaign

Founders create a new funding campaign by specifying the total funding amount (in microSTX):

```clarity
(contract-call? .SeedFund create-campaign u1000000000)
;; Returns: (ok u0) where u0 is the campaign-id
```

### Adding Milestones

Founders add milestones to their campaigns with descriptions, funding amounts, and optional verifiers:

```clarity
(contract-call? .SeedFund add-milestone
  u0                          ;; campaign-id
  "Launch MVP"                ;; description
  u300000000                  ;; funding-amount (30% of total)
  (some 'ST1VERIFIER...)      ;; optional verifier principal
)
;; Returns: (ok u0) where u0 is the milestone-id
```

### Investing in a Campaign

Investors contribute STX to a campaign:

```clarity
(contract-call? .SeedFund invest u0 u100000000)
;; Invests 100 STX (100000000 microSTX) in campaign 0
;; Returns: (ok true)
```

### Completing a Milestone

The founder or designated verifier marks a milestone as completed:

```clarity
(contract-call? .SeedFund complete-milestone u0 u0)
;; Marks milestone 0 of campaign 0 as completed
;; Returns: (ok true)
```

### Releasing Milestone Funds

Once a milestone is completed, anyone can trigger the fund release to the founder:

```clarity
(contract-call? .SeedFund release-milestone-funds u0 u0)
;; Releases funds for milestone 0 of campaign 0
;; Returns: (ok true)
```

### Querying Campaign Information

Read-only functions to query contract state:

```clarity
;; Get campaign details
(contract-call? .SeedFund get-campaign u0)

;; Get milestone details
(contract-call? .SeedFund get-milestone u0 u0)

;; Get investor's contribution
(contract-call? .SeedFund get-investment u0 'ST1INVESTOR...)

;; Get milestone count for a campaign
(contract-call? .SeedFund get-milestone-count u0)

;; Check if milestone is completed
(contract-call? .SeedFund is-milestone-completed u0 u0)

;; Check if milestone funds are released
(contract-call? .SeedFund is-milestone-released u0 u0)
```

## Contract Functions Documentation

### Public Functions

#### `create-campaign`
```clarity
(define-public (create-campaign (total-funding uint)))
```
Creates a new funding campaign.

- **Parameters**:
  - `total-funding`: Total funding goal in microSTX
- **Returns**: `(ok campaign-id)` on success
- **Caller**: Any user (becomes the founder)
- **Errors**:
  - `err-invalid-amount (u107)`: If total-funding is 0

#### `add-milestone`
```clarity
(define-public (add-milestone
  (campaign-id uint)
  (description (string-ascii 256))
  (funding-amount uint)
  (verifier (optional principal))))
```
Adds a milestone to an existing campaign.

- **Parameters**:
  - `campaign-id`: Campaign identifier
  - `description`: Milestone description (max 256 ASCII characters)
  - `funding-amount`: Amount to release upon completion (microSTX)
  - `verifier`: Optional third-party verifier principal
- **Returns**: `(ok milestone-id)` on success
- **Caller**: Campaign founder only
- **Errors**:
  - `err-not-found (u101)`: Campaign doesn't exist
  - `err-unauthorized (u106)`: Caller is not the founder
  - `err-invalid-amount (u107)`: Funding amount is 0
  - `err-campaign-closed (u108)`: Campaign is inactive

#### `invest`
```clarity
(define-public (invest (campaign-id uint) (amount uint)))
```
Allows investors to contribute STX to a campaign.

- **Parameters**:
  - `campaign-id`: Campaign identifier
  - `amount`: Investment amount in microSTX
- **Returns**: `(ok true)` on success
- **Caller**: Any user (becomes an investor)
- **Errors**:
  - `err-not-found (u101)`: Campaign doesn't exist
  - `err-campaign-closed (u108)`: Campaign is inactive
  - `err-invalid-amount (u107)`: Amount is 0

#### `complete-milestone`
```clarity
(define-public (complete-milestone (campaign-id uint) (milestone-id uint)))
```
Marks a milestone as completed.

- **Parameters**:
  - `campaign-id`: Campaign identifier
  - `milestone-id`: Milestone identifier
- **Returns**: `(ok true)` on success
- **Caller**: Campaign founder or designated verifier
- **Errors**:
  - `err-not-found (u101)`: Campaign doesn't exist
  - `err-milestone-not-found (u109)`: Milestone doesn't exist
  - `err-unauthorized (u106)`: Caller is not authorized
  - `err-campaign-closed (u108)`: Campaign is inactive

#### `release-milestone-funds`
```clarity
(define-public (release-milestone-funds (campaign-id uint) (milestone-id uint)))
```
Releases escrowed funds for a completed milestone to the founder.

- **Parameters**:
  - `campaign-id`: Campaign identifier
  - `milestone-id`: Milestone identifier
- **Returns**: `(ok true)` on success
- **Caller**: Any user (executes automatically if conditions met)
- **Errors**:
  - `err-not-found (u101)`: Campaign doesn't exist
  - `err-milestone-not-found (u109)`: Milestone doesn't exist
  - `err-campaign-closed (u108)`: Campaign is inactive
  - `err-milestone-not-completed (u104)`: Milestone not yet completed
  - `err-already-released (u105)`: Funds already released
  - `err-insufficient-funds (u103)`: Not enough raised funds

#### `close-campaign`
```clarity
(define-public (close-campaign (campaign-id uint)))
```
Closes a campaign, preventing further modifications.

- **Parameters**:
  - `campaign-id`: Campaign identifier
- **Returns**: `(ok true)` on success
- **Caller**: Campaign founder only
- **Errors**:
  - `err-not-found (u101)`: Campaign doesn't exist
  - `err-unauthorized (u106)`: Caller is not the founder
  - `err-campaign-closed (u108)`: Campaign already closed

### Read-Only Functions

#### `get-campaign`
Returns campaign details including founder, funding amounts, and status.

#### `get-milestone`
Returns milestone details including description, funding amount, completion, and release status.

#### `get-investment`
Returns the total investment amount for a specific investor in a campaign.

#### `get-milestone-count`
Returns the total number of milestones for a campaign.

#### `get-campaign-nonce`
Returns the total number of campaigns created.

#### `is-milestone-completed`
Checks if a milestone has been marked as completed.

#### `is-milestone-released`
Checks if milestone funds have been released.

## Deployment Guide

### Devnet Deployment

1. Start Clarinet console:
```bash
clarinet console
```

2. Deploy the contract:
```clarity
(contract-call? .SeedFund create-campaign u1000000000)
```

### Testnet Deployment

1. Configure your testnet settings in `settings/Testnet.toml`

2. Deploy using Clarinet:
```bash
clarinet deployments apply --devnet
```

3. Verify deployment:
```bash
clarinet deployments check
```

### Mainnet Deployment

1. Ensure thorough testing on devnet and testnet

2. Configure mainnet settings in `settings/Mainnet.toml`

3. Deploy with production configuration:
```bash
clarinet deployments apply --mainnet
```

4. Verify the contract on a Stacks explorer

## Security Notes

### Important Considerations

1. **Fund Custody**: Once invested, STX tokens are held by the contract. Ensure milestones are properly defined before investing.

2. **Milestone Verification**:
   - If no verifier is specified, only the founder can mark milestones as completed
   - Consider using trusted third-party verifiers for investor protection
   - Verifiers should be carefully selected and publicly disclosed

3. **Irreversible Actions**:
   - Milestone completion cannot be reversed
   - Fund releases are permanent once executed
   - Campaign closure is permanent

4. **Investment Risks**:
   - No built-in refund mechanism
   - Funds can only be released through milestone completion
   - Investors should thoroughly review campaign milestones before investing

5. **Founder Responsibilities**:
   - Define clear, measurable milestones
   - Ensure milestone funding amounts don't exceed raised funds
   - Maintain transparency with investors throughout the campaign

6. **Smart Contract Limitations**:
   - The contract only handles on-chain verification
   - Off-chain milestone achievement must be verified manually
   - No built-in dispute resolution mechanism

### Best Practices

- **For Founders**:
  - Set realistic, achievable milestones
  - Use third-party verifiers to build investor trust
  - Regularly communicate progress to investors
  - Ensure milestone amounts align with actual funding needs

- **For Investors**:
  - Review all milestones before investing
  - Verify the identity and track record of founders
  - Check if third-party verifiers are designated
  - Understand that investments are locked until milestone completion

- **For Verifiers**:
  - Only mark milestones as completed when objectively verified
  - Maintain independence from founders
  - Document verification criteria publicly

## Development

### Running Tests

```bash
clarinet test
```

### Console Testing

```bash
clarinet console
```

### Check Contract

```bash
clarinet check
```

## Error Codes

| Code | Constant | Description |
|------|----------|-------------|
| u100 | err-owner-only | Reserved for owner-only operations |
| u101 | err-not-found | Campaign not found |
| u102 | err-already-exists | Resource already exists |
| u103 | err-insufficient-funds | Not enough funds available |
| u104 | err-milestone-not-completed | Milestone not yet completed |
| u105 | err-already-released | Funds already released |
| u106 | err-unauthorized | Caller not authorized |
| u107 | err-invalid-amount | Invalid amount provided |
| u108 | err-campaign-closed | Campaign is inactive |
| u109 | err-milestone-not-found | Milestone not found |

## License

This project is provided as-is for educational and commercial purposes.

## Contributing

Contributions are welcome. Please ensure all tests pass and follow Clarity best practices.

## Support

For issues, questions, or contributions, please open an issue in the repository.
