;; Peer Funding Coordinator
;; Coordinate peer-to-peer lending for small businesses with automated matching and fund management

;; Constants
(define-constant CONTRACT-OWNER tx-sender)
(define-constant ERR-UNAUTHORIZED (err u401))
(define-constant ERR-NOT-FOUND (err u404))
(define-constant ERR-INVALID-INPUT (err u400))
(define-constant ERR-ALREADY-EXISTS (err u409))
(define-constant ERR-INSUFFICIENT-FUNDS (err u402))
(define-constant ERR-LOAN-NOT-ACTIVE (err u403))
(define-constant ERR-FUNDING-COMPLETE (err u406))
(define-constant ERR-REPAYMENT-FAILED (err u407))
(define-constant ERR-INVALID-STATUS (err u408))

;; Data Variables
(define-data-var loan-pool-counter uint u0)
(define-data-var funding-commitment-counter uint u0)
(define-data-var repayment-counter uint u0)
(define-data-var lender-counter uint u0)
(define-data-var platform-fee-rate uint u250) ;; 2.5% in basis points
(define-data-var minimum-funding-amount uint u100000000) ;; 100 STX in microSTX
(define-data-var maximum-funding-per-lender uint u10000000000) ;; 10,000 STX in microSTX
(define-data-var system-active bool true)
(define-data-var total-funds-pooled uint u0)
(define-data-var total-loans-funded uint u0)

;; Data Maps
(define-map loan-pools
  uint
  {
    borrower: principal,
    loan-amount: uint,
    interest-rate: uint,
    repayment-term: uint,
    loan-purpose: (string-ascii 200),
    credit-score: uint,
    risk-category: (string-ascii 20),
    collateral-description: (string-ascii 200),
    funding-target: uint,
    current-funding: uint,
    funding-deadline: uint,
    repayment-start: uint,
    status: (string-ascii 20),
    created-at: uint,
    funded-at: uint,
    completed-at: uint,
    monthly-payment: uint,
    total-interest: uint,
    remaining-balance: uint
  }
)

(define-map funding-commitments
  uint
  {
    lender: principal,
    loan-pool-id: uint,
    commitment-amount: uint,
    funded-amount: uint,
    expected-return: uint,
    commitment-date: uint,
    funding-date: uint,
    status: (string-ascii 20),
    interest-earned: uint,
    principal-returned: uint,
    last-payment-received: uint
  }
)

(define-map lender-profiles
  uint
  {
    lender: principal,
    total-committed: uint,
    total-funded: uint,
    active-loans: uint,
    completed-loans: uint,
    total-interest-earned: uint,
    average-return-rate: uint,
    risk-tolerance: (string-ascii 20),
    preferred-loan-size: uint,
    registration-date: uint,
    last-active: uint,
    reputation-score: uint
  }
)

(define-map loan-repayments
  uint
  {
    loan-pool-id: uint,
    payment-number: uint,
    due-date: uint,
    amount-due: uint,
    principal-portion: uint,
    interest-portion: uint,
    amount-paid: uint,
    payment-date: uint,
    late-fee: uint,
    status: (string-ascii 20),
    days-late: uint
  }
)

(define-map loan-funding-history
  { loan-id: uint, lender-id: uint }
  {
    funding-amount: uint,
    funding-percentage: uint,
    expected-monthly-return: uint,
    actual-returns-received: uint,
    funding-timestamp: uint,
    last-return-date: uint
  }
)

(define-map borrower-loan-history
  principal
  {
    total-borrowed: uint,
    total-repaid: uint,
    active-loans: uint,
    completed-loans: uint,
    defaulted-loans: uint,
    average-repayment-time: uint,
    credit-utilization: uint,
    last-loan-date: uint
  }
)

(define-map platform-statistics
  (string-ascii 20)
  {
    total-value: uint,
    count: uint,
    average: uint,
    last-updated: uint
  }
)

;; Initialize platform statistics
(map-set platform-statistics "total-funded" {
  total-value: u0,
  count: u0,
  average: u0,
  last-updated: burn-block-height
})

(map-set platform-statistics "default-rate" {
  total-value: u0,
  count: u0,
  average: u0,
  last-updated: burn-block-height
})

;; Private Functions
(define-private (calculate-monthly-payment (loan-amount uint) (interest-rate uint) (term-months uint))
  (let ((monthly-rate (/ interest-rate u1200)) ;; Convert annual percentage to monthly decimal
        (rate-factor (pow (+ u100 monthly-rate) term-months)))
    (if (> monthly-rate u0)
      (/ (* loan-amount (* monthly-rate rate-factor)) (- rate-factor u100))
      (/ loan-amount term-months) ;; Simple division for 0% interest
    )
  )
)

(define-private (calculate-total-interest (loan-amount uint) (monthly-payment uint) (term-months uint))
  (let ((total-payments (* monthly-payment term-months)))
    (if (> total-payments loan-amount)
      (- total-payments loan-amount)
      u0
    )
  )
)

(define-private (calculate-funding-percentage (funded-amount uint) (total-funding uint))
  (if (> total-funding u0)
    (/ (* funded-amount u10000) total-funding) ;; Return in basis points
    u0
  )
)

(define-private (calculate-expected-return (funding-amount uint) (interest-rate uint) (term-months uint))
  (let ((annual-return (/ (* funding-amount interest-rate) u10000))
        (total-return (/ (* annual-return term-months) u12)))
    total-return
  )
)

(define-private (distribute-payment (loan-pool-id uint) (payment-amount uint))
  (let ((loan-data (unwrap! (map-get? loan-pools loan-pool-id) ERR-NOT-FOUND))
        (platform-fee (/ (* payment-amount (var-get platform-fee-rate)) u10000))
        (net-payment (- payment-amount platform-fee)))
    
    ;; Transfer platform fee
    (try! (stx-transfer? platform-fee tx-sender CONTRACT-OWNER))
    
    ;; Distribute remaining payment proportionally to lenders
    ;; This is a simplified distribution - would need iteration in production
    (ok net-payment)
  )
)

(define-private (update-lender-statistics (lender-id uint) (funding-amount uint))
  (match (map-get? lender-profiles lender-id)
    lender-data
    (let ((updated-data (merge lender-data {
            total-funded: (+ (get total-funded lender-data) funding-amount),
            active-loans: (+ (get active-loans lender-data) u1),
            last-active: burn-block-height
          })))
      (map-set lender-profiles lender-id updated-data)
      true
    )
    false
  )
)

(define-private (calculate-risk-adjusted-rate (base-rate uint) (risk-category (string-ascii 20)))
  (let ((risk-premium (if (is-eq risk-category "low")
                       u0
                       (if (is-eq risk-category "medium")
                         u200  ;; +2%
                         (if (is-eq risk-category "high")
                           u400  ;; +4%
                           u600  ;; +6% for very-high risk
                         )
                       )
                     )))
    (+ base-rate risk-premium)
  )
)

;; Public Functions
(define-public (create-loan-pool (loan-amount uint) (interest-rate uint) (repayment-term uint)
                                (loan-purpose (string-ascii 200)) (credit-score uint)
                                (risk-category (string-ascii 20)) (collateral-description (string-ascii 200)))
  (let ((pool-id (var-get loan-pool-counter))
        (funding-deadline (+ burn-block-height u1440)) ;; 10 days in blocks
        (monthly-payment (calculate-monthly-payment loan-amount interest-rate repayment-term))
        (total-interest (calculate-total-interest loan-amount monthly-payment repayment-term)))
    
    (asserts! (var-get system-active) ERR-UNAUTHORIZED)
    (asserts! (> loan-amount u0) ERR-INVALID-INPUT)
    (asserts! (>= loan-amount (var-get minimum-funding-amount)) ERR-INVALID-INPUT)
    (asserts! (> repayment-term u0) ERR-INVALID-INPUT)
    (asserts! (<= repayment-term u60) ERR-INVALID-INPUT) ;; Max 5 years
    (asserts! (> (len loan-purpose) u0) ERR-INVALID-INPUT)
    (asserts! (> credit-score u0) ERR-INVALID-INPUT)
    
    (map-set loan-pools pool-id {
      borrower: tx-sender,
      loan-amount: loan-amount,
      interest-rate: interest-rate,
      repayment-term: repayment-term,
      loan-purpose: loan-purpose,
      credit-score: credit-score,
      risk-category: risk-category,
      collateral-description: collateral-description,
      funding-target: loan-amount,
      current-funding: u0,
      funding-deadline: funding-deadline,
      repayment-start: u0,
      status: "funding",
      created-at: burn-block-height,
      funded-at: u0,
      completed-at: u0,
      monthly-payment: monthly-payment,
      total-interest: total-interest,
      remaining-balance: loan-amount
    })
    
    (var-set loan-pool-counter (+ pool-id u1))
    (ok pool-id)
  )
)

(define-public (register-lender (risk-tolerance (string-ascii 20)) (preferred-loan-size uint))
  (let ((lender-id (var-get lender-counter)))
    (asserts! (var-get system-active) ERR-UNAUTHORIZED)
    (asserts! (> (len risk-tolerance) u0) ERR-INVALID-INPUT)
    (asserts! (> preferred-loan-size u0) ERR-INVALID-INPUT)
    
    (map-set lender-profiles lender-id {
      lender: tx-sender,
      total-committed: u0,
      total-funded: u0,
      active-loans: u0,
      completed-loans: u0,
      total-interest-earned: u0,
      average-return-rate: u0,
      risk-tolerance: risk-tolerance,
      preferred-loan-size: preferred-loan-size,
      registration-date: burn-block-height,
      last-active: burn-block-height,
      reputation-score: u100 ;; Starting reputation score
    })
    
    (var-set lender-counter (+ lender-id u1))
    (ok lender-id)
  )
)

(define-public (commit-funding (loan-pool-id uint) (commitment-amount uint))
  (let ((commitment-id (var-get funding-commitment-counter))
        (pool-data (unwrap! (map-get? loan-pools loan-pool-id) ERR-NOT-FOUND)))
    
    (asserts! (var-get system-active) ERR-UNAUTHORIZED)
    (asserts! (> commitment-amount u0) ERR-INVALID-INPUT)
    (asserts! (>= commitment-amount (var-get minimum-funding-amount)) ERR-INVALID-INPUT)
    (asserts! (<= commitment-amount (var-get maximum-funding-per-lender)) ERR-INVALID-INPUT)
    (asserts! (is-eq (get status pool-data) "funding") ERR-INVALID-STATUS)
    (asserts! (< burn-block-height (get funding-deadline pool-data)) ERR-INVALID-INPUT)
    
    ;; Check if this would over-fund the loan
    (let ((new-funding (+ (get current-funding pool-data) commitment-amount)))
      (asserts! (<= new-funding (get funding-target pool-data)) ERR-FUNDING-COMPLETE)
      
      ;; Transfer funds to contract
      (try! (stx-transfer? commitment-amount tx-sender (as-contract tx-sender)))
      
      (map-set funding-commitments commitment-id {
        lender: tx-sender,
        loan-pool-id: loan-pool-id,
        commitment-amount: commitment-amount,
        funded-amount: commitment-amount,
        expected-return: (calculate-expected-return commitment-amount (get interest-rate pool-data) (get repayment-term pool-data)),
        commitment-date: burn-block-height,
        funding-date: burn-block-height,
        status: "active",
        interest-earned: u0,
        principal-returned: u0,
        last-payment-received: u0
      })
      
      ;; Update loan pool funding
      (map-set loan-pools loan-pool-id (merge pool-data {
        current-funding: new-funding,
        status: (if (is-eq new-funding (get funding-target pool-data)) "funded" "funding")
      }))
      
      ;; Update platform statistics
      (var-set total-funds-pooled (+ (var-get total-funds-pooled) commitment-amount))
      
      (var-set funding-commitment-counter (+ commitment-id u1))
      
      ;; If fully funded, activate the loan
      (if (is-eq new-funding (get funding-target pool-data))
        (try! (activate-loan loan-pool-id))
        true
      )
      
      (ok commitment-id)
    )
  )
)

(define-public (activate-loan (loan-pool-id uint))
  (let ((pool-data (unwrap! (map-get? loan-pools loan-pool-id) ERR-NOT-FOUND)))
    (asserts! (is-eq tx-sender CONTRACT-OWNER) ERR-UNAUTHORIZED)
    (asserts! (var-get system-active) ERR-UNAUTHORIZED)
    (asserts! (is-eq (get status pool-data) "funded") ERR-INVALID-STATUS)
    
    ;; Transfer loan amount to borrower
    (try! (as-contract (stx-transfer? (get loan-amount pool-data) tx-sender (get borrower pool-data))))
    
    ;; Update loan status
    (map-set loan-pools loan-pool-id (merge pool-data {
      status: "active",
      funded-at: burn-block-height,
      repayment-start: burn-block-height
    }))
    
    ;; Update platform statistics
    (var-set total-loans-funded (+ (var-get total-loans-funded) u1))
    
    (ok true)
  )
)

(define-public (make-repayment (loan-pool-id uint) (payment-amount uint))
  (let ((pool-data (unwrap! (map-get? loan-pools loan-pool-id) ERR-NOT-FOUND))
        (repayment-id (var-get repayment-counter)))
    
    (asserts! (var-get system-active) ERR-UNAUTHORIZED)
    (asserts! (is-eq tx-sender (get borrower pool-data)) ERR-UNAUTHORIZED)
    (asserts! (is-eq (get status pool-data) "active") ERR-LOAN-NOT-ACTIVE)
    (asserts! (> payment-amount u0) ERR-INVALID-INPUT)
    
    ;; Transfer payment to contract
    (try! (stx-transfer? payment-amount tx-sender (as-contract tx-sender)))
    
    ;; Distribute payment to lenders
    (let ((net-payment (try! (distribute-payment loan-pool-id payment-amount)))
          (new-balance (if (> (get remaining-balance pool-data) payment-amount)
                        (- (get remaining-balance pool-data) payment-amount)
                        u0)))
      
      ;; Record repayment
      (map-set loan-repayments repayment-id {
        loan-pool-id: loan-pool-id,
        payment-number: u1, ;; Simplified - would track payment sequence
        due-date: burn-block-height,
        amount-due: (get monthly-payment pool-data),
        principal-portion: payment-amount, ;; Simplified
        interest-portion: u0, ;; Simplified
        amount-paid: payment-amount,
        payment-date: burn-block-height,
        late-fee: u0,
        status: "paid",
        days-late: u0
      })
      
      ;; Update loan balance
      (map-set loan-pools loan-pool-id (merge pool-data {
        remaining-balance: new-balance,
        status: (if (is-eq new-balance u0) "completed" "active"),
        completed-at: (if (is-eq new-balance u0) burn-block-height (get completed-at pool-data))
      }))
      
      ;; Update borrower history
      (let ((borrower (get borrower pool-data)))
        (match (map-get? borrower-loan-history borrower)
          borrower-data
          (map-set borrower-loan-history borrower (merge borrower-data {
            total-repaid: (+ (get total-repaid borrower-data) payment-amount)
          }))
          (map-set borrower-loan-history borrower {
            total-borrowed: (get loan-amount pool-data),
            total-repaid: payment-amount,
            active-loans: u1,
            completed-loans: (if (is-eq new-balance u0) u1 u0),
            defaulted-loans: u0,
            average-repayment-time: u0,
            credit-utilization: u0,
            last-loan-date: (get created-at pool-data)
          })
        )
      )
      
      (var-set repayment-counter (+ repayment-id u1))
      (ok repayment-id)
    )
  )
)

(define-public (withdraw-investment-returns (commitment-id uint))
  (let ((commitment-data (unwrap! (map-get? funding-commitments commitment-id) ERR-NOT-FOUND))
        (pool-data (unwrap! (map-get? loan-pools (get loan-pool-id commitment-data)) ERR-NOT-FOUND)))
    
    (asserts! (var-get system-active) ERR-UNAUTHORIZED)
    (asserts! (is-eq tx-sender (get lender commitment-data)) ERR-UNAUTHORIZED)
    (asserts! (is-eq (get status pool-data) "completed") ERR-LOAN-NOT-ACTIVE)
    
    (let ((total-return (+ (get funded-amount commitment-data) (get interest-earned commitment-data))))
      ;; Transfer returns to lender
      (try! (as-contract (stx-transfer? total-return tx-sender (get lender commitment-data))))
      
      ;; Update commitment status
      (map-set funding-commitments commitment-id (merge commitment-data {
        status: "completed",
        principal-returned: (get funded-amount commitment-data)
      }))
      
      (ok total-return)
    )
  )
)

(define-public (set-platform-fee (new-rate uint))
  (begin
    (asserts! (is-eq tx-sender CONTRACT-OWNER) ERR-UNAUTHORIZED)
    (asserts! (<= new-rate u1000) ERR-INVALID-INPUT) ;; Max 10%
    (var-set platform-fee-rate new-rate)
    (ok new-rate)
  )
)

(define-public (set-funding-limits (min-amount uint) (max-per-lender uint))
  (begin
    (asserts! (is-eq tx-sender CONTRACT-OWNER) ERR-UNAUTHORIZED)
    (asserts! (> min-amount u0) ERR-INVALID-INPUT)
    (asserts! (> max-per-lender min-amount) ERR-INVALID-INPUT)
    
    (var-set minimum-funding-amount min-amount)
    (var-set maximum-funding-per-lender max-per-lender)
    (ok true)
  )
)

(define-public (toggle-system (active bool))
  (begin
    (asserts! (is-eq tx-sender CONTRACT-OWNER) ERR-UNAUTHORIZED)
    (var-set system-active active)
    (ok active)
  )
)

;; Read-only functions
(define-read-only (get-loan-pool (pool-id uint))
  (map-get? loan-pools pool-id)
)

(define-read-only (get-funding-commitment (commitment-id uint))
  (map-get? funding-commitments commitment-id)
)

(define-read-only (get-lender-profile (lender-id uint))
  (map-get? lender-profiles lender-id)
)

(define-read-only (get-loan-repayment (repayment-id uint))
  (map-get? loan-repayments repayment-id)
)

(define-read-only (get-borrower-history (borrower principal))
  (map-get? borrower-loan-history borrower)
)

(define-read-only (get-platform-statistics)
  {
    total-funds-pooled: (var-get total-funds-pooled),
    total-loans-funded: (var-get total-loans-funded),
    platform-fee-rate: (var-get platform-fee-rate),
    active-pools: (var-get loan-pool-counter),
    total-lenders: (var-get lender-counter)
  }
)

(define-read-only (calculate-investment-return (commitment-id uint))
  (match (map-get? funding-commitments commitment-id)
    commitment-data
    (match (map-get? loan-pools (get loan-pool-id commitment-data))
      pool-data
      {
        principal: (get funded-amount commitment-data),
        expected-interest: (get expected-return commitment-data),
        current-earned: (get interest-earned commitment-data),
        total-return: (+ (get funded-amount commitment-data) (get interest-earned commitment-data)),
        loan-status: (get status pool-data)
      }
      {
        principal: u0,
        expected-interest: u0,
        current-earned: u0,
        total-return: u0,
        loan-status: "not-found"
      }
    )
    {
      principal: u0,
      expected-interest: u0,
      current-earned: u0,
      total-return: u0,
      loan-status: "not-found"
    }
  )
)

(define-read-only (get-funding-opportunities (risk-tolerance (string-ascii 20)) (min-amount uint) (max-amount uint))
  ;; Simplified function - would implement filtering logic in production
  {
    available-pools: (var-get loan-pool-counter),
    matching-criteria: risk-tolerance,
    amount-range: { min: min-amount, max: max-amount }
  }
)

(define-read-only (get-system-parameters)
  {
    platform-fee-rate: (var-get platform-fee-rate),
    minimum-funding-amount: (var-get minimum-funding-amount),
    maximum-funding-per-lender: (var-get maximum-funding-per-lender),
    system-active: (var-get system-active)
  }
)

