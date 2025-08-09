;; VaultBridge: Advanced cross-chain Bitcoin custody and liquidity management
;; Author: VaultBridge Protocol Team
;; Purpose: Secure, efficient sBTC operations with enhanced user experience and institutional features

;; ========================================
;; CONSTANTS AND ERROR DEFINITIONS
;; ========================================

(define-constant CONTRACT-OWNER tx-sender)
(define-constant MAX-CUSTODY-ADDRESSES u25)
(define-constant BASIS-POINTS-DENOMINATOR u10000)
(define-constant MINIMUM-CUSTODY-THRESHOLD u50000) ;; 0.0005 BTC minimum
(define-constant MAXIMUM-CUSTODY-AMOUNT u10000000000) ;; 100 BTC maximum per operation
(define-constant REQUEST-TIMEOUT-BLOCKS u1008) ;; ~1 week timeout
(define-constant PROTOCOL-VERSION u1)

;; Error code definitions with descriptive naming
(define-constant ERR-UNAUTHORIZED-ACCESS (err u1001))
(define-constant ERR-INVALID-CUSTODY-AMOUNT (err u1002))
(define-constant ERR-INSUFFICIENT-VAULT-BALANCE (err u1003))
(define-constant ERR-CUSTODY-REQUEST-EXISTS (err u1004))
(define-constant ERR-NO-ACTIVE-CUSTODY-REQUEST (err u1005))
(define-constant ERR-CUSTODY-DEPOSIT-FAILURE (err u1006))
(define-constant ERR-CUSTODY-WITHDRAWAL-FAILURE (err u1007))
(define-constant ERR-MALFORMED-BTC-ADDRESS (err u1008))
(define-constant ERR-INVALID-REQUEST-IDENTIFIER (err u1009))
(define-constant ERR-CONTRACT-PAUSED (err u1010))
(define-constant ERR-REQUEST-EXPIRED (err u1011))
(define-constant ERR-ADDRESS-LIMIT-EXCEEDED (err u1012))
(define-constant ERR-OPERATION-COOLDOWN (err u1013))
(define-constant ERR-INVALID-SIGNATURE (err u1014))
(define-constant ERR-SLIPPAGE-EXCEEDED (err u1015))

;; ========================================
;; DATA STORAGE STRUCTURES
;; ========================================

;; Vault balance tracking with enhanced metadata
(define-map vault-balances 
  { account: principal } 
  { 
    sbtc-holdings: uint,
    locked-amount: uint,
    last-operation-block: uint,
    total-fees-paid: uint
  }
)

;; Enhanced custody deposit tracking
(define-map custody-deposit-registry
  { account: principal, operation-id: (buff 32) }
  { 
    custody-amount: uint,
    destination-address: (buff 34),
    operation-status: (string-ascii 20),
    initiated-block: uint,
    completion-block: uint,
    fee-amount: uint,
    priority-level: uint
  }
)

;; Enhanced custody withdrawal tracking
(define-map custody-withdrawal-registry
  { account: principal, operation-id: (buff 32) }
  { 
    custody-amount: uint,
    destination-address: (buff 34),
    operation-status: (string-ascii 20),
    initiated-block: uint,
    completion-block: uint,
    fee-amount: uint,
    signature-hash: (buff 32)
  }
)

;; Comprehensive user account profiles
(define-map account-profiles
  { account: principal }
  {
    registered-addresses: (list 25 (buff 34)),
    total-custodied: uint,
    total-released: uint,
    last-activity-block: uint,
    account-tier: uint,
    reputation-score: uint,
    kyc-status: bool
  }
)

;; Protocol statistics and metrics
(define-map protocol-metrics
  { metric-key: (string-ascii 20) }
  { metric-value: uint }
)

;; ========================================
;; CONFIGURATION VARIABLES
;; ========================================

(define-data-var protocol-administrator principal CONTRACT-OWNER)
(define-data-var sbtc-token-address principal 'SP000000000000000000002Q6VF78.sbtc)
(define-data-var custody-fee-rate uint u10) ;; 0.1% in basis points
(define-data-var premium-fee-rate uint u5) ;; 0.05% for premium users
(define-data-var minimum-custody-amount uint MINIMUM-CUSTODY-THRESHOLD)
(define-data-var protocol-operational-status bool true)
(define-data-var operation-sequence-counter uint u0)
(define-data-var total-protocol-fees uint u0)
(define-data-var emergency-pause-status bool false)
(define-data-var max-daily-volume uint u100000000000) ;; 1000 BTC daily limit

;; ========================================
;; VALIDATION FUNCTIONS
;; ========================================

;; Private helper function for safe minimum calculation
(define-private (safe-min (a uint) (b uint))
  (if (< a b) a b)
)

;; Enhanced Bitcoin address validation with multiple format support
(define-private (validate-btc-address-format (address (buff 34)))
  (let 
    (
      (address-length (len address))
      (first-character (unwrap-panic (element-at address u0)))
      (second-character (if (> address-length u1) (unwrap-panic (element-at address u1)) 0x00))
    )
    (and 
      ;; Length validation
      (>= address-length u26)
      (<= address-length u34)
      ;; Format validation for different address types
      (or 
        ;; Legacy P2PKH (starts with '1')
        (is-eq first-character 0x31)
        ;; P2SH (starts with '3')
        (is-eq first-character 0x33)
        ;; Bech32 (starts with 'bc1')
        (and (is-eq first-character 0x62) (is-eq second-character 0x63))
        ;; Testnet addresses (starts with 'm', 'n', or 'tb1')
        (is-eq first-character 0x6d)
        (is-eq first-character 0x6e)
        (and (is-eq first-character 0x74) (is-eq second-character 0x62))
      )
      ;; Additional validation: ensure not all zeros
      (not (is-eq address 0x000000000000000000000000000000000000000000000000000000000000000000))
    )
  )
)

;; Validate operation request identifier
(define-private (validate-operation-id (operation-id (buff 32)))
  (and 
    (is-eq (len operation-id) u32)
    (not (is-eq operation-id 0x0000000000000000000000000000000000000000000000000000000000000000))
  )
)

;; Check if user has operation cooldown
(define-private (check-operation-cooldown (account principal))
  (let 
    (
      (user-balance-data (default-to 
        { sbtc-holdings: u0, locked-amount: u0, last-operation-block: u0, total-fees-paid: u0 } 
        (map-get? vault-balances { account: account })
      ))
      (last-block (get last-operation-block user-balance-data))
      (cooldown-period u6) ;; 6 blocks cooldown (~60 minutes)
    )
    (>= (- block-height last-block) cooldown-period)
  )
)

;; ========================================
;; UTILITY FUNCTIONS
;; ========================================

;; Generate cryptographically secure operation identifier
(define-private (generate-operation-identifier)
  (let 
    (
      (current-sequence (var-get operation-sequence-counter))
      (updated-sequence (+ current-sequence u1))
    )
    (var-set operation-sequence-counter updated-sequence)
    (sha256 (concat 
      (concat
        (unwrap-panic (to-consensus-buff? block-height)) 
        (unwrap-panic (to-consensus-buff? current-sequence))
      )
      (unwrap-panic (to-consensus-buff? tx-sender))
    ))
  )
)

;; Calculate dynamic fees based on user tier and amount
(define-private (calculate-custody-fee (amount uint) (account principal))
  (let 
    (
      (user-profile (map-get? account-profiles { account: account }))
      (base-fee-rate (var-get custody-fee-rate))
      (premium-rate (var-get premium-fee-rate))
      (account-tier (match user-profile
        profile (get account-tier profile)
        u0
      ))
      (applicable-rate (if (>= account-tier u2) premium-rate base-fee-rate))
    )
    (/ (* amount applicable-rate) BASIS-POINTS-DENOMINATOR)
  )
)

;; Update protocol metrics
(define-private (update-protocol-metric (key (string-ascii 20)) (value uint))
  (map-set protocol-metrics { metric-key: key } { metric-value: value })
)

;; ========================================
;; CORE CUSTODY FUNCTIONS
;; ========================================

;; Initiate sBTC custody deposit with enhanced validation
(define-public (initiate-custody-deposit (amount uint) (btc-destination (buff 34)))
  (let
    (
      (account tx-sender)
      (operation-id (generate-operation-identifier))
      (current-block block-height)
      (calculated-fee (calculate-custody-fee amount account))
      (net-amount (- amount calculated-fee))
    )
    ;; Comprehensive validation checks
    (asserts! (var-get protocol-operational-status) ERR-CONTRACT-PAUSED)
    (asserts! (not (var-get emergency-pause-status)) ERR-CONTRACT-PAUSED)
    (asserts! (>= amount (var-get minimum-custody-amount)) ERR-INVALID-CUSTODY-AMOUNT)
    (asserts! (<= amount MAXIMUM-CUSTODY-AMOUNT) ERR-INVALID-CUSTODY-AMOUNT)
    (asserts! (validate-btc-address-format btc-destination) ERR-MALFORMED-BTC-ADDRESS)
    (asserts! (check-operation-cooldown account) ERR-OPERATION-COOLDOWN)
    
    ;; Verify no pending deposit exists
    (asserts! 
      (is-none (map-get? custody-deposit-registry { account: account, operation-id: operation-id }))
      ERR-CUSTODY-REQUEST-EXISTS
    )
    
    ;; Validate address limit
    (let 
      (
        (current-addresses (match (map-get? account-profiles { account: account })
          profile (get registered-addresses profile)
          (list)
        ))
      )
      (asserts! 
        (< (len current-addresses) MAX-CUSTODY-ADDRESSES) 
        ERR-ADDRESS-LIMIT-EXCEEDED
      )
    )
    
    ;; Register custody deposit request
    (map-set custody-deposit-registry
      { account: account, operation-id: operation-id }
      {
        custody-amount: amount,
        destination-address: btc-destination,
        operation-status: "pending",
        initiated-block: current-block,
        completion-block: u0,
        fee-amount: calculated-fee,
        priority-level: u1
      }
    )
    
    ;; Update or create account profile
    (match (map-get? account-profiles { account: account })
      existing-profile
      (map-set account-profiles
        { account: account }
        {
          registered-addresses: (unwrap! 
            (as-max-len? 
              (if (is-none (index-of (get registered-addresses existing-profile) btc-destination))
                (append (get registered-addresses existing-profile) btc-destination)
                (get registered-addresses existing-profile)
              ) 
              u25
            ) 
            ERR-ADDRESS-LIMIT-EXCEEDED
          ),
          total-custodied: (+ (get total-custodied existing-profile) amount),
          total-released: (get total-released existing-profile),
          last-activity-block: current-block,
          account-tier: (get account-tier existing-profile),
          reputation-score: (if (< (get reputation-score existing-profile) u99) 
                            (+ (get reputation-score existing-profile) u1) 
                            u100),
          kyc-status: (get kyc-status existing-profile)
        }
      )
      (map-set account-profiles
        { account: account }
        {
          registered-addresses: (list btc-destination),
          total-custodied: amount,
          total-released: u0,
          last-activity-block: current-block,
          account-tier: u1,
          reputation-score: u1,
          kyc-status: false
        }
      )
    )
    
    ;; Update vault balance tracking
    (let 
      (
        (current-vault-data (default-to 
          { sbtc-holdings: u0, locked-amount: u0, last-operation-block: u0, total-fees-paid: u0 }
          (map-get? vault-balances { account: account })
        ))
      )
      (map-set vault-balances
        { account: account }
        {
          sbtc-holdings: (get sbtc-holdings current-vault-data),
          locked-amount: (+ (get locked-amount current-vault-data) amount),
          last-operation-block: current-block,
          total-fees-paid: (+ (get total-fees-paid current-vault-data) calculated-fee)
        }
      )
    )
    
    ;; Update protocol metrics
    (update-protocol-metric "total-deposits" 
      (+ amount (default-to u0 (get metric-value (map-get? protocol-metrics { metric-key: "total-deposits" })))))
    
    (ok operation-id)
  )
)

;; Complete custody deposit with verification
(define-public (finalize-custody-deposit (account principal) (operation-id (buff 32)))
  (let
    (
      (validated-operation-id 
        (unwrap! 
          (if (validate-operation-id operation-id)
            (some operation-id)
            none
          )
          ERR-INVALID-REQUEST-IDENTIFIER
        )
      )
      (custody-request (unwrap! 
        (map-get? custody-deposit-registry { account: account, operation-id: validated-operation-id }) 
        ERR-NO-ACTIVE-CUSTODY-REQUEST
      ))
      (current-vault-data (default-to 
        { sbtc-holdings: u0, locked-amount: u0, last-operation-block: u0, total-fees-paid: u0 } 
        (map-get? vault-balances { account: account })
      ))
      (custody-amount (get custody-amount custody-request))
      (fee-amount (get fee-amount custody-request))
      (net-custody-amount (- custody-amount fee-amount))
      (updated-holdings (+ (get sbtc-holdings current-vault-data) net-custody-amount))
      (updated-locked (- (get locked-amount current-vault-data) custody-amount))
    )
    ;; Authorization check
    (asserts! 
      (or (is-eq tx-sender (var-get protocol-administrator)) (is-eq tx-sender account)) 
      ERR-UNAUTHORIZED-ACCESS
    )
    ;; Status and timeout validation
    (asserts! (is-eq (get operation-status custody-request) "pending") ERR-INVALID-CUSTODY-AMOUNT)
    (asserts! 
      (<= (- block-height (get initiated-block custody-request)) REQUEST-TIMEOUT-BLOCKS)
      ERR-REQUEST-EXPIRED
    )
    
    ;; Update custody request to completed status
    (map-set custody-deposit-registry
      { account: account, operation-id: validated-operation-id }
      (merge custody-request { 
        operation-status: "completed",
        completion-block: block-height
      })
    )
    
    ;; Update vault balances
    (map-set vault-balances
      { account: account }
      {
        sbtc-holdings: updated-holdings,
        locked-amount: updated-locked,
        last-operation-block: block-height,
        total-fees-paid: (get total-fees-paid current-vault-data)
      }
    )
    
    ;; Update protocol fee accumulation
    (var-set total-protocol-fees (+ (var-get total-protocol-fees) fee-amount))
    
    ;; Update successful operations metric
    (update-protocol-metric "successful-deposits" 
      (+ u1 (default-to u0 (get metric-value (map-get? protocol-metrics { metric-key: "successful-deposits" })))))
    
    (ok true)
  )
)

;; Initiate sBTC custody withdrawal
(define-public (initiate-custody-withdrawal 
  (amount uint) 
  (btc-destination (buff 34))
  (signature-hash (buff 32))
)
  (let
    (
      (account tx-sender)
      (operation-id (generate-operation-identifier))
      (current-block block-height)
      (calculated-fee (calculate-custody-fee amount account))
      (total-amount-needed (+ amount calculated-fee))
      (current-vault-data (default-to 
        { sbtc-holdings: u0, locked-amount: u0, last-operation-block: u0, total-fees-paid: u0 } 
        (map-get? vault-balances { account: account })
      ))
      (available-balance (get sbtc-holdings current-vault-data))
    )
    ;; Comprehensive validation
    (asserts! (var-get protocol-operational-status) ERR-CONTRACT-PAUSED)
    (asserts! (not (var-get emergency-pause-status)) ERR-CONTRACT-PAUSED)
    (asserts! (>= amount (var-get minimum-custody-amount)) ERR-INVALID-CUSTODY-AMOUNT)
    (asserts! (<= amount MAXIMUM-CUSTODY-AMOUNT) ERR-INVALID-CUSTODY-AMOUNT)
    (asserts! (>= available-balance total-amount-needed) ERR-INSUFFICIENT-VAULT-BALANCE)
    (asserts! (validate-btc-address-format btc-destination) ERR-MALFORMED-BTC-ADDRESS)
    (asserts! (check-operation-cooldown account) ERR-OPERATION-COOLDOWN)
    (asserts! (validate-operation-id signature-hash) ERR-INVALID-SIGNATURE)
    
    ;; Register withdrawal request
    (map-set custody-withdrawal-registry
      { account: account, operation-id: operation-id }
      {
        custody-amount: amount,
        destination-address: btc-destination,
        operation-status: "pending",
        initiated-block: current-block,
        completion-block: u0,
        fee-amount: calculated-fee,
        signature-hash: signature-hash
      }
    )
    
    ;; Lock the withdrawal amount
    (map-set vault-balances
      { account: account }
      {
        sbtc-holdings: (- available-balance total-amount-needed),
        locked-amount: (+ (get locked-amount current-vault-data) total-amount-needed),
        last-operation-block: current-block,
        total-fees-paid: (get total-fees-paid current-vault-data)
      }
    )
    
    ;; Update protocol metrics
    (update-protocol-metric "total-withdrawals" 
      (+ amount (default-to u0 (get metric-value (map-get? protocol-metrics { metric-key: "total-withdrawals" })))))
    
    (ok operation-id)
  )
)
