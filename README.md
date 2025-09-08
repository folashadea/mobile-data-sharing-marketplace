# mobile-data-sharing-marketplace

Decentralized marketplace for mobile data sharing built on Stacks blockchain using Clarity smart contracts for data credit management and usage tracking.

## Overview

This project creates a peer-to-peer marketplace where mobile users can share their excess data allowances with others who need connectivity. The platform enables data monetization, provides affordable mobile internet access, and creates a sharing economy around mobile data resources through blockchain technology.

## Features

- **Data Credit Tokenization**: Convert mobile data allowances into tradeable digital credits
- **Peer-to-Peer Sharing**: Direct data sharing between mobile users without intermediaries
- **Usage Tracking**: Real-time monitoring and validation of data consumption
- **Flexible Pricing**: Market-driven pricing for data credits based on supply and demand
- **Quality Assurance**: Service level agreements and quality monitoring for shared data

## Smart Contracts

### Data Credits Contract
Implements a fungible token system representing mobile data allowances, enabling users to tokenize their unused data and create liquid markets for mobile connectivity.

### Usage Tracker Contract
Manages real-time tracking of data consumption, validates usage against credits, and ensures fair billing and settlement between data providers and consumers.

## Getting Started

1. Install Clarinet: `npm install -g @hirosystems/clarinet-cli`
2. Clone this repository
3. Run `clarinet check` to verify contract validity
4. Deploy to testnet or mainnet as needed

## Architecture

The system consists of two integrated smart contracts:

- `data-credits.clar` - Data allowance tokenization and marketplace operations
- `usage-tracker.clar` - Real-time usage monitoring and consumption validation

## Use Cases

- **Data Sharing**: Users with unlimited plans share data with pay-per-use customers
- **Travel Connectivity**: Tourists buy local data credits without roaming charges
- **Emergency Access**: Emergency data access when primary plan is exhausted
- **Corporate Plans**: Businesses redistribute data allowances among employees
- **IoT Connectivity**: Cost-effective data for Internet of Things devices

## Economic Benefits

- Data providers earn income from unused allowances
- Consumers access affordable data at competitive rates
- Reduced waste of unused mobile data allocations
- Market-driven pricing ensuring fair value for all participants

## License

MIT License - see LICENSE file for details.
