# Bridgesafe 🌉

**Bridge Safety Oracle – Inspectors log verified condition reports**

Bridgesafe is a decentralized bridge safety monitoring system built on the Stacks blockchain using Clarity smart contracts. It enables certified inspectors to log verified condition reports for infrastructure monitoring and public safety transparency.

## Overview

Bridgesafe revolutionizes infrastructure safety monitoring by providing a trustless, transparent platform where bridge inspections and condition reports are permanently recorded on the blockchain. Each inspection is immutable once submitted, and all reports are cryptographically verified and publicly auditable.

## Key Features

### 🏗️ **Bridge Registration**
- Register bridges with complete metadata and location data
- Immutable bridge records stored on-chain
- Automatic bridge ID generation
- Owner and authority management

### 📋 **Inspection Reporting**
- Certified inspectors can submit condition reports
- Structured inspection data with severity ratings
- Digital signature verification for authenticity
- Real-time safety status updates

### 🔒 **Security & Transparency**
- All inspection data permanently stored on blockchain
- Tamper-proof inspection records
- Public audit trail for all safety reports
- Decentralized verification system

### ⚠️ **Safety Monitoring**
- Real-time bridge condition tracking
- Severity-based alert system
- Historical inspection timeline
- Emergency reporting capabilities

## Smart Contract Architecture

### 1. **Bridge Registry Contract** (`bridge-registry.clar`)
- Core bridge registration and management
- Bridge metadata storage and retrieval
- Owner authorization and permissions
- Bridge status and operational data

### 2. **Inspection Oracle Contract** (`inspection-oracle.clar`)
- Inspector certification and management
- Inspection report submission and validation
- Safety rating calculations and aggregation
- Emergency alert system

## Technical Specifications

### Data Structures

**Bridge Object:**
```clarity
{
  id: uint,
  name: (string-ascii 100),
  location: (string-ascii 200),
  bridge-type: (string-ascii 50),
  construction-year: uint,
  owner: principal,
  authority: principal,
  current-status: (string-ascii 20),
  last-inspection: uint,
  safety-rating: uint
}
```

**Inspection Report:**
```clarity
{
  bridge-id: uint,
  inspector: principal,
  inspection-date: uint,
  severity-score: uint,
  condition-notes: (string-utf8 500),
  recommendations: (string-utf8 300),
  next-inspection: uint,
  verified: bool
}
```

### Key Functions

#### Bridge Management
- `register-bridge`: Register a new bridge with full metadata
- `get-bridge`: Retrieve bridge details by ID
- `update-bridge-status`: Update operational status
- `get-bridge-count`: Get total number of registered bridges

#### Inspection Operations
- `certify-inspector`: Authorize inspectors to submit reports
- `submit-inspection`: Submit verified inspection report
- `get-inspection`: Retrieve inspection report details
- `calculate-safety-rating`: Compute aggregate safety scores

### Security Features

1. **Inspector Certification**: Only certified inspectors can submit reports
2. **Digital Verification**: All reports are cryptographically validated
3. **Access Control**: Proper authorization for sensitive operations
4. **Data Integrity**: Immutable inspection records once submitted
5. **Emergency Protocols**: Fast-track reporting for critical issues

## Usage Examples

### Registering a Bridge
```clarity
(register-bridge 
  "Golden Gate Bridge"
  "San Francisco, CA, USA"
  "Suspension"
  u1937
  'SP1EXAMPLE...
  'SP2AUTHORITY...)
```

### Submitting an Inspection
```clarity
(submit-inspection 
  u1 
  u85
  "Bridge deck shows minor wear but structurally sound"
  "Routine maintenance recommended in 6 months"
  u1640995200) ;; Next inspection timestamp
```

### Checking Bridge Status
```clarity
(get-bridge u1)
```

## Development Setup

### Prerequisites
- Clarinet CLI installed
- Node.js and npm
- Git

### Installation
1. Clone the repository
2. Install dependencies: `npm install`
3. Run tests: `npm test`
4. Check contracts: `clarinet check`

### Testing
The project includes comprehensive test suites covering:
- Bridge registration and validation
- Inspector certification process
- Inspection report submission and verification
- Safety rating calculations
- Edge cases and error conditions

## Security Considerations

- **Inspector Authentication**: Stacks blockchain handles identity verification
- **Report Integrity**: Once submitted, inspection data cannot be modified
- **Access Controls**: Only certified inspectors can submit reports
- **Data Transparency**: All inspection records are publicly accessible
- **Emergency Reporting**: Priority handling for critical safety issues

## Future Enhancements

- Integration with IoT sensors for real-time monitoring
- Mobile application for field inspectors
- Machine learning for predictive maintenance
- Integration with government databases
- Multi-signature approval for critical repairs
- Automated alert systems for emergency services

## Contributing

We welcome contributions to improve Bridgesafe. Please follow the standard GitHub workflow:
1. Fork the repository
2. Create a feature branch
3. Make your changes
4. Add tests for new functionality
5. Submit a pull request

## License

This project is open source and available under the MIT License.

## Contact

For questions, suggestions, or support, please open an issue on GitHub.

---

**Bridgesafe: Ensuring Infrastructure Safety Through Blockchain Transparency** 🛡️
