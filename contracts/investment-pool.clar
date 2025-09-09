;; title: investment-pool
;; version: 1.0.0
;; summary: Micro-Investment Pool smart contract
;; description: A smart contract for managing community investment pools, allowing members to contribute funds collectively and distribute returns proportionally.

;; =========================================
;; Constants
;; =========================================

;; Minimum contribution amount in micro-STX (1 STX = 1,000,000 micro-STX)
(define-constant MIN-CONTRIBUTION u1000000)

;; Maximum members in a pool
(define-constant MAX-POOL-MEMBERS u100)

;; Pool status enum values
(define-constant POOL-STATUS-ACTIVE u1)
(define-constant POOL-STATUS-FROZEN u2)
(define-constant POOL-STATUS-CLOSED u3)

;; Error codes
(define-constant ERR-NOT-ADMIN (err u100))
(define-constant ERR-ALREADY-ADMIN (err u101))
(define-constant ERR-POOL-FROZEN (err u102))
(define-constant ERR-POOL-CLOSED (err u103))
(define-constant ERR-UNAUTHORIZED (err u104))
(define-constant ERR-NOT-FOUND (err u105))
(define-constant ERR-ALREADY-MEMBER (err u106))
(define-constant ERR-MAX-MEMBERS-REACHED (err u107))
(define-constant ERR-INSUFFICIENT-FUNDS (err u108))
(define-constant ERR-BELOW-MIN-CONTRIBUTION (err u109))
(define-constant ERR-NO-CONTRIBUTION (err u110))
(define-constant ERR-INVALID-AMOUNT (err u111))
(define-constant ERR-INVALID-STATUS (err u112))
(define-constant ERR-NO-DIVIDENDS (err u113))
(define-constant ERR-NOT-MEMBER (err u114))

;; =========================================
;; Data Variables
;; =========================================

;; Pool status: ACTIVE, FROZEN, or CLOSED
(define-data-var pool-status uint POOL-STATUS-ACTIVE)

;; Total number of members in the pool
(define-data-var total-members uint u0)

;; Total pool balance in micro-STX
(define-data-var pool-balance uint u0)

;; Total contributions made to the pool
(define-data-var total-contributions uint u0)

;; Total investment returns (profits) received
(define-data-var total-returns uint u0)

;; Total amount distributed as dividends
(define-data-var total-dividends-distributed uint u0)

;; Timestamp of the last investment activity
(define-data-var last-activity-time uint u0)

;; =========================================
;; Data Maps
;; =========================================

;; Map of pool administrators with permissions to manage the pool
(define-map pool-admins principal bool)

;; Map of pool members with their membership status
(define-map pool-members principal bool)

;; Map tracking individual member contributions
(define-map member-contributions principal uint)

;; Map tracking pending withdrawals for members
(define-map pending-withdrawals principal uint)

;; Map tracking dividend shares for each member
(define-map dividend-shares principal uint)

;; =========================================
;; Private Functions
;; =========================================

;; Verify that the caller is an admin
(define-private (is-admin (caller principal))
  (default-to false (map-get? pool-admins caller)))

;; Verify that the caller is a member
(define-private (is-member (account principal))
  (default-to false (map-get? pool-members account)))

;; Verify that the pool is active
(define-private (is-active)
  (let ((status (var-get pool-status)))
    (is-eq status POOL-STATUS-ACTIVE)))

;; Calculate member's share percentage based on their contribution
;; Returns the percentage multiplied by 10000 (e.g., 25% = 2500)
(define-private (calculate-member-share (member principal))
  (let ((member-contribution (default-to u0 (map-get? member-contributions member)))
        (total-contributed (var-get total-contributions)))
    (if (> total-contributed u0)
        (/ (* member-contribution u10000) total-contributed)
        u0)))

;; Update the pool balance when receiving funds
(define-private (add-to-pool-balance (amount uint))
  (begin
    (var-set pool-balance (+ (var-get pool-balance) amount))
    (var-set last-activity-time u0)
    (ok true)))

;; Update the pool balance when removing funds
(define-private (subtract-from-pool-balance (amount uint))
  (let ((current-balance (var-get pool-balance)))
    (if (>= current-balance amount)
        (begin
          (var-set pool-balance (- current-balance amount))
          (var-set last-activity-time u0)
          (ok true))
        ERR-INSUFFICIENT-FUNDS)))

;; =========================================
;; Public Functions
;; =========================================

;; Initialize the pool with the contract deployer as the first admin
(define-public (initialize-pool)
  (let ((caller tx-sender))
    (begin
      (map-set pool-admins caller true)
      (var-set last-activity-time u0)
      (ok true))))

;; Add a new admin to the pool
(define-public (add-admin (new-admin principal))
  (let ((caller tx-sender))
    (if (is-admin caller)
        (begin
          (map-set pool-admins new-admin true)
          (ok true))
        ERR-NOT-ADMIN)))

;; Remove an admin from the pool
(define-public (remove-admin (admin principal))
  (let ((caller tx-sender))
    (if (and (is-admin caller) (not (is-eq caller admin)))
        (begin
          (map-delete pool-admins admin)
          (ok true))
        ERR-NOT-ADMIN)))

;; Change the status of the pool (Active, Frozen, Closed)
(define-public (set-pool-status (new-status uint))
  (let ((caller tx-sender))
    (if (is-admin caller)
        (if (or (is-eq new-status POOL-STATUS-ACTIVE)
                (is-eq new-status POOL-STATUS-FROZEN)
                (is-eq new-status POOL-STATUS-CLOSED))
            (begin
              (var-set pool-status new-status)
              (ok true))
            ERR-INVALID-STATUS)
        ERR-NOT-ADMIN)))

;; Register a new member to the pool
(define-public (register-member (new-member principal))
  (let ((caller tx-sender)
        (current-member-count (var-get total-members)))
    (if (is-admin caller)
        (if (is-active)
            (if (is-member new-member)
                ERR-ALREADY-MEMBER
                (if (< current-member-count MAX-POOL-MEMBERS)
                    (begin
                      (map-set pool-members new-member true)
                      (var-set total-members (+ current-member-count u1))
                      (ok true))
                    ERR-MAX-MEMBERS-REACHED))
            ERR-POOL-FROZEN)
        ERR-NOT-ADMIN)))

;; Remove a member from the pool
(define-public (remove-member (member principal))
  (let ((caller tx-sender)
        (current-member-count (var-get total-members)))
    (if (is-admin caller)
        (if (is-active)
            (if (is-member member)
                (begin
                  (map-delete pool-members member)
                  (var-set total-members (- current-member-count u1))
                  (ok true))
                ERR-NOT-FOUND)
            ERR-POOL-FROZEN)
        ERR-NOT-ADMIN)))

;; Make a contribution to the investment pool with default minimum amount
(define-public (contribute)
  (let ((caller tx-sender)
        (contribution-amount MIN-CONTRIBUTION))
    (if (is-active)
        (if (is-member caller)
            (begin
              (try! (stx-transfer? contribution-amount caller (as-contract tx-sender)))
              (map-set member-contributions caller 
                (+ (default-to u0 (map-get? member-contributions caller)) contribution-amount))
              (var-set total-contributions (+ (var-get total-contributions) contribution-amount))
              (add-to-pool-balance contribution-amount))
            ERR-NOT-MEMBER)
        ERR-POOL-FROZEN)))

;; Make a contribution of a specific amount to the investment pool
(define-public (contribute-amount (amount uint))
  (let ((caller tx-sender))
    (if (is-active)
        (if (is-member caller)
            (if (>= amount MIN-CONTRIBUTION)
                (begin
                  (try! (stx-transfer? amount caller (as-contract tx-sender)))
                  (map-set member-contributions caller 
                    (+ (default-to u0 (map-get? member-contributions caller)) amount))
                  (var-set total-contributions (+ (var-get total-contributions) amount))
                  (add-to-pool-balance amount))
                ERR-BELOW-MIN-CONTRIBUTION)
            ERR-NOT-MEMBER)
        ERR-POOL-FROZEN)))

;; Register investment returns (admin function)
(define-public (register-investment-return (amount uint))
  (let ((caller tx-sender))
    (if (is-admin caller)
        (if (> amount u0)
            (begin
              (try! (stx-transfer? amount caller (as-contract tx-sender)))
              (var-set total-returns (+ (var-get total-returns) amount))
              (add-to-pool-balance amount))
            ERR-INVALID-AMOUNT)
        ERR-NOT-ADMIN)))

;; Calculate and distribute dividends to all members
(define-public (distribute-dividends (amount uint))
  (let ((caller tx-sender)
        (current-balance (var-get pool-balance)))
    (if (is-admin caller)
        (if (is-active)
            (if (<= amount current-balance)
                (begin
                  (try! (subtract-from-pool-balance amount))
                  (var-set total-dividends-distributed (+ (var-get total-dividends-distributed) amount))
                  (ok true))
                ERR-INSUFFICIENT-FUNDS)
            ERR-POOL-FROZEN)
        ERR-NOT-ADMIN)))

;; Request a withdrawal from the pool
(define-public (request-withdrawal (amount uint))
  (let ((caller tx-sender)
        (member-contribution (default-to u0 (map-get? member-contributions caller))))
    (if (is-active)
        (if (is-member caller)
            (if (<= amount member-contribution)
                (begin
                  (map-set pending-withdrawals caller amount)
                  (ok true))
                ERR-INSUFFICIENT-FUNDS)
            ERR-NOT-MEMBER)
        ERR-POOL-FROZEN)))

;; Process a pending withdrawal (admin function)
(define-public (process-withdrawal (member principal))
  (let ((caller tx-sender)
        (withdrawal-amount (default-to u0 (map-get? pending-withdrawals member)))
        (current-balance (var-get pool-balance)))
    (if (is-admin caller)
        (if (is-active)
            (if (> withdrawal-amount u0)
                (if (<= withdrawal-amount current-balance)
                    (begin
                      (try! (as-contract (stx-transfer? withdrawal-amount tx-sender member)))
                      (map-set member-contributions member 
                        (- (default-to u0 (map-get? member-contributions member)) withdrawal-amount))
                      (map-delete pending-withdrawals member)
                      (subtract-from-pool-balance withdrawal-amount))
                    ERR-INSUFFICIENT-FUNDS)
                ERR-NO-CONTRIBUTION)
            ERR-POOL-FROZEN)
        ERR-NOT-ADMIN)))

;; =========================================
;; Read-only Functions
;; =========================================

;; Get the current pool status
(define-read-only (get-pool-status)
  (var-get pool-status))

;; Get the total number of members
(define-read-only (get-total-members)
  (var-get total-members))

;; Get the current pool balance
(define-read-only (get-pool-balance)
  (var-get pool-balance))

;; Get the total contributions made to the pool
(define-read-only (get-total-contributions)
  (var-get total-contributions))

;; Get the total returns received from investments
(define-read-only (get-total-returns)
  (var-get total-returns))

;; Get the total dividends distributed
(define-read-only (get-total-dividends-distributed)
  (var-get total-dividends-distributed))

;; Check if an account is a pool member
(define-read-only (is-pool-member (account principal))
  (is-member account))

;; Check if an account is a pool admin
(define-read-only (is-pool-admin (account principal))
  (is-admin account))

;; Get a member's contribution amount
(define-read-only (get-member-contribution (member principal))
  (default-to u0 (map-get? member-contributions member)))

;; Get a member's pending withdrawal amount
(define-read-only (get-pending-withdrawal (member principal))
  (default-to u0 (map-get? pending-withdrawals member)))

;; Get a member's share percentage (multiplied by 10000)
(define-read-only (get-member-share-percentage (member principal))
  (calculate-member-share member))

;; Get the last activity timestamp
(define-read-only (get-last-activity-time)
  (var-get last-activity-time))

