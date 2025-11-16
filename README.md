# ☀️ Shared Solar Energy DAO

A decentralized autonomous organization (DAO) that enables neighbors to collectively invest in solar infrastructure and transparently earn, trade, and redeem energy credits on the Stacks blockchain.

## 🌟 Features

- 💰 **Community Investment**: Neighbors can pool funds to invest in solar installations
- ⚡ **Energy Credits**: Earn credits based on energy generation and investment share  
- 🗳️ **Democratic Governance**: Vote on proposals for new installations and DAO decisions
- 💱 **Credit Trading**: Buy, sell, and transfer energy credits between members
- 🔄 **Credit Redemption**: Use credits for actual energy consumption
- 📊 **Transparent Tracking**: All transactions and energy generation recorded on-chain

## 🚀 Getting Started

### Prerequisites
- Clarinet CLI installed
- Stacks wallet for testing

### Installation

```bash
git clone <repository-url>
cd shared-solar-energy-dao
clarinet check
```

## 📋 Usage Instructions

### 1. Join the DAO 👥
```clarity
(contract-call? .shared-solar-energy-dao join-dao u1000)
```
Invest STX tokens to become a DAO member and gain voting power.

### 2. Create Proposals 📝
```clarity
(contract-call? .shared-solar-energy-dao create-proposal 
  "New Rooftop Installation" 
  "Install 10kW solar panels on community center" 
  u5000 
  "installation")
```

### 3. Vote on Proposals 🗳️
```clarity
(contract-call? .shared-solar-energy-dao vote-on-proposal u1 true)
```

### 4. Transfer Energy Credits ⚡
```clarity
(contract-call? .shared-solar-energy-dao transfer-energy-credits 
  'ST1NEIGHBOR123... u50)
```

### 5. Buy/Sell Credits 💰
```clarity
;; Buy credits from another member
(contract-call? .shared-solar-energy-dao buy-energy-credits 
  'ST1SELLER123... u25)

;; Sell credits (list for sale)
(contract-call? .shared-solar-energy-dao sell-energy-credits u100 u10)
```

### 6. Redeem Credits 🔄
```clarity
(contract-call? .shared-solar-energy-dao redeem-energy-credits u75)
```

## 🔍 Read-Only Functions

### Check Member Info
```clarity
(contract-call? .shared-solar-energy-dao get-member-info 'ST1MEMBER123...)
```

### View DAO Statistics
```clarity
(contract-call? .shared-solar-energy-dao get-dao-stats)
```

### Check Proposal Details
```clarity
(contract-call? .shared-solar-energy-dao get-proposal u1)
```

## 🏗️ Contract Architecture

### Core Components
- **Members**: Investment tracking, energy credits, voting power
- **Proposals**: Democratic decision-making for installations and governance
- **Solar Installations**: Physical infrastructure tracking
- **Energy Transactions**: Credit transfers and trading history
- **Credit System**: Earning, trading, and redemption mechanisms

### Key Data Structures
-
