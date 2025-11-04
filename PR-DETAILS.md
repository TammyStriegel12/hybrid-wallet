## Overview

This PR implements the wallet-oracle smart contract, providing decentralized price feeds and off-chain data aggregation for hybrid wallet operations.

## Changes

### Smart Contract Implementation

**wallet-oracle.clar** (290 lines)
- Multi-source oracle system with consensus
- Price feed submission and aggregation
- Asset management and support
- Oracle authorization and statistics
- Data freshness verification

### Key Features

1. **Oracle Management**
   - Self-service oracle registration
   - Authorization and revocation controls
   - Oracle performance tracking
   - Accuracy scoring system

2. **Asset Support**
   - Admin-managed asset whitelist
   - Multi-asset price tracking
   - Source management per asset
   - Support for up to 20 oracle sources per asset

3. **Price Feed System**
   - Individual oracle price submissions
   - Confidence levels for submissions
   - Timestamp tracking for freshness
   - Decimal precision support

4. **Price Aggregation**
   - Consensus-based aggregation
   - Configurable source threshold (default: 2)
   - Average price calculation
   - Deviation tracking
   - Stale data detection

5. **Data Quality**
   - 24-hour freshness window
   - Source count verification
   - Confidence scoring
   - Historical submission tracking

### Contract Functions

**Public Functions:**
- `register-oracle` - Register as price feed oracle
- `revoke-oracle` - Admin: revoke oracle authorization
- `add-asset` - Admin: add supported asset
- `remove-asset` - Admin: remove asset support
- `submit-price-feed` - Submit price data for asset
- `aggregate-price` - Compute aggregated price
- `set-consensus-threshold` - Admin: set minimum sources
- `set-deviation-tolerance` - Admin: set max deviation
- `transfer-admin` - Admin: transfer ownership

**Read-Only Functions:**
- `is-authorized-oracle` - Check oracle authorization
- `is-supported-asset` - Check asset support
- `get-price-feed` - Get individual oracle price
- `get-aggregated-price` - Get consensus price
- `get-asset-sources` - List oracles for asset
- `get-oracle-stats` - Get oracle performance stats
- `is-price-fresh` - Check price freshness
- `get-price-age` - Get blocks since last update
- `get-admin` - Current admin principal
- `get-consensus-threshold` - Current threshold
- `get-deviation-tolerance` - Current tolerance

## Technical Details

- **Language:** Clarity
- **Contract Size:** 290 lines
- **Error Codes:** 8 distinct error types
- **Data Maps:** 5 core data structures
- **Max Sources:** 20 oracles per asset
- **Freshness:** 144 blocks (~24 hours)
- **Default Threshold:** 2 sources minimum
- **Deviation Limit:** 5% (configurable to 50%)

## Security

- Authorization required for price submission
- Admin-only configuration changes
- Stale data rejection
- Consensus mechanism prevents manipulation
- Source diversity enforcement

## Oracle Features

- Multi-source price aggregation
- Confidence-weighted submissions
- Performance tracking and stats
- Automatic source management
- Time-based data validation

## Testing

Contract passes `clarinet check` with standard warnings for production readiness.

## Configuration

Updated `Clarinet.toml` with wallet-oracle contract configuration.
