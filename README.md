# Decentralized Healthcare Contract

## Overview

A blockchain-based healthcare platform that enables secure medical record management and creates a decentralized healthcare service marketplace. This system prioritizes patient-controlled data access while facilitating seamless interactions between patients, healthcare providers, and medical service platforms.

## Vision & Features

### 🎯 Core Vision
- **Patient Data Sovereignty**: Patients maintain complete control over their medical records
- **Transparent Healthcare Marketplace**: Direct connection between patients and healthcare providers
- **Secure Data Exchange**: Cryptographically secure medical record sharing
- **Decentralized Trust**: Blockchain-based reputation and verification systems

### 🚀 Key Features

#### Medical Record Management
- **Granular Access Control**: Fine-tuned permissions for different data types
- **Audit Trail**: Immutable history of data access and modifications  
- **Cross-Provider Interoperability**: Standardized data formats across healthcare systems
- **Emergency Access Protocols**: Secure emergency medical record access

#### Healthcare Service Marketplace
- **Provider Discovery**: Find healthcare services by specialty, location, and ratings
- **Reputation System**: Transparent provider ratings and patient feedback
- **Service Booking**: Direct appointment scheduling with smart contract escrow
- **Payment Processing**: Automated, secure payment handling

## Contract Architecture

```
┌─────────────────────────────────────────────────────────┐
│                     Healthcare DApp                     │
├─────────────────────────────────────────────────────────┤
│                                                         │
│  ┌──────────────────────────┐  ┌─────────────────────┐  │
│  │   Medical Record         │  │   Healthcare        │  │
│  │   Management Contract    │  │   Service           │  │
│  │                          │  │   Marketplace       │  │
│  │  • Patient Records       │  │                     │  │
│  │  • Access Permissions    │  │  • Provider Profiles│  │
│  │  • Data Sharing          │  │  • Service Listings │  │
│  │  • Audit Logs            │  │  • Booking System   │  │
│  │  • Emergency Access      │  │  • Reputation       │  │
│  └──────────────────────────┘  │  • Payments         │  │
│              │                  └─────────────────────┘  │
│              │                            │              │
│              └────────────────────────────┘              │
│                                                         │
├─────────────────────────────────────────────────────────┤
│                    Stacks Blockchain                    │
└─────────────────────────────────────────────────────────┘
```

## Smart Contracts

### 1. Medical Record Management (`medical-record-management.clar`)
- **Patient Registration**: Secure patient identity management
- **Record Storage**: IPFS hash storage with metadata
- **Permission Management**: Role-based access control (RBAC)
- **Data Sharing**: Controlled sharing with healthcare providers
- **Audit Logging**: Complete access and modification history

### 2. Healthcare Service Marketplace (`healthcare-service-marketplace.clar`)
- **Provider Registration**: Healthcare provider onboarding and verification
- **Service Catalog**: Comprehensive service listings and categories
- **Booking Engine**: Appointment scheduling with conflict prevention
- **Reputation System**: Rating and review mechanism
- **Payment Escrow**: Secure payment holding and release

## Getting Started

### Prerequisites
- [Clarinet](https://github.com/hirosystems/clarinet) CLI tool
- [Node.js](https://nodejs.org/) v16+
- [Stacks Wallet](https://www.hiro.so/wallet) for testing

### Installation

1. **Clone the repository**
```bash
git clone https://github.com/vaporizerall/decentralized-healthcare-contract.git
cd decentralized-healthcare-contract
```

2. **Install dependencies**
```bash
npm install
```

3. **Check contract syntax**
```bash
clarinet check
```

4. **Run tests**
```bash
clarinet test
```

### Development Workflow

#### Contract Development
```bash
# Create new contract
clarinet contract new <contract-name>

# Check all contracts
clarinet check

# Run specific test
clarinet test --filter <test-name>

# Run with coverage
clarinet test --coverage
```

#### Local Testing
```bash
# Start local node
clarinet integrate

# Deploy contracts
clarinet deployments generate --devnet

# Apply deployments
clarinet deployments apply
```

## Testing

### Unit Tests
Each contract includes comprehensive unit tests covering:
- **Happy Path Scenarios**: Normal operation flows
- **Edge Cases**: Boundary conditions and limits  
- **Error Conditions**: Invalid inputs and unauthorized access
- **Integration Tests**: Contract interaction scenarios

### Test Coverage
- Minimum 90% code coverage required
- All public functions must have test coverage
- Error conditions must be explicitly tested

### Running Tests
```bash
# Run all tests
npm test

# Run with coverage report
npm run test:coverage

# Run specific test file
clarinet test tests/medical-record-management_test.ts
```

## Deployment

### Testnet Deployment
```bash
# Configure testnet
clarinet deployments generate --testnet

# Deploy to testnet
clarinet deployments apply --testnet
```

### Mainnet Deployment
```bash
# Configure mainnet
clarinet deployments generate --mainnet

# Deploy to mainnet (requires mainnet STX)
clarinet deployments apply --mainnet
```

## API Reference

### Medical Record Management Contract

#### Public Functions
- `register-patient(name, contact-info)`: Register new patient
- `add-medical-record(record-hash, metadata)`: Add medical record
- `grant-access(provider, record-id, permissions)`: Grant provider access
- `revoke-access(provider, record-id)`: Revoke provider access
- `get-patient-records(patient-id)`: Retrieve patient records

#### Read-Only Functions
- `get-record-metadata(record-id)`: Get record information
- `check-access-permission(provider, record-id)`: Verify access rights
- `get-audit-trail(record-id)`: Get access history

### Healthcare Service Marketplace Contract

#### Public Functions
- `register-provider(name, specialties, credentials)`: Register healthcare provider
- `create-service-listing(service-details, price)`: List healthcare service
- `book-appointment(provider, service-id, datetime)`: Book appointment
- `complete-appointment(booking-id)`: Mark appointment complete
- `submit-rating(booking-id, rating, review)`: Rate provider

#### Read-Only Functions
- `get-provider-profile(provider-id)`: Get provider information
- `search-services(specialty, location)`: Find services
- `get-provider-ratings(provider-id)`: Get provider reputation
- `get-booking-details(booking-id)`: Get appointment information

## Contributing

We welcome contributions! Please follow these guidelines:

### Code Standards
- Follow [Clarity coding standards](https://clarity-lang.org/reference)
- Write comprehensive tests for all new features
- Maintain minimum 90% test coverage
- Use descriptive variable and function names

### Pull Request Process
1. **Fork** the repository
2. **Create** a feature branch (`git checkout -b feature/amazing-feature`)
3. **Implement** your changes with tests
4. **Verify** all tests pass (`clarinet test`)
5. **Commit** your changes (`git commit -m 'Add amazing feature'`)
6. **Push** to your branch (`git push origin feature/amazing-feature`)
7. **Open** a Pull Request with detailed description

### Development Setup
```bash
# Install development dependencies
npm install --dev

# Run linting
npm run lint

# Format code
npm run format

# Run full test suite
npm run test:full
```

## Security

### Security Model
- **Zero-Knowledge Architecture**: Sensitive data stored off-chain with on-chain hashes
- **Multi-Signature Controls**: Critical operations require multiple approvals
- **Time-Locked Functions**: Emergency functions with time delays
- **Access Control**: Role-based permissions with revocation capabilities

### Audit Status
- [ ] Internal security review completed
- [ ] External security audit pending
- [ ] Bug bounty program active

### Reporting Vulnerabilities
Please report security vulnerabilities to: security@healthcare-dapp.com

## License

This project is licensed under the MIT License - see the [LICENSE](LICENSE) file for details.

## Support

- **Documentation**: [Full API Documentation](https://docs.healthcare-dapp.com)
- **Discord**: [Community Chat](https://discord.gg/healthcare-dapp)
- **Issues**: [GitHub Issues](https://github.com/vaporizerall/decentralized-healthcare-contract/issues)
- **Email**: support@healthcare-dapp.com

---

Built with ❤️ using [Clarinet](https://github.com/hirosystems/clarinet) and [Stacks](https://www.stacks.co/)