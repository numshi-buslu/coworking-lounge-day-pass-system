;; title: coworking_lounge_day_pass_system
;; version: 1.0.0
;; summary: Smart contract for Coworking Lounge Day Pass System

(define-constant CONTRACT-OWNER tx-sender)
(define-constant ERR-UNAUTHORIZED (err u401))
(define-constant ERR-PASS-NOT-FOUND (err u404))
(define-constant ERR-PASS-EXPIRED (err u410))
(define-constant ERR-INVALID-AMOUNT (err u400))
(define-constant ERR-INSUFFICIENT-BALANCE (err u402))
(define-constant PASS-PRICE u50000000)
(define-constant PASS-VALIDITY-BLOCKS u144)

(define-map day-passes
  { pass-id: uint }
  { owner: principal, created-at: uint, expires-at: uint, is-used: bool }
)

(define-map user-balances
  { user: principal }
  { balance: uint }
)

(define-map lounge-amenities
  { amenity-id: uint }
  { name: (string-ascii 50), available: bool }
)

(define-data-var pass-counter uint u0)
(define-data-var amenity-counter uint u0)
(define-data-var lounge-revenue uint u0)

(define-public (purchase-day-pass)
  (let ((user tx-sender) (current-balance (default-to { balance: u0 } (map-get? user-balances { user: user }))))
    (if (>= (get balance current-balance) PASS-PRICE)
      (let ((new-pass-id (+ (var-get pass-counter) u1)))
        (map-set user-balances { user: user } { balance: (- (get balance current-balance) PASS-PRICE) })
        (map-set day-passes { pass-id: new-pass-id } { owner: user, created-at: burn-block-height, expires-at: (+ burn-block-height PASS-VALIDITY-BLOCKS), is-used: false })
        (var-set pass-counter new-pass-id)
        (var-set lounge-revenue (+ (var-get lounge-revenue) PASS-PRICE))
        (ok new-pass-id)
      )
      ERR-INSUFFICIENT-BALANCE
    )
  )
)

(define-public (use-day-pass (pass-id uint))
  (match (map-get? day-passes { pass-id: pass-id })
    pass-data
      (if (and (is-eq (get owner pass-data) tx-sender) (> (get expires-at pass-data) burn-block-height))
        (let ((updated-pass { owner: (get owner pass-data), created-at: (get created-at pass-data), expires-at: (get expires-at pass-data), is-used: true }))
          (map-set day-passes { pass-id: pass-id } updated-pass)
          (ok true)
        )
        ERR-PASS-EXPIRED
      )
    ERR-PASS-NOT-FOUND
  )
)

(define-public (add-user-balance (user principal) (amount uint))
  (if (is-eq tx-sender CONTRACT-OWNER)
    (let ((current-balance (default-to { balance: u0 } (map-get? user-balances { user: user }))))
      (map-set user-balances { user: user } { balance: (+ (get balance current-balance) amount) })
      (ok true)
    )
    ERR-UNAUTHORIZED
  )
)

(define-public (register-amenity (amenity-name (string-ascii 50)))
  (if (is-eq tx-sender CONTRACT-OWNER)
    (let ((new-amenity-id (+ (var-get amenity-counter) u1)))
      (map-set lounge-amenities { amenity-id: new-amenity-id } { name: amenity-name, available: true })
      (var-set amenity-counter new-amenity-id)
      (ok new-amenity-id)
    )
    ERR-UNAUTHORIZED
  )
)

(define-read-only (get-pass-details (pass-id uint))
  (map-get? day-passes { pass-id: pass-id })
)

(define-read-only (get-user-balance (user principal))
  (get balance (default-to { balance: u0 } (map-get? user-balances { user: user })))
)

(define-read-only (is-pass-valid (pass-id uint))
  (match (map-get? day-passes { pass-id: pass-id })
    pass-data
      (and (not (get is-used pass-data)) (> (get expires-at pass-data) burn-block-height))
    false
  )
)
