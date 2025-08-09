# VaultBridge

VaultBridge is an advanced cross-chain Bitcoin custody and liquidity management protocol built on the Stacks blockchain. It provides secure, efficient sBTC operations with enhanced user experience and institutional-grade features.

## Key Features

### Core Functionality
- **Secure Custody Operations**: Advanced sBTC deposit and withdrawal management with multi-layer security
- **Dynamic Fee Structure**: Intelligent fee calculation based on user tiers and transaction volumes
- **Multi-Address Support**: Up to 25 Bitcoin addresses per account with comprehensive tracking
- **Real-time Balance Management**: Live tracking of holdings, locked amounts, and fee payments

### Advanced Features
- **Account Tiering System**: Five-tier user classification with reduced fees for premium accounts
- **Reputation Scoring**: Built-in reputation system rewarding consistent usage
- **Operation Cooldowns**: Security-focused transaction spacing to prevent abuse
- **Emergency Pause Mechanism**: Administrative safety controls for protocol security
- **Comprehensive Metrics**: Real-time protocol statistics and performance tracking

### Security & Compliance
- **Multi-format Address Validation**: Support for Legacy, P2SH, and Bech32 Bitcoin addresses
- **Operation Timeouts**: Automatic expiration of stale requests (7-day default)
- **Signature Verification**: Cryptographic validation for withdrawal operations
- **Administrative Controls**: Granular permission system with emergency overrides

## Technical Specifications

### Contract Architecture
```
VaultBridge Smart Contract
├── Core Storage Maps
│   ├── vault-balances          # User balance tracking
│   ├── custody-deposit-registry # Deposit operations
│   ├── custody-withdrawal-registry # Withdrawal operations
│   ├── account-profiles        # User account data
│   └── protocol-metrics        # System statistics
├── Validation Functions
│   ├── Bitcoin address validation
│   ├── Operation ID verification
│   └── Cooldown period checks
└── Administrative Functions
    ├── Fee rate management
    ├── Emergency pause controls
    └── User tier management
```

### Supported Bitcoin Address Types
- **Legacy P2PKH**: Addresses starting with '1'
- **P2SH**: Addresses starting with '3'
- **Bech32**: Native SegWit addresses (bc1...)
- **Testnet**: Full testnet address support

### Fee Structure
| User Tier | Fee Rate | Description |
|-----------|----------|-------------|
| Tier 0-1  | 0.10%    | Standard users |
| Tier 2+   | 0.05%    | Premium users |
| Maximum   | 1.00%    | System ceiling |

## Installation & Deployment

### Prerequisites
- Stacks 2.0+ blockchain
- Clarity smart contract environment
- Node.js 16+ (for testing)

### Deployment Steps

1. **Clone the repository**
   ```bash
   git clone https://github.com/ibevivian/VaultBridge.git
   cd VaultBridge
   ```

2. **Install dependencies**
   ```bash
   npm install
   ```

3. **Configure deployment parameters**
   ```bash
   cp .env.example .env
   # Edit .env with your configuration
   ```

4. **Deploy to Stacks testnet**
   ```bash
   npm run deploy:testnet
   ```

5. **Deploy to Stacks mainnet**
   ```bash
   npm run deploy:mainnet
   ```

## 🛠 Usage Examples

### Initiating a Custody Deposit

```clarity
;; Deposit 0.1 BTC to a P2SH address
(contract-call? .vaultbridge initiate-custody-deposit 
  u10000000  ;; 0.1 BTC in satoshis
  0x33414243444546474849505152535455565758595a  ;; Bitcoin address
)
```

### Completing a Deposit

```clarity
;; Admin or user completes the deposit
(contract-call? .vaultbridge finalize-custody-deposit
  'ST1234567890ABCDEF  ;; User principal
  0x123456789abcdef123456789abcdef123456789abcdef123456789abcdef12  ;; Operation ID
)
```

### Initiating a Withdrawal

```clarity
;; Withdraw 0.05 BTC with signature
(contract-call? .vaultbridge initiate-custody-withdrawal
  u5000000   ;; 0.05 BTC in satoshis
  0x31414243444546474849505152535455565758595a  ;; Destination address
  0xabcdef123456789abcdef123456789abcdef123456789abcdef123456789abc  ;; Signature hash
)
```

### Querying Balances

```clarity
;; Get comprehensive vault balance
(contract-call? .vaultbridge get-vault-balance 'ST1234567890ABCDEF)

;; Response format:
{
  sbtc-holdings: u95000000,    ;; Available balance
  locked-amount: u0,           ;; Locked in pending operations
  last-operation-block: u12345, ;; Last activity
  total-fees-paid: u50000      ;; Lifetime fees
}
```

##  API Reference

### Public Functions

#### Core Operations
- `initiate-custody-deposit(amount, btc-destination)` - Start deposit process
- `finalize-custody-deposit(account, operation-id)` - Complete deposit
- `initiate-custody-withdrawal(amount, btc-destination, signature-hash)` - Start withdrawal
- `finalize-custody-withdrawal(account, operation-id)` - Complete withdrawal
- `cancel-custody-operation(operation-id, operation-type)` - Cancel pending operation

#### Query Functions
- `get-vault-balance(account)` - Get account balance details
- `get-custody-deposit-details(account, operation-id)` - Deposit operation info
- `get-custody-withdrawal-details(account, operation-id)` - Withdrawal operation info
- `get-account-profile(account)` - User profile and statistics
- `get-protocol-statistics()` - System-wide metrics
- `get-pending-operations(account)` - Active operations for user

#### Administrative Functions
- `update-custody-fee-rate(new-rate)` - Modify fee structure
- `toggle-emergency-pause()` - Emergency protocol controls
- `update-account-tier(account, new-tier)` - Modify user tier
- `withdraw-protocol-fees(recipient)` - Extract accumulated fees

## Security Considerations

### Operation Security
- **Cooldown Periods**: 6-block minimum between operations (~60 minutes)
- **Timeout Protection**: 1008-block automatic expiration (~1 week)
- **Amount Limits**: 0.0005 BTC minimum, 100 BTC maximum per operation
- **Address Validation**: Comprehensive Bitcoin address format checking

### Administrative Security
- **Multi-sig Recommended**: Use multi-signature wallets for admin functions
- **Emergency Pause**: Immediate protocol shutdown capability
- **Fee Limits**: Maximum 1% fee rate ceiling
- **Access Controls**: Strict permission verification for sensitive operations

### Best Practices
1. **Always verify Bitcoin addresses** before initiating operations
2. **Monitor operation status** through query functions
3. **Implement proper error handling** in client applications
4. **Use testnet extensively** before mainnet deployment
5. **Regular security audits** for production deployments

## Protocol Metrics

VaultBridge tracks comprehensive metrics including:

- **Volume Metrics**: Total deposits, withdrawals, and daily limits
- **Operation Success**: Success rates and failure analysis
- **Fee Collection**: Accumulated fees and withdrawal history
- **User Analytics**: Account distribution and tier progression
- **System Health**: Pause events and administrative actions

## Development & Testing

### Running Tests
```bash
# Unit tests
npm run test

# Integration tests
npm run test:integration

# Coverage report
npm run test:coverage
```

### Local Development
```bash
# Start local Stacks node
npm run start:node

# Deploy to local environment
npm run deploy:local

# Run development server
npm run dev
```



### Development Workflow
1. Fork the repository
2. Create a feature branch
3. Write comprehensive tests
4. Commit with conventional commit messages
5. Submit a pull request with detailed description
