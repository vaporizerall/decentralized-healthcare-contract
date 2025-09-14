;; Medical Record Management Smart Contract
;; Secure patient-controlled medical record storage and access management
;; Implements HIPAA-compliant access control with audit logging

;; Constants
(define-constant CONTRACT_OWNER tx-sender)
(define-constant ERR_UNAUTHORIZED (err u100))
(define-constant ERR_NOT_FOUND (err u101))
(define-constant ERR_ALREADY_EXISTS (err u102))
(define-constant ERR_INVALID_PERMISSION (err u103))
(define-constant ERR_EMERGENCY_ONLY (err u104))
(define-constant ERR_INVALID_PATIENT (err u105))
(define-constant ERR_INVALID_PROVIDER (err u106))

;; Permission levels
(define-constant PERMISSION_READ u1)
(define-constant PERMISSION_WRITE u2)
(define-constant PERMISSION_EMERGENCY u4)
(define-constant PERMISSION_FULL u7) ;; Read + Write + Emergency

;; Data Variables
(define-data-var next-patient-id uint u1)
(define-data-var next-record-id uint u1)
(define-data-var next-audit-id uint u1)
(define-data-var emergency-mode bool false)
(define-data-var contract-active bool true)

;; Patient Registration Data
(define-map patients
  { patient-id: uint }
  {
    patient-address: principal,
    name: (string-ascii 100),
    contact-info: (string-ascii 200),
    registration-date: uint,
    is-active: bool,
    emergency-contacts: (list 5 principal)
  }
)

;; Patient Address to ID mapping
(define-map patient-address-to-id
  { patient-address: principal }
  { patient-id: uint }
)

;; Medical Records Storage
(define-map medical-records
  { record-id: uint }
  {
    patient-id: uint,
    record-hash: (string-ascii 64), ;; IPFS hash
    record-type: (string-ascii 50),
    created-at: uint,
    created-by: principal,
    metadata: (string-ascii 500),
    is-active: bool,
    encryption-key-hash: (string-ascii 64)
  }
)

;; Patient Records Index
(define-map patient-records
  { patient-id: uint }
  { record-ids: (list 100 uint) }
)

;; Access Permissions
(define-map access-permissions
  { patient-id: uint, provider-address: principal }
  {
    permissions: uint, ;; Bitfield: 1=read, 2=write, 4=emergency
    granted-at: uint,
    granted-by: principal,
    expires-at: (optional uint),
    is-active: bool,
    specific-records: (optional (list 20 uint))
  }
)

;; Healthcare Provider Registry
(define-map healthcare-providers
  { provider-address: principal }
  {
    name: (string-ascii 100),
    license-number: (string-ascii 50),
    specialties: (list 10 (string-ascii 50)),
    verified: bool,
    registered-at: uint
  }
)

;; Audit Trail
(define-map audit-trail
  { audit-id: uint }
  {
    record-id: uint,
    action: (string-ascii 20), ;; "read", "write", "grant", "revoke"
    actor: principal,
    timestamp: uint,
    ip-hash: (optional (string-ascii 64)),
    metadata: (string-ascii 200)
  }
)

;; Record Audit Index
(define-map record-audit-index
  { record-id: uint }
  { audit-ids: (list 500 uint) }
)

;; Emergency Access Log
(define-map emergency-access
  { access-id: uint }
  {
    patient-id: uint,
    provider-address: principal,
    accessed-at: uint,
    emergency-type: (string-ascii 50),
    justification: (string-ascii 200)
  }
)

;; Public Functions

;; Register new patient
(define-public (register-patient (name (string-ascii 100)) (contact-info (string-ascii 200)))
  (let
    (
      (patient-id (var-get next-patient-id))
      (current-time (unwrap! (get-block-info? time (- block-height u1)) ERR_NOT_FOUND))
    )
    (asserts! (var-get contract-active) ERR_UNAUTHORIZED)
    (asserts! (is-none (map-get? patient-address-to-id { patient-address: tx-sender })) ERR_ALREADY_EXISTS)
    
    ;; Create patient record
    (map-set patients
      { patient-id: patient-id }
      {
        patient-address: tx-sender,
        name: name,
        contact-info: contact-info,
        registration-date: current-time,
        is-active: true,
        emergency-contacts: (list)
      }
    )
    
    ;; Create address mapping
    (map-set patient-address-to-id
      { patient-address: tx-sender }
      { patient-id: patient-id }
    )
    
    ;; Initialize empty records list
    (map-set patient-records
      { patient-id: patient-id }
      { record-ids: (list) }
    )
    
    ;; Increment patient ID
    (var-set next-patient-id (+ patient-id u1))
    
    (ok patient-id)
  )
)

;; Add medical record
(define-public (add-medical-record 
  (record-hash (string-ascii 64))
  (record-type (string-ascii 50))
  (metadata (string-ascii 500))
  (encryption-key-hash (string-ascii 64))
)
  (let
    (
      (patient-data (unwrap! (map-get? patient-address-to-id { patient-address: tx-sender }) ERR_INVALID_PATIENT))
      (patient-id (get patient-id patient-data))
      (record-id (var-get next-record-id))
      (current-time (unwrap! (get-block-info? time (- block-height u1)) ERR_NOT_FOUND))
      (existing-records (default-to (list) (get record-ids (map-get? patient-records { patient-id: patient-id }))))
    )
    (asserts! (var-get contract-active) ERR_UNAUTHORIZED)
    
    ;; Create medical record
    (map-set medical-records
      { record-id: record-id }
      {
        patient-id: patient-id,
        record-hash: record-hash,
        record-type: record-type,
        created-at: current-time,
        created-by: tx-sender,
        metadata: metadata,
        is-active: true,
        encryption-key-hash: encryption-key-hash
      }
    )
    
    ;; Update patient records index
    (map-set patient-records
      { patient-id: patient-id }
      { record-ids: (unwrap! (as-max-len? (append existing-records record-id) u100) ERR_NOT_FOUND) }
    )
    
    ;; Log audit trail
    (try! (log-audit-event record-id "write" tx-sender "New medical record added"))
    
    ;; Increment record ID
    (var-set next-record-id (+ record-id u1))
    
    (ok record-id)
  )
)

;; Grant access to healthcare provider
(define-public (grant-access 
  (provider-address principal)
  (permissions uint)
  (expires-at (optional uint))
  (specific-records (optional (list 20 uint)))
)
  (let
    (
      (patient-data (unwrap! (map-get? patient-address-to-id { patient-address: tx-sender }) ERR_INVALID_PATIENT))
      (patient-id (get patient-id patient-data))
      (current-time (unwrap! (get-block-info? time (- block-height u1)) ERR_NOT_FOUND))
    )
    (asserts! (var-get contract-active) ERR_UNAUTHORIZED)
    (asserts! (is-some (map-get? healthcare-providers { provider-address: provider-address })) ERR_INVALID_PROVIDER)
    (asserts! (<= permissions PERMISSION_FULL) ERR_INVALID_PERMISSION)
    
    ;; Grant permissions
    (map-set access-permissions
      { patient-id: patient-id, provider-address: provider-address }
      {
        permissions: permissions,
        granted-at: current-time,
        granted-by: tx-sender,
        expires-at: expires-at,
        is-active: true,
        specific-records: specific-records
      }
    )
    
    (ok true)
  )
)

;; Revoke provider access
(define-public (revoke-access (provider-address principal))
  (let
    (
      (patient-data (unwrap! (map-get? patient-address-to-id { patient-address: tx-sender }) ERR_INVALID_PATIENT))
      (patient-id (get patient-id patient-data))
    )
    (asserts! (var-get contract-active) ERR_UNAUTHORIZED)
    
    (map-delete access-permissions { patient-id: patient-id, provider-address: provider-address })
    (ok true)
  )
)

;; Register healthcare provider
(define-public (register-provider 
  (name (string-ascii 100))
  (license-number (string-ascii 50))
  (specialties (list 10 (string-ascii 50)))
)
  (let
    ((current-time (unwrap! (get-block-info? time (- block-height u1)) ERR_NOT_FOUND)))
    (asserts! (var-get contract-active) ERR_UNAUTHORIZED)
    (asserts! (is-none (map-get? healthcare-providers { provider-address: tx-sender })) ERR_ALREADY_EXISTS)
    
    (map-set healthcare-providers
      { provider-address: tx-sender }
      {
        name: name,
        license-number: license-number,
        specialties: specialties,
        verified: false, ;; Requires admin verification
        registered-at: current-time
      }
    )
    
    (ok true)
  )
)

;; Emergency access (requires emergency permissions)
(define-public (emergency-access (patient-id uint) (emergency-type (string-ascii 50)) (justification (string-ascii 200)))
  (let
    (
      (access-perms (map-get? access-permissions { patient-id: patient-id, provider-address: tx-sender }))
      (current-time (unwrap! (get-block-info? time (- block-height u1)) ERR_NOT_FOUND))
    )
    (asserts! (var-get contract-active) ERR_UNAUTHORIZED)
    (asserts! (is-some (map-get? healthcare-providers { provider-address: tx-sender })) ERR_INVALID_PROVIDER)
    
    ;; Check if provider has emergency permissions or if emergency mode is active
    (asserts! 
      (or 
        (var-get emergency-mode)
        (and 
          (is-some access-perms)
          (>= (get permissions (unwrap-panic access-perms)) PERMISSION_EMERGENCY)
        )
      )
      ERR_EMERGENCY_ONLY
    )
    
    ;; Log emergency access
    (map-set emergency-access
      { access-id: (var-get next-audit-id) }
      {
        patient-id: patient-id,
        provider-address: tx-sender,
        accessed-at: current-time,
        emergency-type: emergency-type,
        justification: justification
      }
    )
    
    (var-set next-audit-id (+ (var-get next-audit-id) u1))
    (ok true)
  )
)

;; Read-Only Functions

;; Get patient information
(define-read-only (get-patient-info (patient-id uint))
  (map-get? patients { patient-id: patient-id })
)

;; Get medical record metadata
(define-read-only (get-record-metadata (record-id uint))
  (map-get? medical-records { record-id: record-id })
)

;; Check access permissions
(define-read-only (check-access-permission (patient-id uint) (provider-address principal))
  (map-get? access-permissions { patient-id: patient-id, provider-address: provider-address })
)

;; Get patient records
(define-read-only (get-patient-records (patient-id uint))
  (map-get? patient-records { patient-id: patient-id })
)

;; Get audit trail for record
(define-read-only (get-record-audit-trail (record-id uint))
  (map-get? record-audit-index { record-id: record-id })
)

;; Get provider information
(define-read-only (get-provider-info (provider-address principal))
  (map-get? healthcare-providers { provider-address: provider-address })
)

;; Get patient ID by address
(define-read-only (get-patient-id (patient-address principal))
  (map-get? patient-address-to-id { patient-address: patient-address })
)

;; Private Functions

;; Log audit event
(define-private (log-audit-event (record-id uint) (action (string-ascii 20)) (actor principal) (metadata (string-ascii 200)))
  (let
    (
      (audit-id (var-get next-audit-id))
      (current-time (unwrap! (get-block-info? time (- block-height u1)) ERR_NOT_FOUND))
      (existing-audits (default-to (list) (get audit-ids (map-get? record-audit-index { record-id: record-id }))))
    )
    
    ;; Create audit entry
    (map-set audit-trail
      { audit-id: audit-id }
      {
        record-id: record-id,
        action: action,
        actor: actor,
        timestamp: current-time,
        ip-hash: none,
        metadata: metadata
      }
    )
    
    ;; Update audit index
    (map-set record-audit-index
      { record-id: record-id }
      { audit-ids: (unwrap! (as-max-len? (append existing-audits audit-id) u500) ERR_NOT_FOUND) }
    )
    
    ;; Increment audit ID
    (var-set next-audit-id (+ audit-id u1))
    
    (ok audit-id)
  )
)

;; Admin Functions (restricted to contract owner)

;; Verify healthcare provider
(define-public (verify-provider (provider-address principal))
  (let
    ((provider-info (unwrap! (map-get? healthcare-providers { provider-address: provider-address }) ERR_NOT_FOUND)))
    (asserts! (is-eq tx-sender CONTRACT_OWNER) ERR_UNAUTHORIZED)
    
    (map-set healthcare-providers
      { provider-address: provider-address }
      (merge provider-info { verified: true })
    )
    
    (ok true)
  )
)

;; Toggle emergency mode
(define-public (toggle-emergency-mode)
  (begin
    (asserts! (is-eq tx-sender CONTRACT_OWNER) ERR_UNAUTHORIZED)
    (var-set emergency-mode (not (var-get emergency-mode)))
    (ok (var-get emergency-mode))
  )
)

;; Deactivate contract (emergency stop)
(define-public (deactivate-contract)
  (begin
    (asserts! (is-eq tx-sender CONTRACT_OWNER) ERR_UNAUTHORIZED)
    (var-set contract-active false)
    (ok true)
  )
)

