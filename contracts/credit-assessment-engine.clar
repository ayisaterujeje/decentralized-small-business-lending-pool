;; Credit Assessment Engine
;; Assess small business creditworthiness and determine loan eligibility with multi-factor risk scoring

;; Constants
(define-constant CONTRACT-OWNER tx-sender)
(define-constant ERR-UNAUTHORIZED (err u401))
(define-constant ERR-NOT-FOUND (err u404))
(define-constant ERR-INVALID-INPUT (err u400))
(define-constant ERR-ALREADY-EXISTS (err u409))
(define-constant ERR-INSUFFICIENT-CREDIT (err u402))
(define-constant ERR-LOAN-NOT-ELIGIBLE (err u403))
(define-constant ERR-INVALID-BUSINESS (err u405))

;; Data Variables
(define-data-var assessment-counter uint u0)
(define-data-var loan-request-counter uint u0)
(define-data-var business-counter uint u0)
(define-data-var assessment-fee uint u1000000) ;; 1 STX in microSTX
(define-data-var system-active bool true)
(define-data-var min-credit-score uint u300)
(define-data-var max-loan-amount uint u50000000000) ;; 50,000 STX in microSTX

;; Data Maps
(define-map business-profiles
  uint
  {
    owner: principal,
    business-name: (string-ascii 100),
    industry: (string-ascii 50),
    years-in-business: uint,
    annual-revenue: uint,
    monthly-revenue: uint,
    employee-count: uint,
    location: (string-ascii 100),
    business-type: (string-ascii 30),
    registration-date: uint,
    verified: bool,
    last-updated: uint
  }
)

(define-map credit-scores
  uint
  {
    business-id: uint,
    base-score: uint,
    revenue-score: uint,
    stability-score: uint,
    growth-score: uint,
    industry-score: uint,
    payment-history-score: uint,
    overall-score: uint,
    risk-category: (string-ascii 20),
    calculated-at: uint,
    valid-until: uint
  }
)

(define-map loan-requests
  uint
  {
    business-id: uint,
    requested-amount: uint,
    loan-purpose: (string-ascii 200),
    repayment-term: uint,
    requested-rate: uint,
    collateral-offered: (string-ascii 200),
    status: (string-ascii 20),
    credit-score-id: uint,
    approved-amount: uint,
    approved-rate: uint,
    approved-term: uint,
    requested-at: uint,
    reviewed-at: uint
  }
)

(define-map risk-assessment-factors
  uint
  {
    business-id: uint,
    debt-to-income-ratio: uint,
    cash-flow-stability: uint,
    market-conditions: uint,
    competitive-position: uint,
    management-experience: uint,
    financial-projections: uint,
    industry-risk: uint,
    geographic-risk: uint,
    overall-risk-level: uint
  }
)

(define-map industry-risk-profiles
  (string-ascii 50)
  {
    base-risk-score: uint,
    volatility-factor: uint,
    default-rate: uint,
    recovery-rate: uint,
    seasonal-variance: uint,
    growth-potential: uint,
    market-stability: uint
  }
)

(define-map business-financial-data
  uint
  {
    business-id: uint,
    current-assets: uint,
    current-liabilities: uint,
    total-debt: uint,
    monthly-expenses: uint,
    profit-margin: uint,
    cash-reserves: uint,
    accounts-receivable: uint,
    inventory-value: uint,
    last-updated: uint
  }
)

;; Initialize common industry risk profiles
(map-set industry-risk-profiles "retail" {
  base-risk-score: u350,
  volatility-factor: u70,
  default-rate: u15,
  recovery-rate: u60,
  seasonal-variance: u80,
  growth-potential: u65,
  market-stability: u70
})

(map-set industry-risk-profiles "technology" {
  base-risk-score: u400,
  volatility-factor: u85,
  default-rate: u12,
  recovery-rate: u70,
  seasonal-variance: u40,
  growth-potential: u90,
  market-stability: u60
})

(map-set industry-risk-profiles "manufacturing" {
  base-risk-score: u380,
  volatility-factor: u60,
  default-rate: u10,
  recovery-rate: u75,
  seasonal-variance: u50,
  growth-potential: u70,
  market-stability: u80
})

(map-set industry-risk-profiles "services" {
  base-risk-score: u360,
  volatility-factor: u50,
  default-rate: u8,
  recovery-rate: u80,
  seasonal-variance: u30,
  growth-potential: u75,
  market-stability: u85
})

;; Private Functions
(define-private (calculate-revenue-score (annual-revenue uint) (monthly-revenue uint))
  (let ((annual-from-monthly (* monthly-revenue u12))
        (revenue-consistency (if (> annual-revenue u0) (/ (* annual-from-monthly u100) annual-revenue) u0)))
    (if (and (>= revenue-consistency u80) (<= revenue-consistency u120))
      (+ u50 (/ annual-revenue u100000)) ;; Base score plus revenue factor
      (/ annual-revenue u150000) ;; Penalize inconsistent revenue
    )
  )
)

(define-private (calculate-stability-score (years-in-business uint) (employee-count uint))
  (let ((years-factor (* years-in-business u15))
        (employee-factor (* employee-count u5)))
    (+ years-factor employee-factor)
  )
)

(define-private (calculate-growth-score (current-revenue uint) (industry (string-ascii 50)))
  (match (map-get? industry-risk-profiles industry)
    industry-data
    (let ((growth-potential (get growth-potential industry-data)))
      (/ (* current-revenue growth-potential) u1000000)
    )
    u50 ;; Default growth score
  )
)

(define-private (calculate-industry-score (industry (string-ascii 50)))
  (match (map-get? industry-risk-profiles industry)
    industry-data (get base-risk-score industry-data)
    u350 ;; Default industry score
  )
)

(define-private (determine-risk-category (overall-score uint))
  (if (>= overall-score u700)
    "low"
    (if (>= overall-score u500)
      "medium"
      (if (>= overall-score u300)
        "high"
        "very-high"
      )
    )
  )
)

(define-private (calculate-interest-rate (risk-category (string-ascii 20)) (loan-amount uint))
  (let ((base-rate (if (is-eq risk-category "low")
                    u800  ;; 8%
                    (if (is-eq risk-category "medium")
                      u1200 ;; 12%
                      (if (is-eq risk-category "high")
                        u1800 ;; 18%
                        u2500 ;; 25%
                      )
                    )
                  ))
        (amount-adjustment (if (> loan-amount u10000000000) u200 u0))) ;; +2% for large loans
    (+ base-rate amount-adjustment)
  )
)

(define-private (calculate-max-eligible-amount (credit-score uint) (annual-revenue uint))
  (let ((score-multiplier (if (>= credit-score u700)
                           u30  ;; 3x
                           (if (>= credit-score u500)
                             u20  ;; 2x
                             u10  ;; 1x
                           )
                         ))
        (revenue-based-limit (/ (* annual-revenue score-multiplier) u100)))
    (if (< revenue-based-limit (var-get max-loan-amount))
      revenue-based-limit
      (var-get max-loan-amount)
    )
  )
)

;; Public Functions
(define-public (register-business (business-name (string-ascii 100)) (industry (string-ascii 50))
                                 (years-in-business uint) (annual-revenue uint) (monthly-revenue uint)
                                 (employee-count uint) (location (string-ascii 100))
                                 (business-type (string-ascii 30)))
  (let ((business-id (var-get business-counter)))
    (asserts! (var-get system-active) ERR-UNAUTHORIZED)
    (asserts! (> (len business-name) u0) ERR-INVALID-INPUT)
    (asserts! (> (len industry) u0) ERR-INVALID-INPUT)
    (asserts! (> annual-revenue u0) ERR-INVALID-INPUT)
    (asserts! (> monthly-revenue u0) ERR-INVALID-INPUT)
    
    ;; Pay assessment fee
    (try! (stx-transfer? (var-get assessment-fee) tx-sender CONTRACT-OWNER))
    
    (map-set business-profiles business-id {
      owner: tx-sender,
      business-name: business-name,
      industry: industry,
      years-in-business: years-in-business,
      annual-revenue: annual-revenue,
      monthly-revenue: monthly-revenue,
      employee-count: employee-count,
      location: location,
      business-type: business-type,
      registration-date: burn-block-height,
      verified: false,
      last-updated: burn-block-height
    })
    
    (var-set business-counter (+ business-id u1))
    (ok business-id)
  )
)

(define-public (calculate-credit-score (business-id uint))
  (let ((business-data (unwrap! (map-get? business-profiles business-id) ERR-NOT-FOUND))
        (assessment-id (var-get assessment-counter)))
    
    (asserts! (var-get system-active) ERR-UNAUTHORIZED)
    (asserts! (or (is-eq (get owner business-data) tx-sender) (is-eq tx-sender CONTRACT-OWNER)) ERR-UNAUTHORIZED)
    
    (let ((revenue-score (calculate-revenue-score (get annual-revenue business-data) (get monthly-revenue business-data)))
          (stability-score (calculate-stability-score (get years-in-business business-data) (get employee-count business-data)))
          (growth-score (calculate-growth-score (get annual-revenue business-data) (get industry business-data)))
          (industry-score (calculate-industry-score (get industry business-data)))
          (base-score u350)) ;; Default base score
      
      (let ((overall-score (+ base-score
                            (/ revenue-score u4)
                            (/ stability-score u4)
                            (/ growth-score u4)
                            (/ industry-score u4)))
            (risk-category (determine-risk-category overall-score)))
        
        (map-set credit-scores assessment-id {
          business-id: business-id,
          base-score: base-score,
          revenue-score: revenue-score,
          stability-score: stability-score,
          growth-score: growth-score,
          industry-score: industry-score,
          payment-history-score: u100, ;; Default for new businesses
          overall-score: overall-score,
          risk-category: risk-category,
          calculated-at: burn-block-height,
          valid-until: (+ burn-block-height u2160) ;; Valid for ~15 days
        })
        
        (var-set assessment-counter (+ assessment-id u1))
        (ok {
          assessment-id: assessment-id,
          credit-score: overall-score,
          risk-category: risk-category
        })
      )
    )
  )
)

(define-public (submit-loan-request (business-id uint) (requested-amount uint) (loan-purpose (string-ascii 200))
                                   (repayment-term uint) (collateral-offered (string-ascii 200)))
  (let ((request-id (var-get loan-request-counter))
        (business-data (unwrap! (map-get? business-profiles business-id) ERR-NOT-FOUND)))
    
    (asserts! (var-get system-active) ERR-UNAUTHORIZED)
    (asserts! (is-eq (get owner business-data) tx-sender) ERR-UNAUTHORIZED)
    (asserts! (> requested-amount u0) ERR-INVALID-INPUT)
    (asserts! (> repayment-term u0) ERR-INVALID-INPUT)
    (asserts! (<= repayment-term u60) ERR-INVALID-INPUT) ;; Max 5 years
    (asserts! (> (len loan-purpose) u0) ERR-INVALID-INPUT)
    
    ;; Check if business is verified
    (asserts! (get verified business-data) ERR-INVALID-BUSINESS)
    
    (map-set loan-requests request-id {
      business-id: business-id,
      requested-amount: requested-amount,
      loan-purpose: loan-purpose,
      repayment-term: repayment-term,
      requested-rate: u0, ;; Will be calculated
      collateral-offered: collateral-offered,
      status: "pending",
      credit-score-id: u0, ;; Will be updated after assessment
      approved-amount: u0,
      approved-rate: u0,
      approved-term: u0,
      requested-at: burn-block-height,
      reviewed-at: u0
    })
    
    (var-set loan-request-counter (+ request-id u1))
    (ok request-id)
  )
)

(define-public (review-loan-request (request-id uint) (credit-score-id uint))
  (let ((request-data (unwrap! (map-get? loan-requests request-id) ERR-NOT-FOUND))
        (credit-data (unwrap! (map-get? credit-scores credit-score-id) ERR-NOT-FOUND))
        (business-data (unwrap! (map-get? business-profiles (get business-id request-data)) ERR-NOT-FOUND)))
    
    (asserts! (is-eq tx-sender CONTRACT-OWNER) ERR-UNAUTHORIZED)
    (asserts! (var-get system-active) ERR-UNAUTHORIZED)
    (asserts! (is-eq (get status request-data) "pending") ERR-INVALID-INPUT)
    (asserts! (is-eq (get business-id credit-data) (get business-id request-data)) ERR-INVALID-INPUT)
    (asserts! (> (get valid-until credit-data) burn-block-height) ERR-INVALID-INPUT)
    
    (let ((overall-score (get overall-score credit-data))
          (risk-category (get risk-category credit-data))
          (max-eligible (calculate-max-eligible-amount overall-score (get annual-revenue business-data)))
          (approved-amount (if (< (get requested-amount request-data) max-eligible)
                            (get requested-amount request-data)
                            max-eligible))
          (approved-rate (calculate-interest-rate risk-category approved-amount))
          (is-eligible (>= overall-score (var-get min-credit-score))))
      
      (map-set loan-requests request-id (merge request-data {
        credit-score-id: credit-score-id,
        approved-amount: (if is-eligible approved-amount u0),
        approved-rate: (if is-eligible approved-rate u0),
        approved-term: (if is-eligible (get repayment-term request-data) u0),
        status: (if is-eligible "approved" "rejected"),
        reviewed-at: burn-block-height
      }))
      
      (ok {
        request-id: request-id,
        approved: is-eligible,
        approved-amount: (if is-eligible approved-amount u0),
        approved-rate: (if is-eligible approved-rate u0),
        credit-score: overall-score
      })
    )
  )
)

(define-public (update-business-financials (business-id uint) (current-assets uint) (current-liabilities uint)
                                          (total-debt uint) (monthly-expenses uint) (profit-margin uint)
                                          (cash-reserves uint))
  (let ((business-data (unwrap! (map-get? business-profiles business-id) ERR-NOT-FOUND)))
    (asserts! (var-get system-active) ERR-UNAUTHORIZED)
    (asserts! (is-eq (get owner business-data) tx-sender) ERR-UNAUTHORIZED)
    
    (map-set business-financial-data business-id {
      business-id: business-id,
      current-assets: current-assets,
      current-liabilities: current-liabilities,
      total-debt: total-debt,
      monthly-expenses: monthly-expenses,
      profit-margin: profit-margin,
      cash-reserves: cash-reserves,
      accounts-receivable: u0, ;; Optional field
      inventory-value: u0, ;; Optional field
      last-updated: burn-block-height
    })
    
    (ok true)
  )
)

(define-public (verify-business (business-id uint) (verified bool))
  (let ((business-data (unwrap! (map-get? business-profiles business-id) ERR-NOT-FOUND)))
    (asserts! (is-eq tx-sender CONTRACT-OWNER) ERR-UNAUTHORIZED)
    (asserts! (var-get system-active) ERR-UNAUTHORIZED)
    
    (map-set business-profiles business-id (merge business-data {
      verified: verified,
      last-updated: burn-block-height
    }))
    
    (ok verified)
  )
)

(define-public (set-assessment-fee (new-fee uint))
  (begin
    (asserts! (is-eq tx-sender CONTRACT-OWNER) ERR-UNAUTHORIZED)
    (var-set assessment-fee new-fee)
    (ok new-fee)
  )
)

(define-public (set-min-credit-score (new-score uint))
  (begin
    (asserts! (is-eq tx-sender CONTRACT-OWNER) ERR-UNAUTHORIZED)
    (asserts! (<= new-score u1000) ERR-INVALID-INPUT)
    (var-set min-credit-score new-score)
    (ok new-score)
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
(define-read-only (get-business-profile (business-id uint))
  (map-get? business-profiles business-id)
)

(define-read-only (get-credit-score (assessment-id uint))
  (map-get? credit-scores assessment-id)
)

(define-read-only (get-loan-request (request-id uint))
  (map-get? loan-requests request-id)
)

(define-read-only (get-business-financials (business-id uint))
  (map-get? business-financial-data business-id)
)

(define-read-only (get-industry-risk-profile (industry (string-ascii 50)))
  (map-get? industry-risk-profiles industry)
)

(define-read-only (calculate-loan-eligibility (business-id uint) (loan-amount uint))
  (match (map-get? business-profiles business-id)
    business-data
    (let ((max-eligible (calculate-max-eligible-amount u600 (get annual-revenue business-data))) ;; Assume medium credit score
          (is-eligible (<= loan-amount max-eligible)))
      {
        eligible: is-eligible,
        max-amount: max-eligible,
        estimated-rate: (calculate-interest-rate "medium" loan-amount)
      }
    )
    {
      eligible: false,
      max-amount: u0,
      estimated-rate: u0
    }
  )
)

(define-read-only (get-counters)
  {
    businesses: (var-get business-counter),
    assessments: (var-get assessment-counter),
    loan-requests: (var-get loan-request-counter)
  }
)

(define-read-only (get-system-parameters)
  {
    assessment-fee: (var-get assessment-fee),
    min-credit-score: (var-get min-credit-score),
    max-loan-amount: (var-get max-loan-amount),
    system-active: (var-get system-active)
  }
)

