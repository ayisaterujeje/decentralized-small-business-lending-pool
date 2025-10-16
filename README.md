# Decentralized Small Business Lending Pool

## Overview

The Decentralized Small Business Lending Pool is a blockchain-based community lending platform that connects lenders with small businesses seeking microloans, featuring peer-to-peer funding, credit assessment, flexible repayment terms, and transparent performance tracking.

## Market Context

Small businesses are the backbone of economies worldwide, yet **43% lack adequate funding** due to barriers in traditional lending systems. The small business lending market exceeds **$700 billion annually**, with significant unmet demand. Platforms like **Kiva** have demonstrated the power of community lending, facilitating **$1.7B+** in microloans with **96% repayment rates**.

### Market Challenges Addressed
- **Access to Capital**: Many small businesses face inadequate credit options and high interest rates
- **Credit Assessment Gaps**: Traditional models often overlook alternative data sources and business performance indicators
- **High Transaction Costs**: Centralized platforms add overhead and delays
- **Lack of Transparency**: Opacity in loan performance and allocation of funds

## System Architecture

This platform consists of two core smart contracts that work together to build a comprehensive lending ecosystem:

### 1. Credit Assessment Engine
- **Purpose**: Evaluate borrower creditworthiness and loan eligibility using alternative data and performance metrics
- **Key Features**:
  - Multi-factor risk scoring based on revenue trends, cash flow, and business plans
  - Dynamic loan term calculation (APR, repayment schedule)
  - Risk-adjusted loan limits and eligibility assessment
  - Continuous performance monitoring and score updates

### 2. Peer Funding Coordinator
- **Purpose**: Coordinate peer-to-peer funding pools, match lenders to borrowers, and manage distributions
- **Key Features**:
  - Lender contribution management and pool tracking
  - Loan disbursement and automated repayment processing
  - Late payment handling and penalty management
  - Return distribution to lenders based on pro-rata shares

## Key Benefits

### For Borrowers
- **Accessible Capital**: Lower barriers and flexible terms for small businesses
- **Fair Assessment**: Alternative data used to evaluate true risk and potential
- **Transparent Terms**: Clear interest rates, fee structures, and repayment schedules
- **Performance-Based**: Dynamic adjustments reflecting real business performance

### For Lenders
- **Diversified Exposure**: Fund multiple small business loans to reduce risk
- **Transparent Tracking**: Live performance metrics and repayment status
- **Automated Returns**: On-chain repayment distribution and accounting
- **Social Impact**: Support local businesses and job creation with measurable outcomes

## Technology Stack

- **Blockchain**: Stacks blockchain for secure, decentralized operations
- **Smart Contracts**: Clarity language for precise and auditable logic
- **Data Inputs**: On-chain data with optional off-chain oracles for revenue proxies
- **Payments**: STX-based loan disbursements and repayments

## Economic Model

### Revenue Streams
- **Origination Fees**: 1-3% paid by borrowers upon loan approval
- **Servicing Fees**: 0.5-1% of repayments to support platform operations
- **Risk Premiums**: Dynamic interest adjustments based on risk scores

### Cost Advantages
- **Lower Overhead**: Automated on-chain processes reduce administrative burden
- **Faster Processing**: Rapid credit decisioning and disbursement
- **Risk Alignment**: Interest rates better reflect actual performance

## Getting Started

This project uses Clarinet for smart contract development and testing.

### Prerequisites
- Clarinet CLI installed
- Node.js and npm
- Git
- Stacks wallet for blockchain interactions

### Installation
```bash
git clone <repository-url>
cd decentralized-small-business-lending-pool
clarinet check
```

### Testing
```bash
clarinet test
```

## Contract Structure

The system is built with two interconnected smart contracts:

- `credit-assessment-engine.clar`: Calculates risk scores and determines loan eligibility and terms
- `peer-funding-coordinator.clar`: Coordinates contributions, disbursements, and repayments

## Roadmap

### Phase 1 (Current)
- Core credit scoring and funding flows
- Basic loan requests, approvals, and repayments
- Pro-rata distribution engine

### Phase 2 (Next 6 months)
- Advanced risk modeling with additional performance signals
- Liquidity pools with multiple risk tranches
- Automated refinancing options

### Phase 3 (12+ months)
- Cross-border lending with FX support
- Risk insurance and default protection pools
- Integration with accounting and POS systems

## Impact Vision

This platform aims to democratize access to capital for small businesses, improve risk evaluation, and create transparent, community-driven lending markets with measurable impact and sustainable returns.