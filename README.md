# VaxFlow

A verifiable supply chain protocol that tokenizes vaccine units and monitors cold chain data via decentralized oracles on the Stacks blockchain.

## Table of Contents

- [Overview](#overview)
- [Features](#features)
- [Technical Specifications](#technical-specifications)
- [Installation](#installation)
- [Usage Examples](#usage-examples)
- [Contract Functions Documentation](#contract-functions-documentation)
- [Deployment Guide](#deployment-guide)
- [Security Notes](#security-notes)
- [License](#license)

## Overview

VaxFlow addresses the critical challenge of vaccine supply chain integrity by providing an immutable, transparent, and verifiable record of vaccine handling from manufacturing to administration. Built on Stacks blockchain using Clarity smart contracts, VaxFlow ensures that every vaccine unit can be traced, temperature-monitored, and verified for safety before administration.

The protocol leverages:
- **NFT Tokenization**: Each vaccine unit is represented as a unique non-fungible token
- **Decentralized Oracles**: Temperature data is submitted by registered oracle networks
- **Immutable Audit Trail**: Complete custody chain and temperature history stored on-chain

## Features

### Vaccine Unit Tokenization
- Each vaccine unit is minted as a unique NFT with comprehensive metadata
- Tracks batch ID, manufacturer, manufacture date, expiry date, and vaccine type
- Immutable record of ownership and custody transfers

### Cold Chain Monitoring
- Real-time temperature recording via decentralized oracles
- Safe temperature range: -80C to 8C (configurable for different vaccine types)
- Automatic compromise detection when temperatures exceed safe thresholds
- Complete temperature history with timestamps and location data

### Supply Chain Custody Tracking
- Full custody chain from manufacturer to healthcare facility
- Transfer logging with location, timestamp, and notes
- Role-based access control for handlers (manufacturers, distributors, healthcare)

### Lifecycle Status Management
- Manufactured: Initial state after minting
- In-Transit: During supply chain movement
- In-Storage: At distribution or healthcare facilities
- Delivered: Reached final destination
- Administered: Final state when vaccine is used
- Compromised: Temperature breach detected

### Verification and Safety Checks
- Verify vaccine authenticity and ownership
- Check cold chain integrity
- Validate expiry status
- Confirm vaccine has not been compromised

## Technical Specifications

| Specification | Value |
|---------------|-------|
| Blockchain | Stacks (Bitcoin L2) |
| Smart Contract Language | Clarity |
| Token Standard | SIP-009 (NFT) |
| Temperature Precision | Tenths of degrees Celsius |
| Safe Temperature Range | -80C to 8C (-800 to 80 in contract units) |
| Contract Version | 1.0.0 |

### Data Structures

**Vaccine Metadata**
```clarity
{
    batch-id: (string-ascii 32),
    manufacturer: principal,
    manufacture-date: uint,
    expiry-date: uint,
    vaccine-type: (string-ascii 64),
    current-holder: principal,
    status: uint,
    is-compromised: bool
}
```

**Temperature Reading**
```clarity
{
    temperature: int,
    timestamp: uint,
    location: (string-ascii 64),
    oracle: principal
}
```

**Custody Log Entry**
```clarity
{
    from: principal,
    to: principal,
    timestamp: uint,
    location: (string-ascii 64),
    notes: (string-ascii 128)
}
```

### Error Codes

| Code | Constant | Description |
|------|----------|-------------|
| u100 | ERR-NOT-AUTHORIZED | Caller lacks required permissions |
| u101 | ERR-VACCINE-NOT-FOUND | Vaccine ID does not exist |
| u102 | ERR-VACCINE-ALREADY-EXISTS | Vaccine with this ID already minted |
| u103 | ERR-INVALID-TEMPERATURE | Temperature value out of valid range |
| u104 | ERR-ORACLE-NOT-REGISTERED | Oracle not registered or inactive |
| u105 | ERR-VACCINE-COMPROMISED | Operation blocked due to compromised status |
| u106 | ERR-INVALID-STATUS | Invalid status value provided |
| u107 | ERR-TRANSFER-NOT-ALLOWED | Transfer blocked (e.g., already administered) |
| u108 | ERR-ALREADY-REGISTERED | Handler or oracle already registered |

## Installation

### Prerequisites

- [Clarinet](https://github.com/hirosystems/clarinet) v1.0.0 or higher
- [Node.js](https://nodejs.org/) v16 or higher
- [Stacks CLI](https://docs.stacks.co/references/stacks-cli) (for deployment)

### Setup

1. Clone the repository:
```bash
git clone https://github.com/your-org/VaxFlow.git
cd VaxFlow
```

2. Install dependencies:
```bash
cd VaxFlow_contract
npm install
```

3. Verify the setup:
```bash
clarinet check
```

4. Run tests:
```bash
clarinet test
```

Or using Vitest:
```bash
npm test
```

## Usage Examples

### Registering Handlers and Oracles

```clarity
;; Contract owner registers a manufacturer
(contract-call? .VaxFlow register-handler
    'SP2MANUFACTURER...
    "manufacturer"
    "PharmaCorp Inc.")

;; Contract owner registers a distributor
(contract-call? .VaxFlow register-handler
    'SP2DISTRIBUTOR...
    "distributor"
    "MedLogistics Ltd.")

;; Contract owner registers a healthcare facility
(contract-call? .VaxFlow register-handler
    'SP2HEALTHCARE...
    "healthcare"
    "City General Hospital")

;; Contract owner registers an oracle
(contract-call? .VaxFlow register-oracle
    'SP2ORACLE...
    "ChainLink Temperature Oracle")
```

### Minting Vaccine Units

```clarity
;; Manufacturer mints a new vaccine unit
(contract-call? .VaxFlow mint-vaccine
    "BATCH-2024-001"     ;; batch-id
    u500000              ;; expiry-date (block height)
    "COVID-19 mRNA")     ;; vaccine-type

;; Returns: (ok u1) - the new vaccine ID
```

### Recording Temperature Data

```clarity
;; Oracle submits temperature reading
;; Temperature is in tenths of degrees: -25 = -2.5C
(contract-call? .VaxFlow submit-temperature-reading
    u1                   ;; vaccine-id
    -25                  ;; temperature (-2.5C)
    "Warehouse A, Shelf B3")  ;; location

;; Returns: (ok { recorded: true, compromised: false })

;; If temperature exceeds safe range (e.g., 100 = 10C):
;; Returns: (ok { recorded: true, compromised: true })
;; Vaccine status automatically set to COMPROMISED
```

### Transferring Custody

```clarity
;; Current holder transfers to next handler in supply chain
(contract-call? .VaxFlow transfer-custody
    u1                           ;; vaccine-id
    'SP2DISTRIBUTOR...           ;; recipient
    "Distribution Center Alpha"  ;; location
    "Standard cold chain transfer, temp verified")  ;; notes
```

### Updating Status and Administration

```clarity
;; Update status to IN-STORAGE
(contract-call? .VaxFlow update-status u1 u3)

;; Healthcare facility administers the vaccine (final state)
(contract-call? .VaxFlow administer-vaccine u1)
```

### Querying Vaccine Data

```clarity
;; Get complete vaccine metadata
(contract-call? .VaxFlow get-vaccine u1)

;; Check if vaccine is safe (not compromised, not expired)
(contract-call? .VaxFlow is-vaccine-safe u1)

;; Verify complete cold chain integrity
(contract-call? .VaxFlow verify-cold-chain u1)

;; Get specific temperature reading
(contract-call? .VaxFlow get-temperature-reading u1 u0)

;; Get custody transfer record
(contract-call? .VaxFlow get-custody-record u1 u0)

;; Get total readings/transfers count
(contract-call? .VaxFlow get-reading-count u1)
(contract-call? .VaxFlow get-transfer-count u1)
```

## Contract Functions Documentation

### Administrative Functions

#### `register-handler`
Registers an authorized handler in the supply chain.

| Parameter | Type | Description |
|-----------|------|-------------|
| handler | principal | Address of the handler |
| handler-type | string-ascii 32 | Type: "manufacturer", "distributor", or "healthcare" |
| name | string-ascii 64 | Display name of the handler |

**Access**: Contract owner only

---

#### `register-oracle`
Registers a new oracle for temperature submissions.

| Parameter | Type | Description |
|-----------|------|-------------|
| oracle | principal | Address of the oracle |
| name | string-ascii 64 | Display name of the oracle |

**Access**: Contract owner only

---

#### `deactivate-oracle`
Deactivates a registered oracle.

| Parameter | Type | Description |
|-----------|------|-------------|
| oracle | principal | Address of the oracle to deactivate |

**Access**: Contract owner only

---

### Core Functions

#### `mint-vaccine`
Mints a new vaccine unit as an NFT.

| Parameter | Type | Description |
|-----------|------|-------------|
| batch-id | string-ascii 32 | Manufacturing batch identifier |
| expiry-date | uint | Block height representing expiry |
| vaccine-type | string-ascii 64 | Type/name of vaccine |

**Access**: Authorized manufacturers only
**Returns**: `(ok uint)` - The new vaccine ID

---

#### `submit-temperature-reading`
Records a temperature reading for a vaccine unit.

| Parameter | Type | Description |
|-----------|------|-------------|
| vaccine-id | uint | ID of the vaccine unit |
| temperature | int | Temperature in tenths of degrees Celsius |
| location | string-ascii 64 | Current location description |

**Access**: Active registered oracles only
**Returns**: `(ok { recorded: bool, compromised: bool })`

---

#### `transfer-custody`
Transfers vaccine custody to another authorized handler.

| Parameter | Type | Description |
|-----------|------|-------------|
| vaccine-id | uint | ID of the vaccine unit |
| recipient | principal | Address of the new holder |
| location | string-ascii 64 | Transfer location |
| notes | string-ascii 128 | Transfer notes |

**Access**: Current holder only
**Returns**: `(ok bool)`

---

#### `update-status`
Updates the status of a vaccine unit.

| Parameter | Type | Description |
|-----------|------|-------------|
| vaccine-id | uint | ID of the vaccine unit |
| new-status | uint | New status (1-5) |

**Access**: Current holder only

---

#### `administer-vaccine`
Marks a vaccine as administered (final state).

| Parameter | Type | Description |
|-----------|------|-------------|
| vaccine-id | uint | ID of the vaccine unit |

**Access**: Healthcare facilities only

---

### Read-Only Functions

| Function | Returns | Description |
|----------|---------|-------------|
| `get-vaccine(vaccine-id)` | Vaccine metadata | Full vaccine information |
| `get-temperature-reading(vaccine-id, index)` | Temperature record | Specific temperature reading |
| `get-reading-count(vaccine-id)` | uint | Number of temperature readings |
| `get-custody-record(vaccine-id, index)` | Custody record | Specific transfer record |
| `get-transfer-count(vaccine-id)` | uint | Number of custody transfers |
| `get-oracle(oracle)` | Oracle data | Oracle information |
| `get-handler(handler)` | Handler data | Handler information |
| `is-vaccine-safe(vaccine-id)` | bool | Safety check (not compromised, not expired) |
| `get-total-vaccines()` | uint | Total vaccines minted |
| `get-total-oracles()` | uint | Total registered oracles |
| `get-vaccine-owner(vaccine-id)` | principal | NFT owner address |
| `verify-cold-chain(vaccine-id)` | Verification result | Complete integrity check |

## Deployment Guide

### Local Development (Devnet)

1. Start the local Clarinet console:
```bash
cd VaxFlow_contract
clarinet console
```

2. The contract is automatically deployed in the console environment.

### Testnet Deployment

1. Configure your deployment settings in `settings/Testnet.toml`

2. Generate a deployment plan:
```bash
clarinet deployments generate --testnet
```

3. Deploy to testnet:
```bash
clarinet deployments apply --testnet
```

### Mainnet Deployment

1. Configure mainnet settings in `settings/Mainnet.toml`

2. Ensure your deployer wallet has sufficient STX for deployment fees

3. Generate and review deployment plan:
```bash
clarinet deployments generate --mainnet
```

4. Deploy to mainnet:
```bash
clarinet deployments apply --mainnet
```

### Post-Deployment Setup

After deployment, the contract owner must:

1. Register authorized manufacturers
2. Register authorized distributors
3. Register authorized healthcare facilities
4. Register temperature oracles

## Security Notes

### Access Control
- **Contract Owner**: Only the deploying address can register handlers and oracles
- **Manufacturers**: Only registered manufacturers can mint vaccine units
- **Current Holders**: Only the current holder can transfer custody or update status
- **Healthcare Facilities**: Only healthcare-type handlers can administer vaccines
- **Oracles**: Only active registered oracles can submit temperature readings

### Immutability Guarantees
- Once a vaccine is marked as compromised, the status cannot be reversed
- Temperature readings are permanently recorded and cannot be modified
- Custody transfer history is immutable
- Administered vaccines cannot be transferred

### Temperature Monitoring
- Temperature breaches automatically mark vaccines as compromised
- Safe range: -80C to 8C (suitable for most vaccine types)
- Oracles should be trusted entities with verified IoT sensors

### Best Practices

1. **Oracle Diversity**: Register multiple independent oracles to prevent single points of failure
2. **Regular Monitoring**: Query temperature readings regularly to detect issues early
3. **Handler Verification**: Thoroughly vet all handlers before registration
4. **Expiry Management**: Set appropriate expiry dates in block heights
5. **Audit Trails**: Use the verification functions before accepting vaccine transfers

### Limitations

- Temperature thresholds are fixed in contract constants; different vaccine types may require contract modifications
- Block height-based timestamps depend on block production rates
- On-chain storage costs increase with temperature reading frequency

### Upgrade Considerations

The contract does not include upgrade mechanisms. For production deployments, consider:
- Implementing a proxy pattern for upgradeability
- Using a multi-sig for contract ownership
- Deploying separate contracts for different vaccine types with specific temperature requirements

## License

This project is licensed under the MIT License. See the LICENSE file for details.

---

Built with Clarity on Stacks blockchain.
