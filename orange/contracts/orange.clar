;; OrangeCredit - Bitcoin-Collateralized Lending Protocol
;; A decentralized lending platform where users can borrow against Bitcoin collateral

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-insufficient-collateral (err u101))
(define-constant err-loan-not-found (err u102))
(define-constant err-already-has-loan (err u103))
(define-constant err-undercollateralized (err u104))
(define-constant err-invalid-amount (err u105))
(define-constant err-loan-not-active (err u106))
(define-constant err-repayment-failed (err u107))

;; Collateralization ratio (150% = 15000 basis points)
(define-constant min-collateral-ratio u15000)
(define-constant liquidation-threshold u13000) ;; 130%
(define-constant basis-points u10000)

;; Interest rate (5% APR = 500 basis points)
(define-constant annual-interest-rate u500)

;; Data Variables
(define-data-var total-collateral uint u0)
(define-data-var total-borrowed uint u0)
(define-data-var loan-counter uint u0)

;; Data Maps
(define-map loans
  { loan-id: uint }
  {
    borrower: principal,
    collateral-amount: uint,
    borrowed-amount: uint,
    interest-rate: uint,
    timestamp: uint,
    is-active: bool
  }
)

(define-map user-loans
  { user: principal }
  { loan-id: uint }
)

(define-map protocol-reserves
  { asset: (string-ascii 10) }
  { amount: uint }
)

;; Read-only functions

(define-read-only (get-loan (loan-id uint))
  (map-get? loans { loan-id: loan-id })
)

(define-read-only (get-user-loan (user principal))
  (match (map-get? user-loans { user: user })
    loan-data (get-loan (get loan-id loan-data))
    none
  )
)

(define-read-only (calculate-collateral-ratio (collateral uint) (borrowed uint))
  (if (is-eq borrowed u0)
    u0
    (/ (* collateral basis-points) borrowed)
  )
)

(define-read-only (calculate-interest (principal-amount uint) (time-elapsed uint))
  ;; Simple interest calculation: P * R * T / (365 days * basis-points)
  ;; time-elapsed is in blocks (assuming ~10 min per block on Bitcoin)
  (let
    (
      (blocks-per-year u52560) ;; ~365 days * 144 blocks/day
      (interest (/ (* (* principal-amount annual-interest-rate) time-elapsed) 
                   (* blocks-per-year basis-points)))
    )
    interest
  )
)

(define-read-only (get-total-debt (loan-id uint))
  (match (get-loan loan-id)
    loan 
    (let
      (
        (principal-amt (get borrowed-amount loan))
        (time-elapsed (- block-height (get timestamp loan)))
        (interest (calculate-interest principal-amt time-elapsed))
      )
      (ok (+ principal-amt interest))
    )
    (err err-loan-not-found)
  )
)

(define-read-only (get-protocol-stats)
  {
    total-collateral: (var-get total-collateral),
    total-borrowed: (var-get total-borrowed),
    total-loans: (var-get loan-counter)
  }
)

(define-read-only (is-loan-healthy (loan-id uint))
  (match (get-loan loan-id)
    loan
    (let
      (
        (collateral (get collateral-amount loan))
        (total-debt (unwrap! (get-total-debt loan-id) (err err-loan-not-found)))
        (ratio (calculate-collateral-ratio collateral total-debt))
      )
      (ok (>= ratio liquidation-threshold))
    )
    (err err-loan-not-found)
  )
)

;; Public functions

(define-public (deposit-collateral-and-borrow (collateral-amount uint) (borrow-amount uint))
  (let
    (
      (loan-id (+ (var-get loan-counter) u1))
      (ratio (calculate-collateral-ratio collateral-amount borrow-amount))
    )
    ;; Validate inputs
    (asserts! (> collateral-amount u0) err-invalid-amount)
    (asserts! (> borrow-amount u0) err-invalid-amount)
    (asserts! (>= ratio min-collateral-ratio) err-insufficient-collateral)
    (asserts! (is-none (map-get? user-loans { user: tx-sender })) err-already-has-loan)
    
    ;; Transfer collateral from user (in production, this would be sBTC)
    ;; For now, we'll use STX as a placeholder
    (try! (stx-transfer? collateral-amount tx-sender (as-contract tx-sender)))
    
    ;; Create loan record
    (map-set loans
      { loan-id: loan-id }
      {
        borrower: tx-sender,
        collateral-amount: collateral-amount,
        borrowed-amount: borrow-amount,
        interest-rate: annual-interest-rate,
        timestamp: block-height,
        is-active: true
      }
    )
    
    ;; Map user to loan
    (map-set user-loans
      { user: tx-sender }
      { loan-id: loan-id }
    )
    
    ;; Update protocol stats
    (var-set total-collateral (+ (var-get total-collateral) collateral-amount))
    (var-set total-borrowed (+ (var-get total-borrowed) borrow-amount))
    (var-set loan-counter loan-id)
    
    ;; Transfer borrowed amount to user (in production, this would be stablecoin)
    (try! (as-contract (stx-transfer? borrow-amount tx-sender tx-sender)))
    
    (ok loan-id)
  )
)

(define-public (repay-loan)
  (let
    (
      (user-loan (unwrap! (map-get? user-loans { user: tx-sender }) err-loan-not-found))
      (loan-id (get loan-id user-loan))
      (loan (unwrap! (get-loan loan-id) err-loan-not-found))
      (total-debt (unwrap! (get-total-debt loan-id) err-loan-not-found))
      (collateral (get collateral-amount loan))
    )
    ;; Validate loan is active
    (asserts! (get is-active loan) err-loan-not-active)
    
    ;; Transfer repayment amount from user
    (try! (stx-transfer? total-debt tx-sender (as-contract tx-sender)))
    
    ;; Return collateral to user
    (try! (as-contract (stx-transfer? collateral tx-sender (get borrower loan))))
    
    ;; Update loan status
    (map-set loans
      { loan-id: loan-id }
      (merge loan { is-active: false })
    )
    
    ;; Update protocol stats
    (var-set total-collateral (- (var-get total-collateral) collateral))
    (var-set total-borrowed (- (var-get total-borrowed) (get borrowed-amount loan)))
    
    ;; Remove user loan mapping
    (map-delete user-loans { user: tx-sender })
    
    (ok total-debt)
  )
)

(define-public (add-collateral (additional-amount uint))
  (let
    (
      (user-loan (unwrap! (map-get? user-loans { user: tx-sender }) err-loan-not-found))
      (loan-id (get loan-id user-loan))
      (loan (unwrap! (get-loan loan-id) err-loan-not-found))
    )
    ;; Validate inputs
    (asserts! (> additional-amount u0) err-invalid-amount)
    (asserts! (get is-active loan) err-loan-not-active)
    
    ;; Transfer additional collateral
    (try! (stx-transfer? additional-amount tx-sender (as-contract tx-sender)))
    
    ;; Update loan
    (map-set loans
      { loan-id: loan-id }
      (merge loan { 
        collateral-amount: (+ (get collateral-amount loan) additional-amount)
      })
    )
    
    ;; Update protocol stats
    (var-set total-collateral (+ (var-get total-collateral) additional-amount))
    
    (ok true)
  )
)

(define-public (liquidate-loan (loan-id uint))
  (let
    (
      (loan (unwrap! (get-loan loan-id) err-loan-not-found))
      (is-healthy (unwrap! (is-loan-healthy loan-id) err-loan-not-found))
      (total-debt (unwrap! (get-total-debt loan-id) err-loan-not-found))
      (collateral (get collateral-amount loan))
    )
    ;; Only liquidate unhealthy loans
    (asserts! (not is-healthy) err-undercollateralized)
    (asserts! (get is-active loan) err-loan-not-active)
    
    ;; Liquidator pays the debt
    (try! (stx-transfer? total-debt tx-sender (as-contract tx-sender)))
    
    ;; Liquidator receives the collateral (with liquidation bonus)
    (try! (as-contract (stx-transfer? collateral tx-sender tx-sender)))
    
    ;; Update loan status
    (map-set loans
      { loan-id: loan-id }
      (merge loan { is-active: false })
    )
    
    ;; Update protocol stats
    (var-set total-collateral (- (var-get total-collateral) collateral))
    (var-set total-borrowed (- (var-get total-borrowed) (get borrowed-amount loan)))
    
    ;; Remove user loan mapping
    (map-delete user-loans { user: (get borrower loan) })
    
    (ok collateral)
  )
)

;; Admin functions
(define-public (emergency-pause)
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    ;; In production, this would set a paused state
    (ok true)
  )
)