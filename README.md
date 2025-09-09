# InvestHub: Micro-Investment Pools

## Overview

InvestHub is a blockchain-based platform built on the Stacks network that enables communities, particularly in villages and rural areas, to create tokenized investment clubs. The system allows members to pool resources, make collective investment decisions, and share returns proportionally based on their contributions.

## System Goals

- **Community Empowerment**: Enable small communities to pool resources for larger investment opportunities
- **Transparent Governance**: Provide clear, blockchain-recorded voting and decision-making processes
- **Proportional Benefits**: Ensure fair distribution of returns based on individual contributions
- **Accessibility**: Lower barriers to entry for investment opportunities through collective participation
- **Trust**: Leverage blockchain immutability to build trust among community members

## Architecture

### Core Contracts

1. **Investment Pool Contract** (`investment-pool.clar`)
   - Manages member registration and contributions
   - Tracks pool balances and member shares
   - Handles investment decisions and payouts
   - Provides administrative controls

2. **Token Manager Contract** (`token-manager.clar`)
   - Mints non-transferable pool share tokens
   - Manages token supply and member balances
   - Handles token burning for member exits
   - Tracks ownership percentages

### Key Features

- **Member Registration**: Community members can join investment pools
- **Contribution Tracking**: Secure recording of individual contributions
- **Share Calculation**: Automatic calculation of ownership percentages
- **Voting System**: Democratic decision-making for investment opportunities
- **Proportional Payouts**: Fair distribution of returns based on contribution
- **Exit Mechanism**: Members can leave pools and withdraw their proportional share

## Directory Structure

```
investhub/
├── contracts/           # Clarity smart contracts
│   ├── investment-pool.clar
│   └── token-manager.clar
├── tests/              # Contract tests
├── settings/           # Network configurations
│   ├── Devnet.toml
│   ├── Testnet.toml
│   └── Mainnet.toml
├── Clarinet.toml      # Project configuration
├── package.json       # Node.js dependencies
└── README.md         # Project documentation
```

## Getting Started

### Prerequisites

- [Clarinet](https://docs.hiro.so/clarinet) - Stacks smart contract development environment
- [Node.js](https://nodejs.org/) - For testing and development tools

### Installation

1. Clone the repository:
   ```bash
   git clone <repository-url>
   cd investhub
   ```

2. Install dependencies:
   ```bash
   npm install
   ```

3. Run tests:
   ```bash
   clarinet test
   npm test
   ```

### Development

To check contract syntax:
```bash
clarinet check
```

To run the interactive console:
```bash
clarinet console
```

## Use Cases

1. **Village Development Fund**: Communities can pool money for infrastructure projects
2. **Agricultural Investment**: Farmers can collectively invest in equipment or land
3. **Education Fund**: Families can create funds for educational opportunities
4. **Microfinance**: Small business loans funded by community pools
5. **Emergency Fund**: Collective savings for community emergencies

## Security Considerations

- All contracts are designed with security-first principles
- Input validation and error handling throughout
- Access controls for administrative functions
- Non-transferable tokens to prevent speculation
- Transparent and auditable operations

## Contributing

1. Fork the repository
2. Create a feature branch
3. Make your changes
4. Add tests for new functionality
5. Ensure all tests pass
6. Submit a pull request

## License

This project is open source and available under the MIT License.

## Contact

For questions, suggestions, or support, please open an issue in this repository.
