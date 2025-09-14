;; Healthcare Service Marketplace Smart Contract
;; Decentralized healthcare service booking and provider reputation system
;; Enables direct patient-provider interactions with automated payments

;; Constants
(define-constant CONTRACT_OWNER tx-sender)
(define-constant ERR_UNAUTHORIZED (err u200))
(define-constant ERR_NOT_FOUND (err u201))
(define-constant ERR_ALREADY_EXISTS (err u202))
(define-constant ERR_INVALID_BOOKING (err u203))
(define-constant ERR_INSUFFICIENT_PAYMENT (err u204))
(define-constant ERR_BOOKING_CONFLICT (err u205))
(define-constant ERR_INVALID_RATING (err u206))
(define-constant ERR_NOT_VERIFIED (err u207))
(define-constant ERR_BOOKING_EXPIRED (err u208))
(define-constant ERR_INVALID_PROVIDER (err u209))

;; Service Categories
(define-constant CATEGORY_GENERAL u1)
(define-constant CATEGORY_CARDIOLOGY u2)
(define-constant CATEGORY_DERMATOLOGY u3)
(define-constant CATEGORY_NEUROLOGY u4)
(define-constant CATEGORY_ONCOLOGY u5)
(define-constant CATEGORY_PEDIATRICS u6)
(define-constant CATEGORY_PSYCHIATRY u7)
(define-constant CATEGORY_EMERGENCY u8)

;; Booking Status
(define-constant STATUS_PENDING u1)
(define-constant STATUS_CONFIRMED u2)
(define-constant STATUS_COMPLETED u3)
(define-constant STATUS_CANCELLED u4)
(define-constant STATUS_NO_SHOW u5)

;; Payment Status
(define-constant PAYMENT_PENDING u1)
(define-constant PAYMENT_ESCROWED u2)
(define-constant PAYMENT_RELEASED u3)
(define-constant PAYMENT_REFUNDED u4)

;; Data Variables
(define-data-var next-provider-id uint u1)
(define-data-var next-service-id uint u1)
(define-data-var next-booking-id uint u1)
(define-data-var next-rating-id uint u1)
(define-data-var platform-fee-percentage uint u250) ;; 2.5%
(define-data-var marketplace-active bool true)

;; Healthcare Provider Profiles
(define-map healthcare-providers
  { provider-id: uint }
  {
    provider-address: principal,
    name: (string-ascii 100),
    license-number: (string-ascii 50),
    specialties: (list 10 uint), ;; Category IDs
    location: (string-ascii 100),
    contact-info: (string-ascii 200),
    bio: (string-ascii 500),
    verified: bool,
    active: bool,
    joined-at: uint,
    total-bookings: uint,
    completed-appointments: uint
  }
)

;; Provider Address Mapping
(define-map provider-address-to-id
  { provider-address: principal }
  { provider-id: uint }
)

;; Healthcare Services
(define-map healthcare-services
  { service-id: uint }
  {
    provider-id: uint,
    service-name: (string-ascii 100),
    description: (string-ascii 500),
    category: uint,
    duration-minutes: uint,
    price-microSTX: uint,
    available: bool,
    created-at: uint,
    booking-count: uint
  }
)

;; Provider Services Index
(define-map provider-services
  { provider-id: uint }
  { service-ids: (list 50 uint) }
)

;; Category Services Index
(define-map category-services
  { category: uint }
  { service-ids: (list 1000 uint) }
)

;; Service Bookings
(define-map service-bookings
  { booking-id: uint }
  {
    service-id: uint,
    provider-id: uint,
    patient-address: principal,
    booking-datetime: uint,
    duration-minutes: uint,
    price-microSTX: uint,
    status: uint,
    payment-status: uint,
    created-at: uint,
    confirmed-at: (optional uint),
    completed-at: (optional uint),
    notes: (optional (string-ascii 500)),
    prescription-hash: (optional (string-ascii 64))
  }
)

;; Provider Bookings Index
(define-map provider-bookings
  { provider-id: uint }
  { booking-ids: (list 200 uint) }
)

;; Patient Bookings Index
(define-map patient-bookings
  { patient-address: principal }
  { booking-ids: (list 100 uint) }
)

;; Provider Availability Slots
(define-map provider-availability
  { provider-id: uint, date: uint }
  {
    available-slots: (list 24 uint), ;; Hours in day (0-23)
    booked-slots: (list 24 uint),
    blocked-slots: (list 24 uint)
  }
)

;; Provider Ratings and Reviews
(define-map provider-ratings
  { rating-id: uint }
  {
    provider-id: uint,
    patient-address: principal,
    booking-id: uint,
    rating: uint, ;; 1-5 stars
    review: (string-ascii 500),
    created-at: uint,
    verified-appointment: bool
  }
)

;; Provider Rating Summary
(define-map provider-rating-summary
  { provider-id: uint }
  {
    total-ratings: uint,
    average-rating: uint, ;; Scaled by 100 (e.g., 450 = 4.5 stars)
    five-star: uint,
    four-star: uint,
    three-star: uint,
    two-star: uint,
    one-star: uint
  }
)

;; Payment Escrow
(define-map payment-escrow
  { booking-id: uint }
  {
    amount: uint,
    deposited-at: uint,
    release-scheduled: (optional uint),
    dispute-raised: bool
  }
)

;; Public Functions

;; Register healthcare provider
(define-public (register-provider 
  (name (string-ascii 100))
  (license-number (string-ascii 50))
  (specialties (list 10 uint))
  (location (string-ascii 100))
  (contact-info (string-ascii 200))
  (bio (string-ascii 500))
)
  (let
    (
      (provider-id (var-get next-provider-id))
      (current-time (unwrap! (get-block-info? time (- block-height u1)) ERR_NOT_FOUND))
    )
    (asserts! (var-get marketplace-active) ERR_UNAUTHORIZED)
    (asserts! (is-none (map-get? provider-address-to-id { provider-address: tx-sender })) ERR_ALREADY_EXISTS)
    
    ;; Create provider profile
    (map-set healthcare-providers
      { provider-id: provider-id }
      {
        provider-address: tx-sender,
        name: name,
        license-number: license-number,
        specialties: specialties,
        location: location,
        contact-info: contact-info,
        bio: bio,
        verified: false,
        active: true,
        joined-at: current-time,
        total-bookings: u0,
        completed-appointments: u0
      }
    )
    
    ;; Create address mapping
    (map-set provider-address-to-id
      { provider-address: tx-sender }
      { provider-id: provider-id }
    )
    
    ;; Initialize empty services list
    (map-set provider-services
      { provider-id: provider-id }
      { service-ids: (list) }
    )
    
    ;; Initialize rating summary
    (map-set provider-rating-summary
      { provider-id: provider-id }
      {
        total-ratings: u0,
        average-rating: u0,
        five-star: u0,
        four-star: u0,
        three-star: u0,
        two-star: u0,
        one-star: u0
      }
    )
    
    ;; Increment provider ID
    (var-set next-provider-id (+ provider-id u1))
    
    (ok provider-id)
  )
)

;; Create healthcare service
(define-public (create-service
  (service-name (string-ascii 100))
  (description (string-ascii 500))
  (category uint)
  (duration-minutes uint)
  (price-microSTX uint)
)
  (let
    (
      (provider-data (unwrap! (map-get? provider-address-to-id { provider-address: tx-sender }) ERR_INVALID_PROVIDER))
      (provider-id (get provider-id provider-data))
      (service-id (var-get next-service-id))
      (current-time (unwrap! (get-block-info? time (- block-height u1)) ERR_NOT_FOUND))
      (existing-services (default-to (list) (get service-ids (map-get? provider-services { provider-id: provider-id }))))
      (category-services-list (default-to (list) (get service-ids (map-get? category-services { category: category }))))
    )
    (asserts! (var-get marketplace-active) ERR_UNAUTHORIZED)
    (asserts! (<= category CATEGORY_EMERGENCY) ERR_NOT_FOUND)
    
    ;; Create service
    (map-set healthcare-services
      { service-id: service-id }
      {
        provider-id: provider-id,
        service-name: service-name,
        description: description,
        category: category,
        duration-minutes: duration-minutes,
        price-microSTX: price-microSTX,
        available: true,
        created-at: current-time,
        booking-count: u0
      }
    )
    
    ;; Update provider services index
    (map-set provider-services
      { provider-id: provider-id }
      { service-ids: (unwrap! (as-max-len? (append existing-services service-id) u50) ERR_NOT_FOUND) }
    )
    
    ;; Update category services index
    (map-set category-services
      { category: category }
      { service-ids: (unwrap! (as-max-len? (append category-services-list service-id) u1000) ERR_NOT_FOUND) }
    )
    
    ;; Increment service ID
    (var-set next-service-id (+ service-id u1))
    
    (ok service-id)
  )
)

;; Book appointment
(define-public (book-appointment 
  (service-id uint)
  (booking-datetime uint)
  (notes (optional (string-ascii 500)))
)
  (let
    (
      (service-info (unwrap! (map-get? healthcare-services { service-id: service-id }) ERR_NOT_FOUND))
      (provider-id (get provider-id service-info))
      (booking-id (var-get next-booking-id))
      (current-time (unwrap! (get-block-info? time (- block-height u1)) ERR_NOT_FOUND))
      (price (get price-microSTX service-info))
      (duration (get duration-minutes service-info))
      (provider-bookings-list (default-to (list) (get booking-ids (map-get? provider-bookings { provider-id: provider-id }))))
      (patient-bookings-list (default-to (list) (get booking-ids (map-get? patient-bookings { patient-address: tx-sender }))))
    )
    (asserts! (var-get marketplace-active) ERR_UNAUTHORIZED)
    (asserts! (get available service-info) ERR_NOT_FOUND)
    (asserts! (> booking-datetime current-time) ERR_INVALID_BOOKING)
    
    ;; Check if slot is available
    (asserts! (try! (is-slot-available provider-id booking-datetime duration)) ERR_BOOKING_CONFLICT)
    
    ;; Create booking
    (map-set service-bookings
      { booking-id: booking-id }
      {
        service-id: service-id,
        provider-id: provider-id,
        patient-address: tx-sender,
        booking-datetime: booking-datetime,
        duration-minutes: duration,
        price-microSTX: price,
        status: STATUS_PENDING,
        payment-status: PAYMENT_PENDING,
        created-at: current-time,
        confirmed-at: none,
        completed-at: none,
        notes: notes,
        prescription-hash: none
      }
    )
    
    ;; Update provider bookings index
    (map-set provider-bookings
      { provider-id: provider-id }
      { booking-ids: (unwrap! (as-max-len? (append provider-bookings-list booking-id) u200) ERR_NOT_FOUND) }
    )
    
    ;; Update patient bookings index
    (map-set patient-bookings
      { patient-address: tx-sender }
      { booking-ids: (unwrap! (as-max-len? (append patient-bookings-list booking-id) u100) ERR_NOT_FOUND) }
    )
    
    ;; Increment booking ID
    (var-set next-booking-id (+ booking-id u1))
    
    (ok booking-id)
  )
)

;; Confirm appointment (provider only)
(define-public (confirm-appointment (booking-id uint))
  (let
    (
      (booking-info (unwrap! (map-get? service-bookings { booking-id: booking-id }) ERR_NOT_FOUND))
      (provider-data (unwrap! (map-get? provider-address-to-id { provider-address: tx-sender }) ERR_INVALID_PROVIDER))
      (provider-id (get provider-id provider-data))
      (current-time (unwrap! (get-block-info? time (- block-height u1)) ERR_NOT_FOUND))
    )
    (asserts! (var-get marketplace-active) ERR_UNAUTHORIZED)
    (asserts! (is-eq (get provider-id booking-info) provider-id) ERR_UNAUTHORIZED)
    (asserts! (is-eq (get status booking-info) STATUS_PENDING) ERR_INVALID_BOOKING)
    
    ;; Update booking status
    (map-set service-bookings
      { booking-id: booking-id }
      (merge booking-info {
        status: STATUS_CONFIRMED,
        confirmed-at: (some current-time)
      })
    )
    
    (ok true)
  )
)

;; Complete appointment (provider only)
(define-public (complete-appointment 
  (booking-id uint)
  (prescription-hash (optional (string-ascii 64)))
)
  (let
    (
      (booking-info (unwrap! (map-get? service-bookings { booking-id: booking-id }) ERR_NOT_FOUND))
      (provider-data (unwrap! (map-get? provider-address-to-id { provider-address: tx-sender }) ERR_INVALID_PROVIDER))
      (provider-id (get provider-id provider-data))
      (current-time (unwrap! (get-block-info? time (- block-height u1)) ERR_NOT_FOUND))
      (provider-profile (unwrap! (map-get? healthcare-providers { provider-id: provider-id }) ERR_NOT_FOUND))
    )
    (asserts! (var-get marketplace-active) ERR_UNAUTHORIZED)
    (asserts! (is-eq (get provider-id booking-info) provider-id) ERR_UNAUTHORIZED)
    (asserts! (is-eq (get status booking-info) STATUS_CONFIRMED) ERR_INVALID_BOOKING)
    
    ;; Update booking status
    (map-set service-bookings
      { booking-id: booking-id }
      (merge booking-info {
        status: STATUS_COMPLETED,
        completed-at: (some current-time),
        prescription-hash: prescription-hash
      })
    )
    
    ;; Update provider statistics
    (map-set healthcare-providers
      { provider-id: provider-id }
      (merge provider-profile {
        completed-appointments: (+ (get completed-appointments provider-profile) u1)
      })
    )
    
    ;; Release payment from escrow
    (try! (release-payment booking-id))
    
    (ok true)
  )
)

;; Submit rating and review
(define-public (submit-rating
  (booking-id uint)
  (rating uint)
  (review (string-ascii 500))
)
  (let
    (
      (booking-info (unwrap! (map-get? service-bookings { booking-id: booking-id }) ERR_NOT_FOUND))
      (rating-id (var-get next-rating-id))
      (current-time (unwrap! (get-block-info? time (- block-height u1)) ERR_NOT_FOUND))
      (provider-id (get provider-id booking-info))
    )
    (asserts! (var-get marketplace-active) ERR_UNAUTHORIZED)
    (asserts! (is-eq (get patient-address booking-info) tx-sender) ERR_UNAUTHORIZED)
    (asserts! (is-eq (get status booking-info) STATUS_COMPLETED) ERR_INVALID_BOOKING)
    (asserts! (and (>= rating u1) (<= rating u5)) ERR_INVALID_RATING)
    
    ;; Create rating record
    (map-set provider-ratings
      { rating-id: rating-id }
      {
        provider-id: provider-id,
        patient-address: tx-sender,
        booking-id: booking-id,
        rating: rating,
        review: review,
        created-at: current-time,
        verified-appointment: true
      }
    )
    
    ;; Update provider rating summary
    (try! (update-provider-rating-summary provider-id rating))
    
    ;; Increment rating ID
    (var-set next-rating-id (+ rating-id u1))
    
    (ok rating-id)
  )
)

;; Read-Only Functions

;; Get provider profile
(define-read-only (get-provider-profile (provider-id uint))
  (map-get? healthcare-providers { provider-id: provider-id })
)

;; Get service information
(define-read-only (get-service-info (service-id uint))
  (map-get? healthcare-services { service-id: service-id })
)

;; Get booking details
(define-read-only (get-booking-details (booking-id uint))
  (map-get? service-bookings { booking-id: booking-id })
)

;; Get provider services
(define-read-only (get-provider-services (provider-id uint))
  (map-get? provider-services { provider-id: provider-id })
)

;; Search services by category
(define-read-only (get-category-services (category uint))
  (map-get? category-services { category: category })
)

;; Get provider ratings summary
(define-read-only (get-provider-ratings (provider-id uint))
  (map-get? provider-rating-summary { provider-id: provider-id })
)

;; Get patient bookings
(define-read-only (get-patient-bookings (patient-address principal))
  (map-get? patient-bookings { patient-address: patient-address })
)

;; Get provider ID by address
(define-read-only (get-provider-id (provider-address principal))
  (map-get? provider-address-to-id { provider-address: provider-address })
)

;; Private Functions

;; Check slot availability
(define-private (is-slot-available (provider-id uint) (datetime uint) (duration uint))
  (let
    (
      (date (/ datetime u86400)) ;; Extract date
      (hour (/ (mod datetime u86400) u3600)) ;; Extract hour
    )
    ;; Simplified availability check - in production, this would be more complex
    (ok true)
  )
)

;; Update provider rating summary
(define-private (update-provider-rating-summary (provider-id uint) (new-rating uint))
  (let
    (
      (current-summary (unwrap! (map-get? provider-rating-summary { provider-id: provider-id }) ERR_NOT_FOUND))
      (total-ratings (+ (get total-ratings current-summary) u1))
      (new-five-star (if (is-eq new-rating u5) (+ (get five-star current-summary) u1) (get five-star current-summary)))
      (new-four-star (if (is-eq new-rating u4) (+ (get four-star current-summary) u1) (get four-star current-summary)))
      (new-three-star (if (is-eq new-rating u3) (+ (get three-star current-summary) u1) (get three-star current-summary)))
      (new-two-star (if (is-eq new-rating u2) (+ (get two-star current-summary) u1) (get two-star current-summary)))
      (new-one-star (if (is-eq new-rating u1) (+ (get one-star current-summary) u1) (get one-star current-summary)))
      (total-points (+ (* new-five-star u5) (+ (* new-four-star u4) (+ (* new-three-star u3) (+ (* new-two-star u2) new-one-star)))))
      (new-average (/ (* total-points u100) total-ratings))
    )
    
    (map-set provider-rating-summary
      { provider-id: provider-id }
      {
        total-ratings: total-ratings,
        average-rating: new-average,
        five-star: new-five-star,
        four-star: new-four-star,
        three-star: new-three-star,
        two-star: new-two-star,
        one-star: new-one-star
      }
    )
    
    (ok true)
  )
)

;; Release payment from escrow
(define-private (release-payment (booking-id uint))
  (let
    (
      (booking-info (unwrap! (map-get? service-bookings { booking-id: booking-id }) ERR_NOT_FOUND))
      (escrow-info (map-get? payment-escrow { booking-id: booking-id }))
    )
    ;; In a real implementation, this would handle STX transfers
    ;; For now, we just update the payment status
    (map-set service-bookings
      { booking-id: booking-id }
      (merge booking-info { payment-status: PAYMENT_RELEASED })
    )
    
    (ok true)
  )
)

;; Admin Functions

;; Verify provider
(define-public (verify-provider (provider-id uint))
  (let
    ((provider-info (unwrap! (map-get? healthcare-providers { provider-id: provider-id }) ERR_NOT_FOUND)))
    (asserts! (is-eq tx-sender CONTRACT_OWNER) ERR_UNAUTHORIZED)
    
    (map-set healthcare-providers
      { provider-id: provider-id }
      (merge provider-info { verified: true })
    )
    
    (ok true)
  )
)

;; Set platform fee
(define-public (set-platform-fee (fee-percentage uint))
  (begin
    (asserts! (is-eq tx-sender CONTRACT_OWNER) ERR_UNAUTHORIZED)
    (asserts! (<= fee-percentage u1000) ERR_INVALID_BOOKING) ;; Max 10%
    (var-set platform-fee-percentage fee-percentage)
    (ok true)
  )
)

;; Toggle marketplace
(define-public (toggle-marketplace)
  (begin
    (asserts! (is-eq tx-sender CONTRACT_OWNER) ERR_UNAUTHORIZED)
    (var-set marketplace-active (not (var-get marketplace-active)))
    (ok (var-get marketplace-active))
  )
)

