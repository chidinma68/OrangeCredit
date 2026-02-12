# OrangeCredit 

A decentralized Bitcoin-collateralized lending protocol built on Stacks blockchain, enabling users to borrow assets against their Bitcoin holdings without selling.

## Overview

OrangeCredit is a DeFi lending platform that leverages Stacks' smart contract capabilities to bring programmable lending to Bitcoin. Users can deposit Bitcoin (via sBTC) as collateral and borrow stablecoins or other assets while maintaining exposure to Bitcoin's value appreciation.

## Key Features

- **Bitcoin-Backed Loans**: Deposit Bitcoin as collateral to borrow assets
- **Over-Collateralized**: Minimum 150% collateralization ratio ensures protocol solvency
- **Transparent Interest**: 5% APR with on-chain interest calculation
- **Liquidation Protection**: Automatic liquidation at 130% collateral ratio protects lenders
- **Add Collateral**: Top up collateral anytime to maintain healthy loan positions
- **Permissionless**: No KYC, no intermediaries - just smart contracts

## How It Works

### For Borrowers

1. **Deposit Collateral**: Lock Bitcoin (sBTC) as collateral
2. **Borrow Assets**: Receive stablecoins or other supported assets (up to 66% of collateral value)
3. **Maintain Position**: Monitor your collateral ratio to avoid liquidation
4. **Repay & Withdraw**: Repay borrowed amount plus interest to unlock your collateral

### For Liquidators

- Monitor undercollateralized positions (below 130% ratio)
- Liquidate unhealthy loans by repaying debt
- Receive collateral at a discount as liquidation bonus

## Smart Contract Functions

### Read-Only Functions
```clarity
(get-loan (loan-id uint))
```
Retrieves loan details by loan ID
```clarity
(get-user-loan (user principal))
```
Gets active loan for a specific user
```clarity
(calculate-collateral-ratio (collateral uint) (borrowed uint))
```
Calculates collateralization ratio in basis points
```clarity
(get-total-debt (loan-id uint))
```
Returns total debt including accrued interest
```clarity
(is-loan-healthy (loan-id uint))
```
Checks if loan is above liquidation threshold
```clarity
(get-protocol-stats)
```
Returns total collateral, borrowed amount, and loan count

### Public Functions
```clarity
(deposit-collateral-and-borrow (collateral-amount uint) (borrow-amount uint))
```
Deposits collateral and creates a new loan

**Requirements:**
- Must not have an existing active loan
- Collateral ratio must be ≥150%
- Amounts must be greater than zero
```clarity
(repay-loan)
```
Repays loan in full (principal + interest) and returns collateral
```clarity
(add-collateral (additional-amount uint))
```
Adds more collateral to an existing loan to improve health
```clarity
(liquidate-loan (loan-id uint))
```
Liquidates an unhealthy loan (below 130% collateral ratio)

## Protocol Parameters

| Parameter | Value | Description |
|-----------|-------|-------------|
| Minimum Collateral Ratio | 150% | Required ratio to open a loan |
| Liquidation Threshold | 130% | Ratio at which loans can be liquidated |
| Annual Interest Rate | 5% | APR charged on borrowed amount |
| Interest Calculation | Simple | Interest calculated per block |

## Installation & Setup

### Prerequisites

- [Clarinet](https://github.com/hirosystems/clarinet) installed
- Node.js v16+ (for frontend development)
- Stacks wallet (Hiro Wallet or Xverse)

### Local Development

1. **Clone the repository**
```bash
git clone https://github.com/chidinma68/OrangeCredit.git
cd orange-credit
```

2. **Initialize Clarinet project**
```bash
clarinet integrate
```

3. **Run tests**
```bash
clarinet test
```

4. **Deploy to devnet**
```bash
clarinet deploy --devnet
```

### Project Structure
```
orange-credit/
├── contracts/
│   └── orange-credit.clar       # Main lending protocol
├── tests/
│   └── orange-credit_test.ts    # Contract tests
├── settings/
│   └── Devnet.toml              # Devnet configuration
├── README.md
└── Clarinet.toml
```

## Usage Examples

### Opening a Loan
```clarity
;; Deposit 1 Bitcoin (100,000,000 satoshis) and borrow 0.6 Bitcoin equivalent
(contract-call? .orange-credit deposit-collateral-and-borrow u100000000 u60000000)
```

### Checking Your Loan
```clarity
;; Get your active loan details
(contract-call? .orange-credit get-user-loan tx-sender)
```

### Repaying Your Loan
```clarity
;; Repay loan in full
(contract-call? .orange-credit repay-loan)
```

### Adding Collateral
```clarity
;; Add 0.2 Bitcoin to improve collateral ratio
(contract-call? .orange-credit add-collateral u20000000)
```

## Security Considerations

 **This is a prototype contract for demonstration purposes**

Before production deployment:
- Complete professional security audit
- Implement price oracles for accurate collateral valuation
- Add pause mechanism for emergency situations
- Implement gradual liquidation to minimize losses
- Add multi-signature controls for admin functions
- Test extensively on testnet with real users

## Roadmap

- [ ] Integration with sBTC for real Bitcoin collateral
- [ ] Multi-asset support (borrow different stablecoins)
- [ ] Variable interest rates based on utilization
- [ ] Governance token for protocol decisions
- [ ] Flash loan prevention mechanisms
- [ ] Integration with Bitcoin DeFi primitives
- [ ] Mobile-friendly frontend interface
- [ ] Advanced liquidation strategies