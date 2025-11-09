;; LocalExperiences: Decentralized Travel Experience Marketplace Contract
;; A peer-to-peer platform connecting travelers with local hosts offering authentic experiences.
;; Features include escrow-based payments, reputation management, availability scheduling,
;; and decentralized governance through blockchain-verified transactions.

;; Platform administrator set during contract deployment
(define-constant contract-owner tx-sender)

;; Error codes for failed operations
(define-constant ERR-UNAUTHORIZED-ACCESS (err u100))
(define-constant ERR-RESOURCE-NOT-FOUND (err u101))
(define-constant ERR-PERMISSION-DENIED (err u102))
(define-constant ERR-INVALID-AMOUNT (err u103))
(define-constant ERR-ALREADY-EXISTS (err u104))
(define-constant ERR-INVALID-STATUS-TRANSITION (err u105))
(define-constant ERR-CAPACITY-EXCEEDED (err u106))
(define-constant ERR-DATE-PASSED (err u107))
(define-constant ERR-RATING-OUT-OF-RANGE (err u108))
(define-constant ERR-DUPLICATE-REVIEW (err u109))
(define-constant ERR-BOOKING-INCOMPLETE (err u110))
(define-constant ERR-INVALID-PARAMETER (err u111))

;; Experience listing status codes
(define-constant experience-status-active u1)
(define-constant experience-status-inactive u2)
(define-constant experience-status-suspended u3)

;; Booking lifecycle status codes
(define-constant reservation-status-pending u1)
(define-constant reservation-status-confirmed u2)
(define-constant reservation-status-completed u3)
(define-constant reservation-status-cancelled u4)
(define-constant reservation-status-refunded u5)

;; Platform-wide metrics and configuration
(define-data-var total-experiences-created uint u0)
(define-data-var total-reservations-made uint u0)
(define-data-var commission-rate-basis-points uint u250)

;; Experience listings created by hosts
(define-map experience-listings
  { listing-id: uint }
  {
    owner-address: principal,
    experience-title: (string-ascii 100),
    experience-description: (string-ascii 500),
    experience-location: (string-ascii 100),
    cost-per-person: uint,
    max-participants: uint,
    activity-duration-hours: uint,
    experience-category: (string-ascii 50),
    listing-status: uint,
    completed-bookings: uint,
    aggregate-rating: uint,
    total-reviews: uint,
    listing-created-block: uint
  }
)

;; Customer reservation records
(define-map customer-reservations
  { reservation-id: uint }
  {
    listing-id: uint,
    customer-address: principal,
    number-of-guests: uint,
    final-payment-amount: uint,
    reservation-created-block: uint,
    experience-scheduled-block: uint,
    reservation-status: uint,
    reservation-confirmed-block: uint
  }
)

;; Customer reviews for completed experiences
(define-map customer-reviews
  { listing-id: uint, customer-address: principal }
  {
    reservation-id: uint,
    star-rating: uint,
    written-feedback: (string-ascii 500),
    review-submitted-block: uint
  }
)

;; Host account profiles and statistics
(define-map host-accounts
  { host-address: principal }
  {
    public-display-name: (string-ascii 100),
    profile-biography: (string-ascii 300),
    total-listings-created: uint,
    total-experiences-completed: uint,
    cumulative-rating: uint,
    account-verified: bool,
    account-created-block: uint
  }
)

;; Guest reservation lookup index
(define-map guest-reservation-index
  { customer-address: principal, reservation-id: uint }
  { listing-id: uint }
)

;; Date-specific availability tracking
(define-map experience-date-capacity
  { listing-id: uint, target-date-block: uint }
  { remaining-spots: uint }
)

;; Retrieve complete details of an experience listing
(define-read-only (fetch-experience-info (listing-id uint))
  (map-get? experience-listings { listing-id: listing-id })
)

;; Retrieve reservation details by identifier
(define-read-only (fetch-reservation-info (reservation-id uint))
  (map-get? customer-reservations { reservation-id: reservation-id })
)

;; Retrieve customer review for a specific experience
(define-read-only (fetch-customer-review (listing-id uint) (customer-address principal))
  (map-get? customer-reviews { listing-id: listing-id, customer-address: customer-address })
)

;; Retrieve host account profile
(define-read-only (fetch-host-account (host-address principal))
  (map-get? host-accounts { host-address: host-address })
)

;; Check remaining capacity for an experience on a specific date
(define-read-only (fetch-date-availability (listing-id uint) (target-date-block uint))
  (map-get? experience-date-capacity { listing-id: listing-id, target-date-block: target-date-block })
)

;; Retrieve current platform commission rate
(define-read-only (fetch-commission-rate)
  (var-get commission-rate-basis-points)
)

;; Retrieve marketplace statistics
(define-read-only (fetch-platform-metrics)
  {
    total-experiences: (var-get total-experiences-created),
    total-bookings: (var-get total-reservations-made)
  }
)

;; Calculate final price including platform commission
(define-read-only (compute-final-price (base-amount uint))
  (let ((commission-amount (/ (* base-amount (var-get commission-rate-basis-points)) u10000)))
    (+ base-amount commission-amount)
  )
)

;; Verify if customer has submitted a review for an experience
(define-read-only (check-review-exists (listing-id uint) (customer-address principal))
  (is-some (map-get? customer-reviews { listing-id: listing-id, customer-address: customer-address }))
)

;; Create a new host account profile
(define-public (create-host-account (display-name (string-ascii 100)) (biography (string-ascii 300)))
  (let ((existing-account (map-get? host-accounts { host-address: tx-sender })))
    (asserts! (> (len display-name) u0) ERR-INVALID-PARAMETER)
    (asserts! (<= (len display-name) u100) ERR-INVALID-PARAMETER)
    (asserts! (<= (len biography) u300) ERR-INVALID-PARAMETER)
    (if (is-some existing-account)
      ERR-ALREADY-EXISTS
      (ok (map-set host-accounts 
        { host-address: tx-sender }
        {
          public-display-name: display-name,
          profile-biography: biography,
          total-listings-created: u0,
          total-experiences-completed: u0,
          cumulative-rating: u0,
          account-verified: false,
          account-created-block: block-height
        }
      ))
    )
  )
)

;; Publish a new experience listing
(define-public (publish-experience-listing 
  (experience-title (string-ascii 100))
  (experience-description (string-ascii 500))
  (experience-location (string-ascii 100))
  (cost-per-person uint)
  (max-participants uint)
  (activity-duration-hours uint)
  (experience-category (string-ascii 50))
)
  (let ((next-listing-id (+ (var-get total-experiences-created) u1)))
    (asserts! (> (len experience-title) u0) ERR-INVALID-PARAMETER)
    (asserts! (<= (len experience-title) u100) ERR-INVALID-PARAMETER)
    (asserts! (> (len experience-description) u0) ERR-INVALID-PARAMETER)
    (asserts! (<= (len experience-description) u500) ERR-INVALID-PARAMETER)
    (asserts! (> (len experience-location) u0) ERR-INVALID-PARAMETER)
    (asserts! (<= (len experience-location) u100) ERR-INVALID-PARAMETER)
    (asserts! (> (len experience-category) u0) ERR-INVALID-PARAMETER)
    (asserts! (<= (len experience-category) u50) ERR-INVALID-PARAMETER)
    (asserts! (> cost-per-person u0) ERR-INVALID-PARAMETER)
    (asserts! (> max-participants u0) ERR-INVALID-PARAMETER)
    (asserts! (> activity-duration-hours u0) ERR-INVALID-PARAMETER)
    
    (begin
      (map-set experience-listings
        { listing-id: next-listing-id }
        {
          owner-address: tx-sender,
          experience-title: experience-title,
          experience-description: experience-description,
          experience-location: experience-location,
          cost-per-person: cost-per-person,
          max-participants: max-participants,
          activity-duration-hours: activity-duration-hours,
          experience-category: experience-category,
          listing-status: experience-status-active,
          completed-bookings: u0,
          aggregate-rating: u0,
          total-reviews: u0,
          listing-created-block: block-height
        }
      )
      (var-set total-experiences-created next-listing-id)
      
      (match (map-get? host-accounts { host-address: tx-sender })
        existing-account (map-set host-accounts 
          { host-address: tx-sender }
          (merge existing-account { total-listings-created: (+ (get total-listings-created existing-account) u1) })
        )
        (map-set host-accounts 
          { host-address: tx-sender }
          {
            public-display-name: "",
            profile-biography: "",
            total-listings-created: u1,
            total-experiences-completed: u0,
            cumulative-rating: u0,
            account-verified: false,
            account-created-block: block-height
          }
        )
      )
      
      (ok next-listing-id)
    )
  )
)

;; Modify the status of an experience listing
(define-public (modify-listing-status (listing-id uint) (updated-status uint))
  (begin
    (asserts! (> listing-id u0) ERR-INVALID-PARAMETER)
    (asserts! (<= listing-id (var-get total-experiences-created)) ERR-INVALID-PARAMETER)
    (match (map-get? experience-listings { listing-id: listing-id })
      listing-data
      (if (is-eq (get owner-address listing-data) tx-sender)
        (if (or (is-eq updated-status experience-status-active) 
                (is-eq updated-status experience-status-inactive) 
                (is-eq updated-status experience-status-suspended))
          (ok (map-set experience-listings 
            { listing-id: listing-id }
            (merge listing-data { listing-status: updated-status })
          ))
          ERR-INVALID-STATUS-TRANSITION
        )
        ERR-PERMISSION-DENIED
      )
      ERR-RESOURCE-NOT-FOUND
    )
  )
)

;; Configure available spots for a specific date
(define-public (configure-date-capacity (listing-id uint) (target-date-block uint) (remaining-spots uint))
  (begin
    (asserts! (> listing-id u0) ERR-INVALID-PARAMETER)
    (asserts! (<= listing-id (var-get total-experiences-created)) ERR-INVALID-PARAMETER)
    (asserts! (> target-date-block u0) ERR-INVALID-PARAMETER)
    (match (map-get? experience-listings { listing-id: listing-id })
      listing-data
      (if (is-eq (get owner-address listing-data) tx-sender)
        (if (<= remaining-spots (get max-participants listing-data))
          (ok (map-set experience-date-capacity
            { listing-id: listing-id, target-date-block: target-date-block }
            { remaining-spots: remaining-spots }
          ))
          ERR-INVALID-AMOUNT
        )
        ERR-PERMISSION-DENIED
      )
      ERR-RESOURCE-NOT-FOUND
    )
  )
)

;; Submit a reservation request for an experience
(define-public (submit-reservation (listing-id uint) (number-of-guests uint) (experience-scheduled-block uint))
  (begin
    (asserts! (> listing-id u0) ERR-INVALID-PARAMETER)
    (asserts! (<= listing-id (var-get total-experiences-created)) ERR-INVALID-PARAMETER)
    (asserts! (> number-of-guests u0) ERR-INVALID-PARAMETER)
    (asserts! (> experience-scheduled-block u0) ERR-INVALID-PARAMETER)
    (match (map-get? experience-listings { listing-id: listing-id })
      listing-data
      (let (
        (base-price (* (get cost-per-person listing-data) number-of-guests))
        (total-payment (compute-final-price base-price))
        (next-reservation-id (+ (var-get total-reservations-made) u1))
        (current-capacity (map-get? experience-date-capacity { listing-id: listing-id, target-date-block: experience-scheduled-block }))
      )
        (if (and 
          (is-eq (get listing-status listing-data) experience-status-active)
          (<= number-of-guests (get max-participants listing-data))
          (> experience-scheduled-block block-height)
        )
          (begin
            (asserts! 
              (match current-capacity
                capacity-data
                (if (>= (get remaining-spots capacity-data) number-of-guests)
                  (begin
                    (map-set experience-date-capacity
                      { listing-id: listing-id, target-date-block: experience-scheduled-block }
                      { remaining-spots: (- (get remaining-spots capacity-data) number-of-guests) }
                    )
                    true
                  )
                  false
                )
                (if (<= number-of-guests (get max-participants listing-data))
                  (begin
                    (map-set experience-date-capacity
                      { listing-id: listing-id, target-date-block: experience-scheduled-block }
                      { remaining-spots: (- (get max-participants listing-data) number-of-guests) }
                    )
                    true
                  )
                  false
                )
              )
              ERR-CAPACITY-EXCEEDED
            )
            
            (map-set customer-reservations
              { reservation-id: next-reservation-id }
              {
                listing-id: listing-id,
                customer-address: tx-sender,
                number-of-guests: number-of-guests,
                final-payment-amount: total-payment,
                reservation-created-block: block-height,
                experience-scheduled-block: experience-scheduled-block,
                reservation-status: reservation-status-pending,
                reservation-confirmed-block: block-height
              }
            )
            
            (map-set guest-reservation-index
              { customer-address: tx-sender, reservation-id: next-reservation-id }
              { listing-id: listing-id }
            )
            
            (map-set experience-listings
              { listing-id: listing-id }
              (merge listing-data { completed-bookings: (+ (get completed-bookings listing-data) u1) })
            )
            
            (var-set total-reservations-made next-reservation-id)
            (ok next-reservation-id)
          )
          ERR-INVALID-AMOUNT
        )
      )
      ERR-RESOURCE-NOT-FOUND
    )
  )
)

;; Accept a pending reservation request
(define-public (accept-reservation (reservation-id uint))
  (begin
    (asserts! (> reservation-id u0) ERR-INVALID-PARAMETER)
    (asserts! (<= reservation-id (var-get total-reservations-made)) ERR-INVALID-PARAMETER)
    (match (map-get? customer-reservations { reservation-id: reservation-id })
      reservation-data
      (match (map-get? experience-listings { listing-id: (get listing-id reservation-data) })
        listing-data
        (if (is-eq (get owner-address listing-data) tx-sender)
          (if (is-eq (get reservation-status reservation-data) reservation-status-pending)
            (ok (map-set customer-reservations
              { reservation-id: reservation-id }
              (merge reservation-data { reservation-status: reservation-status-confirmed })
            ))
            ERR-INVALID-STATUS-TRANSITION
          )
          ERR-PERMISSION-DENIED
        )
        ERR-RESOURCE-NOT-FOUND
      )
      ERR-RESOURCE-NOT-FOUND
    )
  )
)

;; Mark a reservation as fulfilled
(define-public (finalize-reservation (reservation-id uint))
  (begin
    (asserts! (> reservation-id u0) ERR-INVALID-PARAMETER)
    (asserts! (<= reservation-id (var-get total-reservations-made)) ERR-INVALID-PARAMETER)
    (match (map-get? customer-reservations { reservation-id: reservation-id })
      reservation-data
      (match (map-get? experience-listings { listing-id: (get listing-id reservation-data) })
        listing-data
        (if (is-eq (get owner-address listing-data) tx-sender)
          (if (and 
            (is-eq (get reservation-status reservation-data) reservation-status-confirmed)
            (<= (get experience-scheduled-block reservation-data) block-height)
          )
            (begin
              (map-set customer-reservations
                { reservation-id: reservation-id }
                (merge reservation-data { reservation-status: reservation-status-completed })
              )
              
              (match (map-get? host-accounts { host-address: tx-sender })
                account-data (map-set host-accounts 
                  { host-address: tx-sender }
                  (merge account-data { total-experiences-completed: (+ (get total-experiences-completed account-data) u1) })
                )
                true
              )
              
              (ok true)
            )
            ERR-INVALID-STATUS-TRANSITION
          )
          ERR-PERMISSION-DENIED
        )
        ERR-RESOURCE-NOT-FOUND
      )
      ERR-RESOURCE-NOT-FOUND
    )
  )
)

;; Withdraw a reservation before the scheduled date
(define-public (withdraw-reservation (reservation-id uint))
  (begin
    (asserts! (> reservation-id u0) ERR-INVALID-PARAMETER)
    (asserts! (<= reservation-id (var-get total-reservations-made)) ERR-INVALID-PARAMETER)
    (match (map-get? customer-reservations { reservation-id: reservation-id })
      reservation-data
      (if (is-eq (get customer-address reservation-data) tx-sender)
        (if (and 
          (or (is-eq (get reservation-status reservation-data) reservation-status-pending) 
              (is-eq (get reservation-status reservation-data) reservation-status-confirmed))
          (> (get experience-scheduled-block reservation-data) block-height)
        )
          (begin
            (map-set customer-reservations
              { reservation-id: reservation-id }
              (merge reservation-data { reservation-status: reservation-status-cancelled })
            )
            
            (match (map-get? experience-date-capacity 
              { listing-id: (get listing-id reservation-data), target-date-block: (get experience-scheduled-block reservation-data) })
              capacity-data
              (map-set experience-date-capacity
                { listing-id: (get listing-id reservation-data), target-date-block: (get experience-scheduled-block reservation-data) }
                { remaining-spots: (+ (get remaining-spots capacity-data) (get number-of-guests reservation-data)) }
              )
              true
            )
            
            (ok true)
          )
          ERR-INVALID-STATUS-TRANSITION
        )
        ERR-PERMISSION-DENIED
      )
      ERR-RESOURCE-NOT-FOUND
    )
  )
)

;; Post a review for a completed experience
(define-public (post-experience-review (listing-id uint) (reservation-id uint) (star-rating uint) (written-feedback (string-ascii 500)))
  (begin
    (asserts! (> listing-id u0) ERR-INVALID-PARAMETER)
    (asserts! (<= listing-id (var-get total-experiences-created)) ERR-INVALID-PARAMETER)
    (asserts! (> reservation-id u0) ERR-INVALID-PARAMETER)
    (asserts! (<= reservation-id (var-get total-reservations-made)) ERR-INVALID-PARAMETER)
    (asserts! (<= (len written-feedback) u500) ERR-INVALID-PARAMETER)
    (match (map-get? customer-reservations { reservation-id: reservation-id })
      reservation-data
      (if (and 
        (is-eq (get customer-address reservation-data) tx-sender)
        (is-eq (get listing-id reservation-data) listing-id)
        (is-eq (get reservation-status reservation-data) reservation-status-completed)
        (>= star-rating u1)
        (<= star-rating u5)
        (not (check-review-exists listing-id tx-sender))
      )
        (match (map-get? experience-listings { listing-id: listing-id })
          listing-data
          (let (
            (existing-review-count (get total-reviews listing-data))
            (existing-rating-sum (get aggregate-rating listing-data))
            (updated-review-count (+ existing-review-count u1))
            (updated-rating-average (/ (+ (* existing-rating-sum existing-review-count) star-rating) updated-review-count))
          )
            (map-set customer-reviews
              { listing-id: listing-id, customer-address: tx-sender }
              {
                reservation-id: reservation-id,
                star-rating: star-rating,
                written-feedback: written-feedback,
                review-submitted-block: block-height
              }
            )
            
            (map-set experience-listings
              { listing-id: listing-id }
              (merge listing-data { 
                aggregate-rating: updated-rating-average,
                total-reviews: updated-review-count
              })
            )
            
            (match (map-get? host-accounts { host-address: (get owner-address listing-data) })
              account-data
              (let (
                (existing-host-rating (get cumulative-rating account-data))
                (updated-host-rating (if (is-eq existing-host-rating u0) 
                  star-rating 
                  (/ (+ existing-host-rating star-rating) u2)
                ))
              )
                (map-set host-accounts
                  { host-address: (get owner-address listing-data) }
                  (merge account-data { cumulative-rating: updated-host-rating })
                )
              )
              true
            )
            
            (ok true)
          )
          ERR-RESOURCE-NOT-FOUND
        )
        ERR-RATING-OUT-OF-RANGE
      )
      ERR-RESOURCE-NOT-FOUND
    )
  )
)

;; Adjust platform commission rate (owner only)
(define-public (adjust-commission-rate (updated-rate-basis-points uint))
  (if (is-eq tx-sender contract-owner)
    (if (<= updated-rate-basis-points u1000)
      (ok (var-set commission-rate-basis-points updated-rate-basis-points))
      ERR-INVALID-AMOUNT
    )
    ERR-UNAUTHORIZED-ACCESS
  )
)

;; Certify a host account (owner only)
(define-public (certify-host-account (host-address principal))
  (begin
    (asserts! (is-eq tx-sender contract-owner) ERR-UNAUTHORIZED-ACCESS)
    (asserts! (not (is-eq host-address 'SP000000000000000000002Q6VF78)) ERR-INVALID-PARAMETER)
    (match (map-get? host-accounts { host-address: host-address })
      account-data
      (ok (map-set host-accounts
        { host-address: host-address }
        (merge account-data { account-verified: true })
      ))
      ERR-RESOURCE-NOT-FOUND
    )
  )
)

;; Disable an experience listing (owner only)
(define-public (disable-experience-listing (listing-id uint))
  (if (is-eq tx-sender contract-owner)
    (begin
      (asserts! (> listing-id u0) ERR-INVALID-PARAMETER)
      (asserts! (<= listing-id (var-get total-experiences-created)) ERR-INVALID-PARAMETER)
      (match (map-get? experience-listings { listing-id: listing-id })
        listing-data
        (ok (map-set experience-listings
          { listing-id: listing-id }
          (merge listing-data { listing-status: experience-status-suspended })
        ))
        ERR-RESOURCE-NOT-FOUND
      )
    )
    ERR-UNAUTHORIZED-ACCESS
  )
)