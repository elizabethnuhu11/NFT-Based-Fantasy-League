# ⚽ NFT-Based Fantasy League 🏆

A Clarity smart contract that creates fantasy sports leagues using NFT players with dynamic statistics.

## 🎮 Features

- 🎯 **NFT Players**: Each player is a unique NFT with dynamic stats
- 📊 **Dynamic Stats**: Attack, Defense, Speed, Stamina, and Experience
- 🏅 **Fantasy Leagues**: Create and join competitive leagues
- 💰 **Entry Fees**: STX-based league entry system
- 🏆 **Weekly Scoring**: Performance-based scoring with randomness
- 📈 **Experience Growth**: Players gain experience over time

## 🛠️ Player Stats

Each NFT player has five core attributes:
- **Attack** (1-100): Offensive capability
- **Defense** (1-100): Defensive strength  
- **Speed** (1-100): Movement and reaction speed
- **Stamina** (1-100): Endurance and consistency
- **Experience**: Grows through league participation

## 🎯 Usage

### Mint a Player NFT
```clarity
(contract-call? .NFT-Based-Fantasy-League mint-player 'SP1ABC... "Forward" "https://player-metadata.com/1")
```

### Create a Fantasy League
```clarity
(contract-call? .NFT-Based-Fantasy-League create-league "Premier League" u10 u500000)
```

### Join a League
```clarity
(contract-call? .NFT-Based-Fantasy-League join-league u1 u1)
```

### Set Weekly Performance Score
```clarity
(contract-call? .NFT-Based-Fantasy-League set-weekly-score u1 u1 u1)
```

## 🔧 Setup

1. Deploy the contract using Clarinet
2. Set mint price: `(contract-call? .NFT-Based-Fantasy-League set-mint-price u2000000)`
3. Mint player NFTs with unique positions and stats
4. Create leagues and start competing!

## 🎲 Scoring System

Player performance combines:
- Base stats (attack × 2 + defense + speed × 3 + stamina + experience × 2)
- Weekly randomness factor (0-99)
- Experience bonuses from previous games

## 💎 Contract Functions

### Read Functions
- `get-player-stats` - View player attributes
- `get-league-info` - League details and status
- `calculate-player-performance` - Base performance score
- `get-player-score` - Weekly performance history

### Write Functions
- `mint-player` - Create new player NFT
- `create-league` - Start new fantasy league
- `join-league` - Enter league with player
- `set-weekly-score` - Record weekly performance
- `update-player-stats` - Modify player attributes (owner only)

## 🚀 Getting Started

1. **Mint Players**: Create your team of NFT players
2. **Join Leagues**: Enter competitions with entry fees
3. **Compete Weekly**: Scores calculated automatically
4. **Earn Experience**: Players improve through participation
5. **Win Prizes**: Top performers share the prize pool
