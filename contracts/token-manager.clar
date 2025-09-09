;; title: token-manager
;; version: 1.0.0
;; summary: Pool Share Token Manager
;; description: A token manager contract for non-transferable pool share tokens that represent ownership in micro-investment pools.

;; =========================================
;; Token Definition
;; =========================================

;; Define the fungible token for pool shares
;; These tokens represent ownership percentage in the investment pool
(define-fungible-token pool-share-token)

;; =========================================
;; Constants
;; =========================================

;; Token name and symbol
(define-constant TOKEN-NAME "InvestHub Pool Share")
(define-constant TOKEN-SYMBOL "IHPS")
(define-constant TOKEN-DECIMALS u6)

;; Maximum supply of tokens (representing 100% ownership)
(define-constant MAX-SUPPLY u1000000)

;; Minimum token amount for operations
(define-constant MIN-TOKEN-AMOUNT u1)

;; Error codes
(define-constant ERR-NOT-AUTHORIZED (err u200))
(define-constant ERR-NOT-ADMIN (err u201))
(define-constant ERR-INVALID-AMOUNT (err u202))
(define-constant ERR-INSUFFICIENT-BALANCE (err u203))
(define-constant ERR-TRANSFER-DISABLED (err u204))
(define-constant ERR-MINT-FAILED (err u205))
(define-constant ERR-BURN-FAILED (err u206))
(define-constant ERR-INVALID-RECIPIENT (err u207))
(define-constant ERR-MAX-SUPPLY-EXCEEDED (err u208))
(define-constant ERR-TOKEN-FROZEN (err u209))
(define-constant ERR-ALREADY-INITIALIZED (err u210))
(define-constant ERR-NOT-INITIALIZED (err u211))
(define-constant ERR-INVALID-PERCENTAGE (err u212))
(define-constant ERR-ZERO-AMOUNT (err u213))
(define-constant ERR-ACCOUNT-NOT-FOUND (err u214))
(define-constant ERR-TOKEN-LOCKED (err u215))

;; =========================================
;; Data Variables
;; =========================================

;; Total supply of tokens currently in circulation
(define-data-var total-supply uint u0)

;; Contract initialization status
(define-data-var initialized bool false)

;; Token contract status (active/frozen)
(define-data-var contract-frozen bool false)

;; Last minting timestamp
(define-data-var last-mint-time uint u0)

;; Last burning timestamp  
(define-data-var last-burn-time uint u0)

;; Total number of token holders
(define-data-var holder-count uint u0)

;; Total amount of tokens burned throughout contract lifetime
(define-data-var total-burned uint u0)

;; Total amount of tokens minted throughout contract lifetime
(define-data-var total-minted uint u0)

;; =========================================
;; Data Maps
;; =========================================

;; Map of administrators who can manage tokens
(define-map token-admins principal bool)

;; Map tracking individual token balances
(define-map token-balances principal uint)

;; Map tracking whether accounts are active token holders
(define-map active-holders principal bool)

;; Map tracking token lock status for individual accounts
(define-map account-locks principal bool)

;; Map tracking historical minting events for audit
(define-map mint-history uint {recipient: principal, amount: uint, timestamp: uint})

;; Map tracking historical burning events for audit
(define-map burn-history uint {account: principal, amount: uint, timestamp: uint})

;; Counter for minting events
(define-data-var mint-counter uint u0)

;; Counter for burning events
(define-data-var burn-counter uint u0)

;; =========================================
;; Private Functions
;; =========================================

;; Check if caller is an admin
(define-private (is-admin (caller principal))
  (default-to false (map-get? token-admins caller)))

;; Check if contract is initialized
(define-private (is-initialized)
  (var-get initialized))

;; Check if contract is frozen
(define-private (is-frozen)
  (var-get contract-frozen))

;; Check if account is locked
(define-private (is-account-locked (account principal))
  (default-to false (map-get? account-locks account)))

;; Update holder count when balance changes
(define-private (update-holder-status (account principal) (new-balance uint))
  (let ((was-holder (default-to false (map-get? active-holders account)))
        (is-holder (> new-balance u0)))
    (begin
      (if (and (not was-holder) is-holder)
          ;; New holder - increment count
          (begin
            (map-set active-holders account true)
            (var-set holder-count (+ (var-get holder-count) u1)))
          ;; Check if holder becomes non-holder
          (if (and was-holder (not is-holder))
              (begin
                (map-delete active-holders account)
                (var-set holder-count (- (var-get holder-count) u1)))
              ;; No change in holder status
              true))
      (ok true))))

;; Internal function to update token balance
(define-private (set-balance (account principal) (new-balance uint))
  (begin
    (map-set token-balances account new-balance)
    (unwrap-panic (update-holder-status account new-balance))
    (ok true)))

;; Internal mint function (bypasses transfer restrictions)
(define-private (mint-tokens-internal (recipient principal) (amount uint))
  (let ((current-balance (get-balance recipient))
        (new-balance (+ current-balance amount))
        (current-supply (var-get total-supply))
        (new-supply (+ current-supply amount))
        (current-time u0)
        (mint-id (var-get mint-counter)))
    (begin
      ;; Check supply limit
      (asserts! (<= new-supply MAX-SUPPLY) ERR-MAX-SUPPLY-EXCEEDED)
      ;; Mint tokens
      (try! (ft-mint? pool-share-token amount recipient))
      ;; Update internal tracking
      (unwrap-panic (set-balance recipient new-balance))
      (var-set total-supply new-supply)
      (var-set total-minted (+ (var-get total-minted) amount))
      (var-set last-mint-time current-time)
      ;; Record minting event
      (map-set mint-history mint-id {recipient: recipient, amount: amount, timestamp: current-time})
      (var-set mint-counter (+ mint-id u1))
      (ok true))))

;; Internal burn function
(define-private (burn-tokens-internal (account principal) (amount uint))
  (let ((current-balance (get-balance account))
        (new-balance (- current-balance amount))
        (current-supply (var-get total-supply))
        (new-supply (- current-supply amount))
        (current-time u0)
        (burn-id (var-get burn-counter)))
    (begin
      ;; Check sufficient balance
      (asserts! (>= current-balance amount) ERR-INSUFFICIENT-BALANCE)
      ;; Burn tokens
      (try! (ft-burn? pool-share-token amount account))
      ;; Update internal tracking
      (unwrap-panic (set-balance account new-balance))
      (var-set total-supply new-supply)
      (var-set total-burned (+ (var-get total-burned) amount))
      (var-set last-burn-time current-time)
      ;; Record burning event
      (map-set burn-history burn-id {account: account, amount: amount, timestamp: current-time})
      (var-set burn-counter (+ burn-id u1))
      (ok true))))

;; =========================================
;; Public Functions
;; =========================================

;; Initialize the token contract (one-time setup)
(define-public (initialize)
  (let ((caller tx-sender))
    (if (is-initialized)
        ERR-ALREADY-INITIALIZED
        (begin
          (map-set token-admins caller true)
          (var-set initialized true)
          (var-set last-mint-time u0)
          (ok true)))))

;; Add a new admin (admin-only)
(define-public (add-admin (new-admin principal))
  (let ((caller tx-sender))
    (if (and (is-initialized) (is-admin caller))
        (begin
          (map-set token-admins new-admin true)
          (ok true))
        ERR-NOT-ADMIN)))

;; Remove an admin (admin-only, cannot remove self)
(define-public (remove-admin (admin principal))
  (let ((caller tx-sender))
    (if (and (is-initialized) (is-admin caller) (not (is-eq caller admin)))
        (begin
          (map-delete token-admins admin)
          (ok true))
        ERR-NOT-ADMIN)))

;; Freeze/unfreeze the contract (admin-only)
(define-public (set-contract-frozen (frozen bool))
  (let ((caller tx-sender))
    (if (and (is-initialized) (is-admin caller))
        (begin
          (var-set contract-frozen frozen)
          (ok true))
        ERR-NOT-ADMIN)))

;; Lock/unlock specific account (admin-only)
(define-public (set-account-lock (account principal) (locked bool))
  (let ((caller tx-sender))
    (if (and (is-initialized) (is-admin caller))
        (begin
          (map-set account-locks account locked)
          (ok true))
        ERR-NOT-ADMIN)))

;; Mint tokens to a specific account (admin-only)
(define-public (mint-tokens (recipient principal) (amount uint))
  (let ((caller tx-sender))
    (if (and (is-initialized) (not (is-frozen)))
        (if (is-admin caller)
            (if (> amount u0)
                (if (not (is-account-locked recipient))
                    (mint-tokens-internal recipient amount)
                    ERR-TOKEN-LOCKED)
                ERR-ZERO-AMOUNT)
            ERR-NOT-ADMIN)
        ERR-TOKEN-FROZEN)))

;; Mint tokens based on contribution percentage (admin-only)
(define-public (mint-tokens-by-percentage (recipient principal) (percentage uint))
  (let ((caller tx-sender)
        (amount (/ (* MAX-SUPPLY percentage) u10000)))
    (if (and (is-initialized) (not (is-frozen)))
        (if (is-admin caller)
            (if (and (> percentage u0) (<= percentage u10000))
                (if (not (is-account-locked recipient))
                    (mint-tokens-internal recipient amount)
                    ERR-TOKEN-LOCKED)
                ERR-INVALID-PERCENTAGE)
            ERR-NOT-ADMIN)
        ERR-TOKEN-FROZEN)))

;; Burn tokens from a specific account (admin-only or self)
(define-public (burn-tokens (account principal) (amount uint))
  (let ((caller tx-sender))
    (if (and (is-initialized) (not (is-frozen)))
        (if (or (is-admin caller) (is-eq caller account))
            (if (> amount u0)
                (if (not (is-account-locked account))
                    (burn-tokens-internal account amount)
                    ERR-TOKEN-LOCKED)
                ERR-ZERO-AMOUNT)
            ERR-NOT-AUTHORIZED)
        ERR-TOKEN-FROZEN)))

;; Burn all tokens for a specific account (admin-only)
(define-public (burn-all-tokens (account principal))
  (let ((caller tx-sender)
        (balance (get-balance account)))
    (if (and (is-initialized) (not (is-frozen)))
        (if (is-admin caller)
            (if (> balance u0)
                (if (not (is-account-locked account))
                    (burn-tokens-internal account balance)
                    ERR-TOKEN-LOCKED)
                ERR-ZERO-AMOUNT)
            ERR-NOT-ADMIN)
        ERR-TOKEN-FROZEN)))

;; Transfer tokens - DISABLED (non-transferable tokens)
(define-public (transfer (amount uint) (sender principal) (recipient principal) (memo (optional (buff 34))))
  ERR-TRANSFER-DISABLED)

;; Batch mint tokens to multiple recipients (admin-only)
(define-public (batch-mint-tokens (recipients (list 10 {recipient: principal, amount: uint})))
  (let ((caller tx-sender))
    (if (and (is-initialized) (not (is-frozen)))
        (if (is-admin caller)
            (begin
              (try! (fold batch-mint-helper recipients (ok true)))
              (ok true))
            ERR-NOT-ADMIN)
        ERR-TOKEN-FROZEN)))

;; Helper function for batch minting
(define-private (batch-mint-helper (entry {recipient: principal, amount: uint}) (prev-result (response bool uint)))
  (match prev-result
    success (mint-tokens-internal (get recipient entry) (get amount entry))
    error (err error)))

;; =========================================
;; Read-only Functions
;; =========================================

;; Get token name
(define-read-only (get-name)
  (ok TOKEN-NAME))

;; Get token symbol
(define-read-only (get-symbol)
  (ok TOKEN-SYMBOL))

;; Get token decimals
(define-read-only (get-decimals)
  (ok TOKEN-DECIMALS))

;; Get current total supply
(define-read-only (get-total-supply)
  (ok (var-get total-supply)))

;; Get token URI (not applicable for fungible tokens)
(define-read-only (get-token-uri)
  (ok none))

;; Get balance of a specific account
(define-read-only (get-balance (account principal))
  (default-to u0 (map-get? token-balances account)))

;; Check if account is a token admin
(define-read-only (is-token-admin (account principal))
  (is-admin account))

;; Check if contract is initialized
(define-read-only (get-initialized-status)
  (is-initialized))

;; Check if contract is frozen
(define-read-only (get-frozen-status)
  (is-frozen))

;; Check if account is locked
(define-read-only (is-locked (account principal))
  (is-account-locked account))

;; Get total number of active holders
(define-read-only (get-holder-count)
  (var-get holder-count))

;; Get maximum supply
(define-read-only (get-max-supply)
  MAX-SUPPLY)

;; Get total tokens burned
(define-read-only (get-total-burned)
  (var-get total-burned))

;; Get total tokens minted
(define-read-only (get-total-minted)
  (var-get total-minted))

;; Get last mint timestamp
(define-read-only (get-last-mint-time)
  (var-get last-mint-time))

;; Get last burn timestamp
(define-read-only (get-last-burn-time)
  (var-get last-burn-time))

;; Check if account is an active holder
(define-read-only (is-active-holder (account principal))
  (default-to false (map-get? active-holders account)))

;; Get account's ownership percentage (multiplied by 10000)
(define-read-only (get-ownership-percentage (account principal))
  (let ((balance (get-balance account))
        (supply (var-get total-supply)))
    (if (> supply u0)
        (/ (* balance u10000) supply)
        u0)))

;; Get mint history entry
(define-read-only (get-mint-event (event-id uint))
  (map-get? mint-history event-id))

;; Get burn history entry
(define-read-only (get-burn-event (event-id uint))
  (map-get? burn-history event-id))

;; Get total mint events
(define-read-only (get-mint-counter)
  (var-get mint-counter))

;; Get total burn events
(define-read-only (get-burn-counter)
  (var-get burn-counter))

;; Get contract statistics
(define-read-only (get-contract-stats)
  {
    total-supply: (var-get total-supply),
    max-supply: MAX-SUPPLY,
    holder-count: (var-get holder-count),
    total-minted: (var-get total-minted),
    total-burned: (var-get total-burned),
    is-frozen: (is-frozen),
    is-initialized: (is-initialized)
  })

