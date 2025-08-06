# PreDictate - Decentralized Prediction Market Platform

[![Stacks](https://img.shields.io/badge/Built%20on-Stacks-5546FF?style=flat-square)](https://stacks.co/)
[![Clarity](https://img.shields.io/badge/Language-Clarity-00D4AA?style=flat-square)](https://clarity-lang.org/)
[![License](https://img.shields.io/badge/License-MIT-blue.svg?style=flat-square)](LICENSE)

PreDictate is a fully decentralized prediction market platform built on the Stacks blockchain using Clarity smart contracts. It enables users to create prediction markets, place bets on outcomes, and earn rewards based on their predictive accuracy.

## 🌟 Features

### Core Functionality
- **Create Prediction Markets**: Anyone can create markets with custom questions and resolution criteria
- **Binary Betting System**: Simple YES/NO betting mechanism with STX tokens
- **Decentralized Resolution**: Market creators designate resolvers who determine outcomes
- **Proportional Payouts**: Winners receive payouts proportional to their bet size
- **Platform Fees**: Configurable fee structure to sustain the platform
- **Real-time Statistics**: Live market data including odds and participation metrics

### Security & Governance
- **Access Controls**: Role-based permissions for market resolution and platform management
- **Time-locked Resolution**: Markets can only be resolved after specified time periods
- **Fraud Prevention**: Multiple validation layers to prevent manipulation
- **Transparent Operations**: All transactions and market states are publicly verifiable

## 🚀 Installation

### Prerequisites
- [Clarinet](https://github.com/hirosystems/clarinet) - Clarity runtime packaged as a command line tool
- [Node.js](https://nodejs.org/) (v16 or higher)
- [Stacks CLI](https://docs.stacks.co/docs/stacks-cli/overview) for mainnet/testnet deployment

### Setup
```bash
# Clone the repository
git clone https://github.com/your-username/predictate.git
cd predictate

# Initialize Clarinet project (if not already done)
clarinet new predictate
cd predictate

# Copy the contract file
cp path/to/predictate.clar contracts/

# Update Clarinet.toml
# Add the contract configuration to your Clarinet.toml file
```

### Clarinet Configuration
Add to your `Clarinet.toml`:

```toml
[contracts.predictate]
path = "contracts/predictate.clar"
depends_on = []
```

## 🏃‍♂️ Quick Start

### Deploy Locally
```bash
# Start local devnet
clarinet integrate

# Deploy contract
clarinet deploy --devnet
```

### Create Your First Market
```bash
# Using Clarinet console
clarinet console

# Create a market
(contract-call? .predictate create-market 
    "Will Bitcoin reach $100k by end of 2024?" 
    "Market resolves YES if Bitcoin (BTC) reaches or exceeds $100,000 USD on any major exchange before December 31, 2024, 11:59 PM UTC" 
    u1000000  ; end-time (block height)
    u1100000) ; resolution-time (block height)
```

### Place a Bet
```bash
# Bet 1000 microSTX on YES (true)
(contract-call? .predictate place-bet u1 true u1000)

# Bet 500 microSTX on NO (false)
(contract-call? .predictate place-bet u1 false u500)
```

## 🏗️ Contract Architecture

### Data Structures

#### Markets Map
```clarity
(define-map markets
    { market-id: uint }
    {
        creator: principal,
        title: (string-ascii 256),
        description: (string-ascii 1024),
        end-time: uint,
        resolution-time: uint,
        total-yes-bets: uint,
        total-no-bets: uint,
        resolved: bool,
        outcome: (optional bool),
        resolver: principal
    }
)
```

#### User Bets Map
```clarity
(define-map user-bets
    { market-id: uint, user: principal }
    {
        yes-amount: uint,
        no-amount: uint,
        claimed: bool
    }
)
```

### State Variables
- `market-counter`: Tracks total number of markets created
- `platform-fee-rate`: Fee percentage in basis points (default: 250 = 2.5%)

### Error Codes
| Code | Constant | Description |
|------|----------|-------------|
| u100 | ERR-OWNER-ONLY | Only contract owner can perform this action |
| u101 | ERR-NOT-FOUND | Market or data not found |
| u102 | ERR-UNAUTHORIZED | User lacks permission for this action |
| u103 | ERR-INVALID-AMOUNT | Invalid bet amount (must be > 0) |
| u104 | ERR-MARKET-CLOSED | Market is no longer accepting bets |
| u105 | ERR-MARKET-RESOLVED | Market has already been resolved |
| u106 | ERR-INSUFFICIENT-FUNDS | User has insufficient STX balance |
| u107 | ERR-INVALID-OUTCOME | Invalid outcome specified |
| u108 | ERR-ALREADY-RESOLVED | Market resolution already completed |
| u109 | ERR-MARKET-NOT-RESOLVED | Market has not been resolved yet |
| u110 | ERR-NO-BETS-PLACED | User has no bets in this market |

## 📚 API Reference

### Public Functions

#### `create-market`
Creates a new prediction market.

**Parameters:**
- `title` (string-ascii 256): Market question/title
- `description` (string-ascii 1024): Detailed market description and resolution criteria
- `end-time` (uint): Block height when betting closes
- `resolution-time` (uint): Block height when market can be resolved

**Returns:** `(response uint uint)` - Market ID on success

**Example:**
```clarity
(contract-call? .predictate create-market 
    "Will it rain tomorrow?" 
    "Market resolves YES if precipitation occurs in New York City on the specified date" 
    u1000 
    u1100)
```

#### `place-bet`
Places a bet on a market outcome.

**Parameters:**
- `market-id` (uint): ID of the target market
- `outcome` (bool): true for YES, false for NO
- `amount` (uint): Bet amount in microSTX

**Returns:** `(response bool uint)` - Success confirmation

**Example:**
```clarity
(contract-call? .predictate place-bet u1 true u1000000) ; Bet 1 STX on YES
```

#### `resolve-market`
Resolves a market outcome (resolver only).

**Parameters:**
- `market-id` (uint): ID of the market to resolve
- `outcome` (bool): true for YES, false for NO

**Returns:** `(response bool uint)` - Success confirmation

#### `claim-winnings`
Claims winnings from a resolved market.

**Parameters:**
- `market-id` (uint): ID of the resolved market

**Returns:** `(response uint uint)` - Payout amount on success

#### `change-resolver`
Changes the resolver for a market (current resolver only).

**Parameters:**
- `market-id` (uint): Target market ID
- `new-resolver` (principal): New resolver address

**Returns:** `(response bool uint)` - Success confirmation

#### `set-platform-fee-rate`
Updates platform fee rate (owner only).

**Parameters:**
- `new-rate` (uint): New fee rate in basis points (max 1000 = 10%)

**Returns:** `(response bool uint)` - Success confirmation

### Read-Only Functions

#### `get-market`
Retrieves complete market information.

**Parameters:**
- `market-id` (uint): Market ID

**Returns:** Market data or none

#### `get-user-bet`
Gets user's betting information for a specific market.

**Parameters:**
- `market-id` (uint): Market ID
- `user` (principal): User address

**Returns:** User bet data or none

#### `get-market-stats`
Provides comprehensive market statistics.

**Parameters:**
- `market-id` (uint): Market ID

**Returns:** Statistics including total pool, percentages, and resolution status

#### `calculate-potential-payout`
Calculates potential payout for a hypothetical bet.

**Parameters:**
- `market-id` (uint): Market ID
- `outcome` (bool): Bet outcome
- `bet-amount` (uint): Hypothetical bet amount

**Returns:** Potential payout amount

## 💡 Usage Examples

### Market Creation Workflow
```clarity
;; 1. Create market
(contract-call? .predictate create-market 
    "Super Bowl Winner 2024" 
    "Market resolves YES if the Kansas City Chiefs win Super Bowl LVIII" 
    u1000000  ; Betting closes at block 1,000,000
    u1050000) ; Can resolve at block 1,050,000

;; 2. Check market was created
(contract-call? .predictate get-market u1)
```

### Betting Workflow
```clarity
;; 1. Check current market stats
(contract-call? .predictate get-market-stats u1)

;; 2. Calculate potential payout
(contract-call? .predictate calculate-potential-payout u1 true u500000)

;; 3. Place bet
(contract-call? .predictate place-bet u1 true u500000)

;; 4. Verify bet was placed
(contract-call? .predictate get-user-bet u1 tx-sender)
```

### Resolution and Claiming
```clarity
;; 1. Resolve market (resolver only)
(contract-call? .predictate resolve-market u1 true)

;; 2. Check resolution
(contract-call? .predictate get-market u1)

;; 3. Claim winnings
(contract-call? .predictate claim-winnings u1)
```

## 🔒 Security Considerations

### Access Control
- Market resolution is restricted to designated resolvers
- Platform fee changes require owner privileges
- Users can only claim their own winnings

### Time Constraints
- Bets are only accepted before market end-time
- Markets can only be resolved after resolution-time
- Prevention of premature resolution

### Economic Security
- All bets are held in escrow within the contract
- Platform fees are calculated and distributed automatically
- Proportional payout system prevents exploitation

### Input Validation
- All numerical inputs are validated for positive values
- String inputs have defined maximum lengths
- Market states are checked before state transitions

## 🧪 Testing

### Unit Tests
Create test files in the `tests/` directory:

```bash
# Run all tests
clarinet test

# Run specific test
clarinet test tests/predictate_test.ts
```

### Example Test Cases
```typescript
// tests/predictate_test.ts
import { describe, it } from "vitest";
import { Cl } from "@stacks/transactions";

describe("PreDictate Contract", () => {
    it("should create a market successfully", () => {
        // Test market creation
    });
    
    it("should allow betting on markets", () => {
        // Test betting functionality
    });
    
    it("should resolve markets correctly", () => {
        // Test market resolution
    });
    
    it("should distribute payouts accurately", () => {
        // Test payout calculation and distribution
    });
});
```

### Integration Testing
```bash
# Start devnet for integration testing
clarinet integrate

# Run integration test suite
npm run test:integration
```

## 🚀 Deployment

### Testnet Deployment
```bash
# Configure testnet in Clarinet.toml
[network]
name = "testnet"

# Deploy to testnet
clarinet deploy --testnet
```

### Mainnet Deployment
```bash
# Deploy to mainnet (ensure thorough testing first)
clarinet publish --mainnet
```

### Post-Deployment Verification
1. Verify contract deployment on [Stacks Explorer](https://explorer.stacks.co/)
2. Test basic functionality with small amounts
3. Monitor for any unexpected behavior
4. Set appropriate platform fee rates

## 📊 Economics

### Fee Structure
- Default platform fee: 2.5% of winnings
- Maximum platform fee: 10% (hardcoded limit)
- Fees are deducted from winnings, not initial bets

### Payout Formula
```
User Payout = (User Bet Amount × Total Pool) / Winning Pool - Platform Fee
Platform Fee = User Payout × Fee Rate
Net User Payout = User Payout - Platform Fee
```

### Market Incentives
- Market creators benefit from increased platform usage
- Resolvers are incentivized through trust and reputation
- Users are incentivized by potential profits from accurate predictions

## 🤝 Contributing

We welcome contributions! Please follow these guidelines:

### Development Process
1. Fork the repository
2. Create a feature branch (`git checkout -b feature/amazing-feature`)
3. Make your changes
4. Add tests for new functionality
5. Ensure all tests pass (`clarinet test`)
6. Commit changes (`git commit -m 'Add amazing feature'`)
7. Push to branch (`git push origin feature/amazing-feature`)
8. Open a Pull Request

### Code Style
- Follow Clarity best practices
- Use descriptive variable and function names
- Include comprehensive error handling
- Add inline comments for complex logic
- Maintain consistent formatting

### Testing Requirements
- All new features must include tests
- Maintain minimum 90% test coverage
- Include both positive and negative test cases
- Test edge cases and error conditions

## 📞 Support

### Community
- [Discord](https://discord.gg/predictate) - Join our community
- [Twitter](https://twitter.com/predictate) - Follow for updates
- [Telegram](https://t.me/predictate) - Real-time discussions

### Documentation
- [Stacks Documentation](https://docs.stacks.co/)
- [Clarity Language Reference](https://docs.clarity-lang.org/)
- [Clarinet Documentation](https://docs.hiro.so/clarinet)

### Issues and Bug Reports
Please use the [GitHub Issues](https://github.com/your-username/predictate/issues) page to:
- Report bugs
- Request features
- Ask questions
- Share feedback