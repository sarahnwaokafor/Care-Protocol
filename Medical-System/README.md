# HealthChain: Blockchain-Based Medical Insurance Claims Platform

## Overview

HealthChain is a decentralized smart contract platform built on the Stacks blockchain that enables transparent, automated processing of healthcare insurance claims. The platform connects patients, medical providers, and insurance carriers in a trustless environment, facilitating claim submission, adjudication, payment processing, and emergency fund management for critical medical payment scenarios.

## Features

- Patient registration and coverage management
- Healthcare provider verification and credentialing
- Insurance carrier onboarding with coverage type configuration
- Automated claim submission and processing workflow
- Payment disbursement tracking and execution
- Emergency fund for critical medical payments
- Administrative access control system
- System-wide operational controls

## Architecture

### Core Entities

**Patients**
- Register with insurance policy details
- Track coverage limits and usage
- Submit claims through verified providers

**Healthcare Providers**
- Register with license and specialty information
- Require verification before submitting claims
- Receive payments for approved claims

**Insurance Carriers**
- Configure supported coverage types
- Process and adjudicate claims
- Execute payment transfers to providers

### Data Structures

The contract maintains several key data maps:

- `patients`: Patient insurance policy and coverage information
- `healthcare-providers`: Provider credentials and verification status
- `insurance-carriers`: Carrier configuration and coverage types
- `medical-claims`: Claim submission and processing records
- `claim-payments`: Payment transaction tracking

## Constants

### Timing Parameters
- `stacks-blocks-daily`: 144 blocks (approximately 24 hours)

### Size Limits
- `max-text-description`: 100 characters
- `max-identifier-chars`: 50 characters
- `max-coverage-options`: 10 coverage types
- `max-rejection-reason`: 200 characters

### Error Codes
- `ERR-OWNER-ONLY` (u100): Operation requires contract owner
- `ERR-NOT-FOUND` (u101): Requested entity does not exist
- `ERR-ALREADY-EXISTS` (u102): Entity already registered
- `ERR-INSUFFICIENT-FUNDS` (u103): Insufficient balance for operation
- `ERR-INVALID-AMOUNT` (u104): Invalid or zero amount provided
- `ERR-UNAUTHORIZED-ACCESS` (u105): Caller lacks required permissions
- `ERR-SYSTEM-PAUSED` (u106): System operations are paused
- `ERR-CLAIM-EXPIRED` (u107): Claim processing window expired
- `ERR-ALREADY-PROCESSED` (u108): Claim already adjudicated
- `ERR-COVERAGE-LIMIT-EXCEEDED` (u109): Claim exceeds available coverage
- `ERR-PROVIDER-NOT-VERIFIED` (u110): Provider not yet verified
- `ERR-INVALID-INPUT` (u111): Invalid input parameters
- `ERR-PAYMENT-FAILED` (u112): Payment execution failed
- `ERR-EMERGENCY-FUND-DEPLETED` (u113): Emergency reserves insufficient

## Public Functions

### Administrative Functions

**add-administrator**
```clarity
(add-administrator (new-admin principal))
```
Grant administrative privileges to an address. Only callable by contract owner.

**remove-administrator**
```clarity
(remove-administrator (admin-wallet principal))
```
Revoke administrative privileges from an address. Only callable by contract owner.

**toggle-system-status**
```clarity
(toggle-system-status)
```
Enable or disable system operations. Only callable by contract owner.

**fund-emergency-reserve**
```clarity
(fund-emergency-reserve)
```
Add STX funds to the emergency payment reserve. Callable by administrators.

### Patient Functions

**register-patient**
```clarity
(register-patient (name (string-ascii 100)) (policy-id (string-ascii 50)) (coverage-limit uint))
```
Register a new patient with insurance policy information and coverage limit.

**update-coverage-limit**
```clarity
(update-coverage-limit (patient-id uint) (new-limit uint))
```
Update a patient's maximum coverage amount. Requires administrator access.

### Provider Functions

**register-provider**
```clarity
(register-provider (name (string-ascii 100)) (license (string-ascii 50)) (medical-specialty (string-ascii 50)))
```
Register as a healthcare provider with credentials and specialty.

**verify-provider**
```clarity
(verify-provider (provider-id uint))
```
Verify a provider's credentials. Requires administrator access.

### Insurance Carrier Functions

**add-insurance-carrier**
```clarity
(add-insurance-carrier (carrier-id (string-ascii 50)) (name (string-ascii 100)) (supported-coverage (list 10 (string-ascii 50))))
```
Onboard a new insurance carrier with supported coverage types. Requires administrator access.

### Claim Processing Functions

**submit-claim**
```clarity
(submit-claim (patient-id uint) (provider-id uint) (carrier-id (string-ascii 50)) (service-details (string-ascii 100)) (amount uint))
```
Submit a medical claim for processing. Must be called by a verified provider.

**process-claim**
```clarity
(process-claim (claim-id uint) (is-approved bool) (approved-payment (optional uint)) (rejection-notes (optional (string-ascii 200))))
```
Approve or reject a claim. Requires administrator access. Creates payment record if approved.

### Payment Functions

**complete-payment**
```clarity
(complete-payment (payment-id uint))
```
Execute payment transfer from carrier to provider. Must be called by the carrier wallet.

**emergency-payment**
```clarity
(emergency-payment (payment-id uint))
```
Disburse payment from emergency reserves. Requires administrator access.

## Read-Only Functions

**get-patient**
```clarity
(get-patient (patient-id uint))
```
Retrieve patient information by ID.

**get-provider**
```clarity
(get-provider (provider-id uint))
```
Retrieve provider information by ID.

**get-claim**
```clarity
(get-claim (claim-id uint))
```
Retrieve claim information by ID.

**get-payment**
```clarity
(get-payment (payment-id uint))
```
Retrieve payment information by ID.

**get-patient-id**
```clarity
(get-patient-id (wallet principal))
```
Get patient ID from wallet address.

**get-provider-id**
```clarity
(get-provider-id (wallet principal))
```
Get provider ID from wallet address.

**get-carrier**
```clarity
(get-carrier (carrier-id (string-ascii 50)))
```
Retrieve insurance carrier information.

**get-platform-stats**
```clarity
(get-platform-stats)
```
Get overall platform statistics including total counts and emergency reserves.

**get-remaining-coverage**
```clarity
(get-remaining-coverage (patient-id uint))
```
Calculate remaining coverage available for a patient.

**is-claim-expired**
```clarity
(is-claim-expired (claim-id uint))
```
Check if a claim has exceeded its processing window.

## Workflow

### Typical Claim Processing Flow

1. **Setup Phase**
   - Contract owner deploys contract and adds administrators
   - Insurance carriers are onboarded with coverage configurations
   - Patients register with policy information
   - Healthcare providers register and await verification

2. **Provider Verification**
   - Administrators verify provider credentials
   - Only verified providers can submit claims

3. **Claim Submission**
   - Verified provider submits claim on behalf of patient
   - System validates patient coverage availability
   - Claim enters pending status with 24-hour expiration window

4. **Claim Processing**
   - Administrator reviews and processes claim
   - Claim is approved (with optional adjusted amount) or rejected
   - Approved claims generate payment records

5. **Payment Execution**
   - Insurance carrier executes payment to provider
   - Payment status updated to completed
   - Patient coverage usage is tracked

6. **Emergency Payments**
   - For critical scenarios, administrators can disburse from emergency fund
   - Emergency reserves must be adequately funded

## Security Considerations

- Contract owner has ultimate control over administrative functions
- Multi-administrator model allows distributed governance
- Provider verification required before claim submission
- Coverage limits enforced to prevent over-utilization
- Claims expire after 24 hours to ensure timely processing
- Emergency fund access restricted to administrators
- System can be paused for maintenance or emergencies

## Limitations

- Payment query functionality requires external indexing service
- Claims have fixed 24-hour processing window
- No automated adjudication logic (requires administrator approval)
- Coverage tracking is simple utilization counter (no complex policy rules)
- No dispute resolution mechanism built into contract