;; PreDictate - Prediction Market Smart Contract
;; A decentralized prediction market platform on Stacks

;; Constants
(define-constant CONTRACT-OWNER tx-sender)
(define-constant ERR-OWNER-ONLY (err u100))
(define-constant ERR-NOT-FOUND (err u101))
(define-constant ERR-UNAUTHORIZED (err u102))
(define-constant ERR-INVALID-AMOUNT (err u103))
(define-constant ERR-MARKET-CLOSED (err u104))
(define-constant ERR-MARKET-RESOLVED (err u105))
(define-constant ERR-INSUFFICIENT-FUNDS (err u106))
(define-constant ERR-INVALID-OUTCOME (err u107))
(define-constant ERR-ALREADY-RESOLVED (err u108))
(define-constant ERR-MARKET-NOT-RESOLVED (err u109))
(define-constant ERR-NO-BETS-PLACED (err u110))

;; Data Variables
(define-data-var market-counter uint u0)
(define-data-var platform-fee-rate uint u250) ;; 2.5% in basis points

;; Data Maps
(define-map markets
    { market-id: uint }
    {
        creator: principal,
        title: (string-ascii 256),
        description: (string-ascii 1024),
        end-time: uint,
        resolution-time: uint,
        total-yes-bets: uint,
        total-no-bets: uint,
        resolved: bool,
        outcome: (optional bool),
        resolver: principal
    }
)

(define-map user-bets
    { market-id: uint, user: principal }
    {
        yes-amount: uint,
        no-amount: uint,
        claimed: bool
    }
)

(define-map market-participants
    { market-id: uint }
    { participant-count: uint }
)

;; Private Functions
(define-private (is-contract-owner)
    (is-eq tx-sender CONTRACT-OWNER)
)

(define-private (calculate-platform-fee (amount uint))
    (/ (* amount (var-get platform-fee-rate)) u10000)
)

(define-private (calculate-payout (bet-amount uint) (winning-pool uint) (total-pool uint))
    (if (is-eq total-pool u0)
        u0
        (/ (* bet-amount total-pool) winning-pool)
    )
)

;; Public Functions

;; Create a new prediction market
(define-public (create-market (title (string-ascii 256)) 
                             (description (string-ascii 1024)) 
                             (end-time uint) 
                             (resolution-time uint))
    (let ((market-id (+ (var-get market-counter) u1)))
        (asserts! (> end-time burn-block-height) (err u400))
        (asserts! (> resolution-time end-time) (err u401))
        
        (map-set markets
            { market-id: market-id }
            {
                creator: tx-sender,
                title: title,
                description: description,
                end-time: end-time,
                resolution-time: resolution-time,
                total-yes-bets: u0,
                total-no-bets: u0,
                resolved: false,
                outcome: none,
                resolver: tx-sender
            }
        )
        
        (map-set market-participants
            { market-id: market-id }
            { participant-count: u0 }
        )
        
        (var-set market-counter market-id)
        (ok market-id)
    )
)

;; Place a bet on a market
(define-public (place-bet (market-id uint) (outcome bool) (amount uint))
    (let ((market (unwrap! (map-get? markets { market-id: market-id }) ERR-NOT-FOUND))
          (existing-bet (default-to 
                         { yes-amount: u0, no-amount: u0, claimed: false }
                         (map-get? user-bets { market-id: market-id, user: tx-sender }))))
        
        (asserts! (> amount u0) ERR-INVALID-AMOUNT)
        (asserts! (<= burn-block-height (get end-time market)) ERR-MARKET-CLOSED)
        (asserts! (not (get resolved market)) ERR-MARKET-RESOLVED)
        
        ;; Transfer STX from user to contract
        (try! (stx-transfer? amount tx-sender (as-contract tx-sender)))
        
        ;; Update user bet
        (if outcome
            ;; Betting YES
            (map-set user-bets
                { market-id: market-id, user: tx-sender }
                {
                    yes-amount: (+ (get yes-amount existing-bet) amount),
                    no-amount: (get no-amount existing-bet),
                    claimed: false
                }
            )
            ;; Betting NO
            (map-set user-bets
                { market-id: market-id, user: tx-sender }
                {
                    yes-amount: (get yes-amount existing-bet),
                    no-amount: (+ (get no-amount existing-bet) amount),
                    claimed: false
                }
            )
        )
        
        ;; Update market totals
        (if outcome
            ;; Betting YES
            (map-set markets
                { market-id: market-id }
                (merge market { total-yes-bets: (+ (get total-yes-bets market) amount) })
            )
            ;; Betting NO
            (map-set markets
                { market-id: market-id }
                (merge market { total-no-bets: (+ (get total-no-bets market) amount) })
            )
        )
        
        (ok true)
    )
)

;; Resolve a market (only resolver can call this)
(define-public (resolve-market (market-id uint) (outcome bool))
    (let ((market (unwrap! (map-get? markets { market-id: market-id }) ERR-NOT-FOUND)))
        (asserts! (is-eq tx-sender (get resolver market)) ERR-UNAUTHORIZED)
        (asserts! (> burn-block-height (get resolution-time market)) (err u402))
        (asserts! (not (get resolved market)) ERR-ALREADY-RESOLVED)
        
        (map-set markets
            { market-id: market-id }
            (merge market
                {
                    resolved: true,
                    outcome: (some outcome)
                }
            )
        )
        
        (ok true)
    )
)

;; Claim winnings from a resolved market
(define-public (claim-winnings (market-id uint))
    (let ((market (unwrap! (map-get? markets { market-id: market-id }) ERR-NOT-FOUND))
          (user-bet (unwrap! (map-get? user-bets { market-id: market-id, user: tx-sender }) ERR-NO-BETS-PLACED))
          (market-outcome (unwrap! (get outcome market) ERR-MARKET-NOT-RESOLVED)))
        
        (asserts! (get resolved market) ERR-MARKET-NOT-RESOLVED)
        (asserts! (not (get claimed user-bet)) (err u403))
        
        (let ((total-pool (+ (get total-yes-bets market) (get total-no-bets market)))
              (winning-pool (if market-outcome (get total-yes-bets market) (get total-no-bets market)))
              (user-winning-bet (if market-outcome (get yes-amount user-bet) (get no-amount user-bet)))
              (payout (if (> user-winning-bet u0)
                         (calculate-payout user-winning-bet total-pool winning-pool)
                         u0))
              (platform-fee (calculate-platform-fee payout))
              (net-payout (- payout platform-fee)))
            
            (asserts! (> user-winning-bet u0) (err u404))
            
            ;; Mark as claimed
            (map-set user-bets
                { market-id: market-id, user: tx-sender }
                (merge user-bet { claimed: true })
            )
            
            ;; Transfer winnings to user
            (if (> net-payout u0)
                (begin
                    (try! (as-contract (stx-transfer? net-payout tx-sender tx-sender)))
                    true
                )
                true
            )
            
            ;; Transfer platform fee to contract owner
            (if (> platform-fee u0)
                (begin
                    (try! (as-contract (stx-transfer? platform-fee tx-sender CONTRACT-OWNER)))
                    true
                )
                true
            )
            
            (ok net-payout)
        )
    )
)

;; Change resolver for a market (only current resolver can call this)
(define-public (change-resolver (market-id uint) (new-resolver principal))
    (let ((market (unwrap! (map-get? markets { market-id: market-id }) ERR-NOT-FOUND)))
        (asserts! (is-eq tx-sender (get resolver market)) ERR-UNAUTHORIZED)
        (asserts! (not (get resolved market)) ERR-MARKET-RESOLVED)
        
        (map-set markets
            { market-id: market-id }
            (merge market { resolver: new-resolver })
        )
        
        (ok true)
    )
)

;; Update platform fee rate (only owner)
(define-public (set-platform-fee-rate (new-rate uint))
    (begin
        (asserts! (is-contract-owner) ERR-OWNER-ONLY)
        (asserts! (<= new-rate u1000) (err u405)) ;; Max 10%
        (var-set platform-fee-rate new-rate)
        (ok true)
    )
)

;; Read-only Functions

;; Get market details
(define-read-only (get-market (market-id uint))
    (map-get? markets { market-id: market-id })
)

;; Get user bet details
(define-read-only (get-user-bet (market-id uint) (user principal))
    (map-get? user-bets { market-id: market-id, user: user })
)

;; Get current market counter
(define-read-only (get-market-counter)
    (var-get market-counter)
)

;; Get platform fee rate
(define-read-only (get-platform-fee-rate)
    (var-get platform-fee-rate)
)

;; Calculate potential payout for a bet
(define-read-only (calculate-potential-payout (market-id uint) (outcome bool) (bet-amount uint))
    (let ((market (unwrap! (map-get? markets { market-id: market-id }) ERR-NOT-FOUND)))
        (let ((current-yes-bets (get total-yes-bets market))
              (current-no-bets (get total-no-bets market))
              (projected-yes-bets (if outcome (+ current-yes-bets bet-amount) current-yes-bets))
              (projected-no-bets (if outcome current-no-bets (+ current-no-bets bet-amount)))
              (total-pool (+ projected-yes-bets projected-no-bets))
              (winning-pool (if outcome projected-yes-bets projected-no-bets)))
            
            (if (> winning-pool u0)
                (ok (calculate-payout bet-amount total-pool winning-pool))
                (ok u0)
            )
        )
    )
)

;; Get market statistics
(define-read-only (get-market-stats (market-id uint))
    (let ((market (unwrap! (map-get? markets { market-id: market-id }) ERR-NOT-FOUND)))
        (let ((total-pool (+ (get total-yes-bets market) (get total-no-bets market)))
              (yes-percentage (if (> total-pool u0)
                                (/ (* (get total-yes-bets market) u10000) total-pool)
                                u5000))
              (no-percentage (if (> total-pool u0)
                               (/ (* (get total-no-bets market) u10000) total-pool)
                               u5000)))
            (ok {
                total-pool: total-pool,
                yes-bets: (get total-yes-bets market),
                no-bets: (get total-no-bets market),
                yes-percentage: yes-percentage,
                no-percentage: no-percentage,
                resolved: (get resolved market),
                outcome: (get outcome market)
            })
        )
    )
)