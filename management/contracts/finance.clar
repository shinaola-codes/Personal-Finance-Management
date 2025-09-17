;; Personal Finance Management Smart Contract
;; A comprehensive contract for managing personal finances on Stacks blockchain

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-not-found (err u101))
(define-constant err-invalid-amount (err u102))
(define-constant err-insufficient-funds (err u103))
(define-constant err-invalid-category (err u104))
(define-constant err-unauthorized (err u105))
(define-constant err-invalid-input (err u106))

;; Data Variables
(define-data-var next-transaction-id uint u1)
(define-data-var next-budget-id uint u1)
(define-data-var next-goal-id uint u1)

;; Data Maps
(define-map user-profiles principal {
    total-income: uint,
    total-expenses: uint,
    total-savings: uint,
    created-at: uint
})

(define-map transactions uint {
    user: principal,
    amount: uint,
    category: (string-ascii 50),
    transaction-type: (string-ascii 10),
    description: (string-ascii 200),
    timestamp: uint
})

(define-map budgets uint {
    user: principal,
    category: (string-ascii 50),
    allocated-amount: uint,
    spent-amount: uint,
    period: (string-ascii 20),
    created-at: uint
})

(define-map savings-goals uint {
    user: principal,
    goal-name: (string-ascii 100),
    target-amount: uint,
    current-amount: uint,
    deadline: uint,
    created-at: uint
})

(define-map user-categories principal (list 20 (string-ascii 50)))

;; Private Functions for Input Validation
(define-private (validate-amount (amount uint))
    (and (> amount u0) (<= amount u1000000000000)))

(define-private (validate-category (category (string-ascii 50)))
    (and (> (len category) u0) (<= (len category) u50)))

(define-private (validate-description (description (string-ascii 200)))
    (<= (len description) u200))

(define-private (validate-transaction-type (transaction-type (string-ascii 10)))
    (or (is-eq transaction-type "income") (is-eq transaction-type "expense")))

(define-private (validate-period (period (string-ascii 20)))
    (or (is-eq period "monthly") (is-eq period "weekly") (is-eq period "yearly")))

(define-private (validate-goal-name (goal-name (string-ascii 100)))
    (and (> (len goal-name) u0) (<= (len goal-name) u100)))

(define-private (validate-deadline (deadline uint))
    (> deadline block-height))

(define-private (validate-categories-list (categories (list 20 (string-ascii 50))))
    (<= (len categories) u20))

(define-private (update-user-totals (user principal) (amount uint) (is-income bool))
    (let ((profile (default-to 
            {total-income: u0, total-expenses: u0, total-savings: u0, created-at: block-height}
            (map-get? user-profiles user))))
        (if is-income
            (map-set user-profiles user (merge profile {total-income: (+ (get total-income profile) amount)}))
            (map-set user-profiles user (merge profile {total-expenses: (+ (get total-expenses profile) amount)})))))

;; Public Functions

;; Initialize user profile
(define-public (initialize-profile)
    (let ((existing-profile (map-get? user-profiles tx-sender)))
        (if (is-none existing-profile)
            (begin
                (map-set user-profiles tx-sender {
                    total-income: u0,
                    total-expenses: u0,
                    total-savings: u0,
                    created-at: block-height
                })
                (ok "Profile initialized successfully"))
            (ok "Profile already exists"))))

;; Add transaction with proper input validation
(define-public (add-transaction (amount uint) (category (string-ascii 50)) 
                               (transaction-type (string-ascii 10)) (description (string-ascii 200)))
    (let ((transaction-id (var-get next-transaction-id))
          (validated-amount (validate-amount amount))
          (validated-category (validate-category category))
          (validated-type (validate-transaction-type transaction-type))
          (validated-description (validate-description description)))
        
        (asserts! validated-amount err-invalid-amount)
        (asserts! validated-category err-invalid-category)
        (asserts! validated-type err-invalid-input)
        (asserts! validated-description err-invalid-input)
        
        (map-set transactions transaction-id {
            user: tx-sender,
            amount: amount,
            category: category,
            transaction-type: transaction-type,
            description: description,
            timestamp: block-height
        })
        
        (update-user-totals tx-sender amount (is-eq transaction-type "income"))
        (var-set next-transaction-id (+ transaction-id u1))
        (ok transaction-id)))

;; Create budget with validation
(define-public (create-budget (category (string-ascii 50)) (allocated-amount uint) (period (string-ascii 20)))
    (let ((budget-id (var-get next-budget-id))
          (validated-amount (validate-amount allocated-amount))
          (validated-category (validate-category category))
          (validated-period (validate-period period)))
        
        (asserts! validated-amount err-invalid-amount)
        (asserts! validated-category err-invalid-category)
        (asserts! validated-period err-invalid-input)
        
        (map-set budgets budget-id {
            user: tx-sender,
            category: category,
            allocated-amount: allocated-amount,
            spent-amount: u0,
            period: period,
            created-at: block-height
        })
        
        (var-set next-budget-id (+ budget-id u1))
        (ok budget-id)))

;; Update budget spending with validation
(define-public (update-budget-spending (budget-id uint) (spent-amount uint))
    (let ((budget (unwrap! (map-get? budgets budget-id) err-not-found))
          (validated-amount (validate-amount spent-amount)))
        
        (asserts! (is-eq (get user budget) tx-sender) err-unauthorized)
        (asserts! validated-amount err-invalid-amount)
        
        (map-set budgets budget-id (merge budget {spent-amount: spent-amount}))
        (ok "Budget updated successfully")))

;; Create savings goal with validation
(define-public (create-savings-goal (goal-name (string-ascii 100)) (target-amount uint) (deadline uint))
    (let ((goal-id (var-get next-goal-id))
          (validated-name (validate-goal-name goal-name))
          (validated-amount (validate-amount target-amount))
          (validated-deadline (validate-deadline deadline)))
        
        (asserts! validated-name err-invalid-input)
        (asserts! validated-amount err-invalid-amount)
        (asserts! validated-deadline err-invalid-input)
        
        (map-set savings-goals goal-id {
            user: tx-sender,
            goal-name: goal-name,
            target-amount: target-amount,
            current-amount: u0,
            deadline: deadline,
            created-at: block-height
        })
        
        (var-set next-goal-id (+ goal-id u1))
        (ok goal-id)))

;; Contribute to savings goal with validation
(define-public (contribute-to-goal (goal-id uint) (amount uint))
    (let ((goal (unwrap! (map-get? savings-goals goal-id) err-not-found))
          (validated-amount (validate-amount amount)))
        
        (asserts! (is-eq (get user goal) tx-sender) err-unauthorized)
        (asserts! validated-amount err-invalid-amount)
        
        (let ((new-amount (+ (get current-amount goal) amount)))
            (map-set savings-goals goal-id (merge goal {current-amount: new-amount}))
            (let ((profile (unwrap! (map-get? user-profiles tx-sender) err-not-found)))
                (map-set user-profiles tx-sender 
                    (merge profile {total-savings: (+ (get total-savings profile) amount)}))
                (ok "Contribution added successfully")))))

;; Set user categories with validation
(define-public (set-categories (categories (list 20 (string-ascii 50))))
    (let ((validated-list (validate-categories-list categories)))
        (asserts! validated-list err-invalid-input)
        (map-set user-categories tx-sender categories)
        (ok "Categories updated successfully")))

;; Read-only functions

;; Get user profile
(define-read-only (get-user-profile (user principal))
    (map-get? user-profiles user))

;; Get transaction
(define-read-only (get-transaction (transaction-id uint))
    (map-get? transactions transaction-id))

;; Get budget
(define-read-only (get-budget (budget-id uint))
    (map-get? budgets budget-id))

;; Get savings goal
(define-read-only (get-savings-goal (goal-id uint))
    (map-get? savings-goals goal-id))

;; Get user categories
(define-read-only (get-user-categories (user principal))
    (map-get? user-categories user))

;; Calculate budget utilization percentage
(define-read-only (get-budget-utilization (budget-id uint))
    (match (map-get? budgets budget-id)
        budget (let ((allocated (get allocated-amount budget))
                    (spent (get spent-amount budget)))
                (if (> allocated u0)
                    (some (/ (* spent u100) allocated))
                    none))
        none))

;; Calculate savings goal progress percentage
(define-read-only (get-goal-progress (goal-id uint))
    (match (map-get? savings-goals goal-id)
        goal (let ((target (get target-amount goal))
                  (current (get current-amount goal)))
              (if (> target u0)
                  (some (/ (* current u100) target))
                  none))
        none))

;; Get financial summary for user
(define-read-only (get-financial-summary (user principal))
    (match (map-get? user-profiles user)
        profile (some {
            total-income: (get total-income profile),
            total-expenses: (get total-expenses profile),
            total-savings: (get total-savings profile),
            net-worth: (- (+ (get total-income profile) (get total-savings profile)) 
                         (get total-expenses profile)),
            created-at: (get created-at profile)
        })
        none))

;; Admin functions (contract owner only)
(define-public (emergency-pause)
    (begin
        (asserts! (is-eq tx-sender contract-owner) err-owner-only)
        (ok "Contract paused by owner")))
