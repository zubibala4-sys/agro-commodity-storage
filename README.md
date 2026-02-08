A blockchain-based system for managing warehouse receipts as NFTs, enabling farmers and traders to tokenize harvested crops and prove ownership of stored agricultural commodities.

## Overview

This smart contract system transforms traditional warehouse receipts into digital NFTs, allowing agricultural commodities stored in verified facilities to be traded, used as collateral, or transferred without physically moving the goods.

## Core Features

### Warehouse Receipt NFTs
- Each stored batch of agricultural commodities receives a unique NFT
- Receipts contain commodity type, quantity, quality grade, and storage location
- Ownership transfers reflect actual trading of the underlying commodities

### Verified Storage Facilities
- Only approved warehouses can issue storage receipts
- Warehouse operators stake collateral to guarantee receipt validity
- Multi-signature verification for high-value commodity batches

### Quality Certification
- Inspector accounts can certify commodity quality grades
- Periodic re-inspection updates maintain accurate valuations
- Quality degradation tracking over storage duration

### Collateral Management
- Warehouse operators must maintain minimum collateral ratios
- Slashing mechanisms for fraudulent or lost commodities
- Insurance pool contributions from receipt issuance fees

### Trading & Transfer
- Peer-to-peer receipt transfers between parties
- Batch splitting for partial commodity sales
- Receipt merging for consolidated storage lots

## Technical Specifications

- Built with Clarity smart contract language
- Designed for Stacks blockchain deployment
- No external contract dependencies
- Simple and auditable codebase

## Getting Started

### Prerequisites
- Clarinet CLI installed
- Node.js and npm

### Installation
```bash
npm install
```

### Testing
```bash
clarinet check
clarinet test
```

### Contract Deployment
Follow Clarinet deployment documentation for your target network (mainnet/testnet).

## Contract Functions

### Administrative
- `register-warehouse`: Add verified storage facility
- `register-inspector`: Add quality certification authority
- `update-collateral-requirement`: Adjust warehouse collateral ratios

### Warehouse Operations
- `deposit-collateral`: Warehouse stakes security funds
- `issue-receipt`: Create NFT for newly stored commodity batch
- `release-commodity`: Burn receipt when goods are physically withdrawn
- `update-storage-location`: Reflect internal warehouse movements

### Quality Management
- `certify-quality`: Inspector assigns grade to commodity batch
- `update-quality`: Re-inspection after storage period
- `flag-degradation`: Mark quality issues requiring attention

### Trading & Ownership
- `transfer-receipt`: Send receipt NFT to new owner
- `split-receipt`: Divide batch into multiple smaller receipts
- `merge-receipts`: Combine receipts for same commodity at same location
- `set-sale-price`: List receipt for purchase
- `purchase-receipt`: Buy listed receipt with STX

### Information Queries
- `get-receipt-details`: Retrieve commodity information
- `get-warehouse-info`: Check facility verification status
- `get-quality-certification`: View inspector certifications
- `check-collateral-status`: Verify warehouse collateral health

## Security Model

1. **Warehouse Verification**: Only pre-approved facilities can issue receipts
2. **Collateral Requirements**: Warehouses maintain 150% collateral ratio
3. **Inspector Certification**: Independent quality verification
4. **Slashing Protection**: Fraudulent activity results in collateral loss
5. **Insurance Pool**: Community-funded compensation for systemic failures

## Use Cases

- **Farmers**: Store harvests and receive tradable digital receipts
- **Traders**: Buy and sell commodity receipts without physical logistics
- **Lenders**: Accept receipts as loan collateral with transparent valuation
- **Warehouses**: Earn fees for verified storage services
- **Inspectors**: Provide quality certification services

## License

MIT
