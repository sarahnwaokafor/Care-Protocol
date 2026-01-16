;; HealthChain: Blockchain-Based Medical Insurance Claims Platform Contract
;; This smart contract enables transparent, automated processing of healthcare insurance claims
;; by connecting patients, medical providers, and insurance carriers in a decentralized,
;; trustless environment. Features include claim submission, automated adjudication,
;; payment processing, and an emergency fund for critical medical payment scenarios.

;; Contract deployer receives administrative privileges
(define-constant contract-owner tx-sender)

;; Blockchain timing parameters and data size limits
(define-constant stacks-blocks-daily u144)
(define-constant max-text-description u100)
(define-constant max-identifier-chars u50)
(define-constant max-coverage-options u10)
(define-constant max-rejection-reason u200)

;; Operation error codes
(define-constant ERR-OWNER-ONLY (err u100))
(define-constant ERR-NOT-FOUND (err u101))
(define-constant ERR-ALREADY-EXISTS (err u102))
(define-constant ERR-INSUFFICIENT-FUNDS (err u103))
(define-constant ERR-INVALID-AMOUNT (err u104))
(define-constant ERR-UNAUTHORIZED-ACCESS (err u105))
(define-constant ERR-SYSTEM-PAUSED (err u106))
(define-constant ERR-CLAIM-EXPIRED (err u107))
(define-constant ERR-ALREADY-PROCESSED (err u108))
(define-constant ERR-COVERAGE-LIMIT-EXCEEDED (err u109))
(define-constant ERR-PROVIDER-NOT-VERIFIED (err u110))
(define-constant ERR-INVALID-INPUT (err u111))
(define-constant ERR-PAYMENT-FAILED (err u112))
(define-constant ERR-EMERGENCY-FUND-DEPLETED (err u113))

;; System-wide operational state
(define-data-var is-system-active bool true)
(define-data-var total-emergency-reserves uint u0)

;; Entity identifier counters
(define-data-var next-patient-id uint u1)
(define-data-var next-provider-id uint u1)
(define-data-var next-claim-id uint u1)
(define-data-var next-payment-id uint u1)

;; Patient insurance policy information
(define-map patients
    { patient-id: uint }
    {
        owner-wallet: principal,
        patient-name: (string-ascii 100),
        insurance-policy-number: (string-ascii 50),
        max-coverage-amount: uint,
        used-coverage-amount: uint,
        is-active: bool,
        enrolled-at-block: uint
    }
)

;; Medical provider verification and credentials
(define-map healthcare-providers
    { provider-id: uint }
    {
        provider-wallet: principal,
        provider-name: (string-ascii 100),
        license-number: (string-ascii 50),
        specialty: (string-ascii 50),
        is-verified: bool,
        is-active: bool,
        registered-at-block: uint
    }
)

;; Insurance carrier configurations
(define-map insurance-carriers
    { carrier-id: (string-ascii 50) }
    {
        carrier-name: (string-ascii 100),
        carrier-wallet: principal,
        coverage-types: (list 10 (string-ascii 50)),
        is-active: bool
    }
)

;; Medical claim submission and processing records
(define-map medical-claims
    { claim-id: uint }
    {
        patient-id: uint,
        provider-id: uint,
        carrier-id: (string-ascii 50),
        service-description: (string-ascii 100),
        claim-amount: uint,
        claim-status: (string-ascii 20),
        submitted-at-block: uint,
        processed-at-block: (optional uint),
        expires-at-block: uint,
        approved-amount: (optional uint),
        rejection-reason: (optional (string-ascii 200))
    }
)

;; Payment disbursement tracking
(define-map claim-payments
    { payment-id: uint }
    {
        claim-id: uint,
        from-wallet: principal,
        to-wallet: principal,
        payment-amount: uint,
        payment-type: (string-ascii 20),
        payment-status: (string-ascii 20),
        created-at-block: uint,
        settled-at-block: (optional uint)
    }
)

;; Reverse lookup: wallet address to patient identifier
(define-map wallet-to-patient principal uint)

;; Reverse lookup: wallet address to provider identifier
(define-map wallet-to-provider principal uint)

;; Administrative access control registry
(define-map system-administrators principal bool)

;; Validates text content meets length requirements
(define-private (is-valid-text (text-value (string-ascii 100)))
    (and 
        (> (len text-value) u0) 
        (<= (len text-value) max-text-description)
    )
)

;; Validates identifier strings meet length constraints
(define-private (is-valid-identifier (id-value (string-ascii 50)))
    (and 
        (> (len id-value) u0) 
        (<= (len id-value) max-identifier-chars)
    )
)

;; Ensures principal address is not the contract itself
(define-private (is-valid-wallet (wallet-address principal))
    (not (is-eq wallet-address (as-contract tx-sender)))
)

;; Checks numeric value is positive
(define-private (is-positive-amount (amount-value uint))
    (> amount-value u0)
)

;; Validates coverage list has minimum entries
(define-private (is-valid-coverage-list (coverage-list (list 10 (string-ascii 50))))
    (> (len coverage-list) u0)
)

;; Verifies caller is contract owner
(define-private (is-contract-owner)
    (is-eq tx-sender contract-owner)
)

;; Verifies caller has administrative privileges
(define-private (has-admin-access)
    (or 
        (is-contract-owner)
        (default-to false (map-get? system-administrators tx-sender))
    )
)

;; Checks if system is currently operational
(define-private (is-system-operational)
    (var-get is-system-active)
)

;; Grant administrative privileges to address
(define-public (add-administrator (new-admin principal))
    (begin
        (asserts! (is-contract-owner) ERR-OWNER-ONLY)
        (asserts! (is-valid-wallet new-admin) ERR-INVALID-INPUT)
        (ok (map-set system-administrators new-admin true))
    )
)

;; Revoke administrative privileges from address
(define-public (remove-administrator (admin-wallet principal))
    (begin
        (asserts! (is-contract-owner) ERR-OWNER-ONLY)
        (asserts! (is-valid-wallet admin-wallet) ERR-INVALID-INPUT)
        (ok (map-delete system-administrators admin-wallet))
    )
)

;; Toggle system operational status
(define-public (toggle-system-status)
    (begin
        (asserts! (is-contract-owner) ERR-OWNER-ONLY)
        (ok (var-set is-system-active (not (var-get is-system-active))))
    )
)

;; Add funds to emergency payment reserve
(define-public (fund-emergency-reserve)
    (begin
        (asserts! (has-admin-access) ERR-UNAUTHORIZED-ACCESS)
        (asserts! (is-system-operational) ERR-SYSTEM-PAUSED)
        (let ((deposit-amount (stx-get-balance tx-sender)))
            (asserts! (is-positive-amount deposit-amount) ERR-INVALID-AMOUNT)
            (try! (stx-transfer? deposit-amount tx-sender (as-contract tx-sender)))
            (ok (var-set total-emergency-reserves (+ (var-get total-emergency-reserves) deposit-amount)))
        )
    )
)

;; Register new patient with insurance coverage
(define-public (register-patient
    (name (string-ascii 100))
    (policy-id (string-ascii 50))
    (coverage-limit uint)
)
    (begin
        (asserts! (is-system-operational) ERR-SYSTEM-PAUSED)
        (asserts! (is-none (map-get? wallet-to-patient tx-sender)) ERR-ALREADY-EXISTS)
        (asserts! (is-valid-text name) ERR-INVALID-INPUT)
        (asserts! (is-valid-identifier policy-id) ERR-INVALID-INPUT)
        (asserts! (is-positive-amount coverage-limit) ERR-INVALID-AMOUNT)
        
        (let ((new-patient-id (var-get next-patient-id)))
            (map-set patients
                { patient-id: new-patient-id }
                {
                    owner-wallet: tx-sender,
                    patient-name: name,
                    insurance-policy-number: policy-id,
                    max-coverage-amount: coverage-limit,
                    used-coverage-amount: u0,
                    is-active: true,
                    enrolled-at-block: block-height
                }
            )
            (map-set wallet-to-patient tx-sender new-patient-id)
            (var-set next-patient-id (+ new-patient-id u1))
            (ok new-patient-id)
        )
    )
)

;; Update patient coverage limit
(define-public (update-coverage-limit
    (patient-id uint)
    (new-limit uint)
)
    (begin
        (asserts! (has-admin-access) ERR-UNAUTHORIZED-ACCESS)
        (asserts! (is-system-operational) ERR-SYSTEM-PAUSED)
        (asserts! (is-positive-amount patient-id) ERR-INVALID-INPUT)
        (asserts! (is-positive-amount new-limit) ERR-INVALID-AMOUNT)
        
        (match (map-get? patients { patient-id: patient-id })
            patient-data
            (begin
                (map-set patients
                    { patient-id: patient-id }
                    (merge patient-data { max-coverage-amount: new-limit })
                )
                (ok true)
            )
            ERR-NOT-FOUND
        )
    )
)

;; Register healthcare provider in network
(define-public (register-provider
    (name (string-ascii 100))
    (license (string-ascii 50))
    (medical-specialty (string-ascii 50))
)
    (begin
        (asserts! (is-system-operational) ERR-SYSTEM-PAUSED)
        (asserts! (is-none (map-get? wallet-to-provider tx-sender)) ERR-ALREADY-EXISTS)
        (asserts! (is-valid-text name) ERR-INVALID-INPUT)
        (asserts! (is-valid-identifier license) ERR-INVALID-INPUT)
        (asserts! (is-valid-identifier medical-specialty) ERR-INVALID-INPUT)
        
        (let ((new-provider-id (var-get next-provider-id)))
            (map-set healthcare-providers
                { provider-id: new-provider-id }
                {
                    provider-wallet: tx-sender,
                    provider-name: name,
                    license-number: license,
                    specialty: medical-specialty,
                    is-verified: false,
                    is-active: true,
                    registered-at-block: block-height
                }
            )
            (map-set wallet-to-provider tx-sender new-provider-id)
            (var-set next-provider-id (+ new-provider-id u1))
            (ok new-provider-id)
        )
    )
)

;; Verify provider credentials
(define-public (verify-provider (provider-id uint))
    (begin
        (asserts! (has-admin-access) ERR-UNAUTHORIZED-ACCESS)
        (asserts! (is-system-operational) ERR-SYSTEM-PAUSED)
        (asserts! (is-positive-amount provider-id) ERR-INVALID-INPUT)
        
        (match (map-get? healthcare-providers { provider-id: provider-id })
            provider-data
            (begin
                (map-set healthcare-providers
                    { provider-id: provider-id }
                    (merge provider-data { is-verified: true })
                )
                (ok true)
            )
            ERR-NOT-FOUND
        )
    )
)

;; Onboard insurance carrier to platform
(define-public (add-insurance-carrier
    (carrier-id (string-ascii 50))
    (name (string-ascii 100))
    (supported-coverage (list 10 (string-ascii 50)))
)
    (begin
        (asserts! (has-admin-access) ERR-UNAUTHORIZED-ACCESS)
        (asserts! (is-system-operational) ERR-SYSTEM-PAUSED)
        (asserts! (is-valid-identifier carrier-id) ERR-INVALID-INPUT)
        (asserts! (is-valid-text name) ERR-INVALID-INPUT)
        (asserts! (is-valid-coverage-list supported-coverage) ERR-INVALID-INPUT)
        (asserts! (is-none (map-get? insurance-carriers { carrier-id: carrier-id })) ERR-ALREADY-EXISTS)
        
        (map-set insurance-carriers
            { carrier-id: carrier-id }
            {
                carrier-name: name,
                carrier-wallet: tx-sender,
                coverage-types: supported-coverage,
                is-active: true
            }
        )
        (ok true)
    )
)

;; Submit medical claim for processing
(define-public (submit-claim
    (patient-id uint)
    (provider-id uint)
    (carrier-id (string-ascii 50))
    (service-details (string-ascii 100))
    (amount uint)
)
    (begin
        (asserts! (is-system-operational) ERR-SYSTEM-PAUSED)
        (asserts! (is-positive-amount patient-id) ERR-INVALID-INPUT)
        (asserts! (is-positive-amount provider-id) ERR-INVALID-INPUT)
        (asserts! (is-valid-identifier carrier-id) ERR-INVALID-INPUT)
        (asserts! (is-valid-text service-details) ERR-INVALID-INPUT)
        (asserts! (is-positive-amount amount) ERR-INVALID-AMOUNT)
        
        ;; Verify submitter is registered provider
        (let ((caller-provider-id (unwrap! (map-get? wallet-to-provider tx-sender) ERR-UNAUTHORIZED-ACCESS)))
            (asserts! (is-eq caller-provider-id provider-id) ERR-UNAUTHORIZED-ACCESS)
        )
        
        ;; Confirm provider is verified
        (let ((provider-info (unwrap! (map-get? healthcare-providers { provider-id: provider-id }) ERR-NOT-FOUND)))
            (asserts! (get is-verified provider-info) ERR-PROVIDER-NOT-VERIFIED)
        )
        
        ;; Validate patient coverage availability
        (match (map-get? patients { patient-id: patient-id })
            patient-data
            (begin
                (asserts! (>= (- (get max-coverage-amount patient-data) (get used-coverage-amount patient-data)) amount) ERR-COVERAGE-LIMIT-EXCEEDED)
                
                ;; Create claim record
                (let ((new-claim-id (var-get next-claim-id)))
                    (map-set medical-claims
                        { claim-id: new-claim-id }
                        {
                            patient-id: patient-id,
                            provider-id: provider-id,
                            carrier-id: carrier-id,
                            service-description: service-details,
                            claim-amount: amount,
                            claim-status: "pending",
                            submitted-at-block: block-height,
                            processed-at-block: none,
                            expires-at-block: (+ block-height stacks-blocks-daily),
                            approved-amount: none,
                            rejection-reason: none
                        }
                    )
                    (var-set next-claim-id (+ new-claim-id u1))
                    (ok new-claim-id)
                )
            )
            ERR-NOT-FOUND
        )
    )
)

;; Process claim approval or rejection
(define-public (process-claim
    (claim-id uint)
    (is-approved bool)
    (approved-payment (optional uint))
    (rejection-notes (optional (string-ascii 200)))
)
    (begin
        (asserts! (has-admin-access) ERR-UNAUTHORIZED-ACCESS)
        (asserts! (is-system-operational) ERR-SYSTEM-PAUSED)
        (asserts! (is-positive-amount claim-id) ERR-INVALID-INPUT)
        
        (match (map-get? medical-claims { claim-id: claim-id })
            claim-data
            (begin
                (asserts! (is-eq (get claim-status claim-data) "pending") ERR-ALREADY-PROCESSED)
                (asserts! (<= block-height (get expires-at-block claim-data)) ERR-CLAIM-EXPIRED)
                
                (let ((new-status (if is-approved "approved" "rejected")))
                    (map-set medical-claims
                        { claim-id: claim-id }
                        (merge claim-data {
                            claim-status: new-status,
                            processed-at-block: (some block-height),
                            approved-amount: approved-payment,
                            rejection-reason: rejection-notes
                        })
                    )
                    
                    ;; Create payment record if approved
                    (if is-approved
                        (match approved-payment
                            payment-amount
                            (begin
                                (try! (create-payment-record claim-id payment-amount))
                                true
                            )
                            (begin
                                (try! (create-payment-record claim-id (get claim-amount claim-data)))
                                true
                            )
                        )
                        true
                    )
                    (ok true)
                )
            )
            ERR-NOT-FOUND
        )
    )
)

;; Create payment transaction for approved claim
(define-private (create-payment-record (claim-id uint) (amount uint))
    (begin
        (match (map-get? medical-claims { claim-id: claim-id })
            claim-info
            (begin
                (let ((new-payment-id (var-get next-payment-id))
                      (patient-info (unwrap! (map-get? patients { patient-id: (get patient-id claim-info) }) ERR-NOT-FOUND))
                      (provider-info (unwrap! (map-get? healthcare-providers { provider-id: (get provider-id claim-info) }) ERR-NOT-FOUND))
                      (carrier-info (unwrap! (map-get? insurance-carriers { carrier-id: (get carrier-id claim-info) }) ERR-NOT-FOUND)))
                    
                    ;; Record payment transaction
                    (map-set claim-payments
                        { payment-id: new-payment-id }
                        {
                            claim-id: claim-id,
                            from-wallet: (get carrier-wallet carrier-info),
                            to-wallet: (get provider-wallet provider-info),
                            payment-amount: amount,
                            payment-type: "claim-reimbursement",
                            payment-status: "pending",
                            created-at-block: block-height,
                            settled-at-block: none
                        }
                    )
                    
                    ;; Update patient coverage usage
                    (map-set patients
                        { patient-id: (get patient-id claim-info) }
                        (merge patient-info { used-coverage-amount: (+ (get used-coverage-amount patient-info) amount) })
                    )
                    
                    (var-set next-payment-id (+ new-payment-id u1))
                    (ok new-payment-id)
                )
            )
            ERR-NOT-FOUND
        )
    )
)

;; Execute payment from carrier to provider
(define-public (complete-payment (payment-id uint))
    (begin
        (asserts! (is-system-operational) ERR-SYSTEM-PAUSED)
        (asserts! (is-positive-amount payment-id) ERR-INVALID-INPUT)
        
        (match (map-get? claim-payments { payment-id: payment-id })
            payment-data
            (begin
                (asserts! (is-eq (get payment-status payment-data) "pending") ERR-ALREADY-PROCESSED)
                (asserts! (is-eq tx-sender (get from-wallet payment-data)) ERR-UNAUTHORIZED-ACCESS)
                
                ;; Transfer funds
                (try! (stx-transfer? (get payment-amount payment-data) tx-sender (get to-wallet payment-data)))
                
                ;; Update payment status
                (map-set claim-payments
                    { payment-id: payment-id }
                    (merge payment-data {
                        payment-status: "completed",
                        settled-at-block: (some block-height)
                    })
                )
                
                (ok true)
            )
            ERR-NOT-FOUND
        )
    )
)

;; Disburse payment from emergency reserves
(define-public (emergency-payment (payment-id uint))
    (begin
        (asserts! (has-admin-access) ERR-UNAUTHORIZED-ACCESS)
        (asserts! (is-system-operational) ERR-SYSTEM-PAUSED)
        (asserts! (is-positive-amount payment-id) ERR-INVALID-INPUT)
        
        (match (map-get? claim-payments { payment-id: payment-id })
            payment-data
            (begin
                (asserts! (is-eq (get payment-status payment-data) "pending") ERR-ALREADY-PROCESSED)
                (asserts! (>= (var-get total-emergency-reserves) (get payment-amount payment-data)) ERR-EMERGENCY-FUND-DEPLETED)
                
                ;; Transfer from emergency fund
                (try! (as-contract (stx-transfer? (get payment-amount payment-data) tx-sender (get to-wallet payment-data))))
                
                ;; Deduct from reserves
                (var-set total-emergency-reserves (- (var-get total-emergency-reserves) (get payment-amount payment-data)))
                
                ;; Mark payment complete
                (map-set claim-payments
                    { payment-id: payment-id }
                    (merge payment-data {
                        payment-status: "emergency-completed",
                        settled-at-block: (some block-height)
                    })
                )
                
                (ok true)
            )
            ERR-NOT-FOUND
        )
    )
)

;; Get patient information by ID
(define-read-only (get-patient (patient-id uint))
    (map-get? patients { patient-id: patient-id })
)

;; Get provider information by ID
(define-read-only (get-provider (provider-id uint))
    (map-get? healthcare-providers { provider-id: provider-id })
)

;; Get claim information by ID
(define-read-only (get-claim (claim-id uint))
    (map-get? medical-claims { claim-id: claim-id })
)

;; Get payment information by ID
(define-read-only (get-payment (payment-id uint))
    (map-get? claim-payments { payment-id: payment-id })
)

;; Get patient ID from wallet address
(define-read-only (get-patient-id (wallet principal))
    (map-get? wallet-to-patient wallet)
)

;; Get provider ID from wallet address
(define-read-only (get-provider-id (wallet principal))
    (map-get? wallet-to-provider wallet)
)

;; Get insurance carrier information
(define-read-only (get-carrier (carrier-id (string-ascii 50)))
    (map-get? insurance-carriers { carrier-id: carrier-id })
)

;; Get platform statistics
(define-read-only (get-platform-stats)
    {
        is-active: (var-get is-system-active),
        total-patients: (- (var-get next-patient-id) u1),
        total-providers: (- (var-get next-provider-id) u1),
        total-claims: (- (var-get next-claim-id) u1),
        total-payments: (- (var-get next-payment-id) u1),
        emergency-reserves: (var-get total-emergency-reserves)
    }
)

;; Calculate remaining coverage for patient
(define-read-only (get-remaining-coverage (patient-id uint))
    (match (map-get? patients { patient-id: patient-id })
        patient-data
        (some (- (get max-coverage-amount patient-data) (get used-coverage-amount patient-data)))
        none
    )
)

;; Check if claim has expired
(define-read-only (is-claim-expired (claim-id uint))
    (match (map-get? medical-claims { claim-id: claim-id })
        claim-data
        (some (> block-height (get expires-at-block claim-data)))
        none
    )
)

;; Query pending payments for wallet
(define-read-only (get-pending-payments (wallet principal))
    (let ((result (list)))
        (ok "Payment queries require external indexing service")
    )
)