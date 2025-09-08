;; data-credits
;; Fungible token representing mobile data allowances in a decentralized sharing marketplace
;; Enables tokenization of mobile data and peer-to-peer data trading

;; Token definition
(define-fungible-token data-credits)

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-not-token-owner (err u101))
(define-constant err-insufficient-balance (err u102))
(define-constant err-invalid-recipient (err u103))
(define-constant err-invalid-amount (err u104))
(define-constant err-not-authorized (err u105))
(define-constant err-provider-not-found (err u106))
(define-constant err-already-exists (err u107))
(define-constant err-plan-expired (err u108))
(define-constant err-insufficient-data (err u109))
(define-constant err-market-closed (err u110))

(define-constant token-name "Data Credits")
(define-constant token-symbol "DATA")
(define-constant token-decimals u6)
(define-constant max-supply u1000000000000) ;; 1 million DATA tokens
(define-constant min-data-amount u1048576) ;; 1 MB minimum
(define-constant base-exchange-rate u1000) ;; 1 MB = 1000 microDATA
(define-constant platform-fee-rate u250) ;; 2.5% platform fee
(define-constant quality-bonus-threshold u95) ;; 95% quality for bonus

;; Data Variables
(define-data-var total-supply uint u0)
(define-data-var token-uri (optional (string-utf8 256)) none)
(define-data-var next-provider-id uint u1)
(define-data-var next-plan-id uint u1)
(define-data-var marketplace-active bool true)
(define-data-var total-data-shared uint u0)
(define-data-var platform-treasury uint u0)

;; Data Maps
(define-map token-balances principal uint)

(define-map data-providers
    { provider: principal }
    {
        provider-id: uint,
        name: (string-ascii 100),
        carrier: (string-ascii 50),
        total-data-shared: uint,
        total-earnings: uint,
        reputation-score: uint,
        active-plans: uint,
        registration-time: uint,
        verified: bool,
        quality-score: uint
    }
)

(define-map data-plans
    { plan-id: uint }
    {
        provider: principal,
        plan-name: (string-ascii 100),
        data-amount: uint, ;; in bytes
        price-per-mb: uint,
        validity-period: uint, ;; in blocks
        created-at: uint,
        expires-at: uint,
        data-remaining: uint,
        active: bool,
        quality-tier: uint,
        speed-tier: (string-ascii 20)
    }
)

(define-map marketplace-orders
    { order-id: uint }
    {
        buyer: principal,
        seller: principal,
        plan-id: uint,
        data-amount: uint,
        agreed-price: uint,
        order-time: uint,
        settlement-time: (optional uint),
        status: (string-ascii 20),
        quality-rating: (optional uint)
    }
)

(define-map user-data-balances
    { user: principal }
    {
        available-data: uint,
        consumed-data: uint,
        shared-data: uint,
        earned-credits: uint,
        last-activity: uint,
        plan-subscriptions: uint
    }
)

(define-map data-sharing-sessions
    { session-id: uint }
    {
        provider: principal,
        consumer: principal,
        plan-id: uint,
        data-allocated: uint,
        data-used: uint,
        session-start: uint,
        session-end: (optional uint),
        active: bool,
        quality-metrics: uint
    }
)

(define-map carrier-partnerships
    { carrier: (string-ascii 50) }
    {
        partner-name: (string-ascii 100),
        active: bool,
        api-endpoint: (string-ascii 200),
        commission-rate: uint,
        verified-providers: uint,
        total-volume: uint
    }
)

(define-map price-tiers
    { tier-id: uint }
    {
        tier-name: (string-ascii 50),
        min-data-amount: uint,
        max-data-amount: uint,
        base-price: uint,
        quality-multiplier: uint,
        speed-multiplier: uint
    }
)

;; Private Functions

(define-private (get-balance-uint (account principal))
    (default-to u0 (map-get? token-balances account))
)

(define-private (set-balance (account principal) (amount uint))
    (map-set token-balances account amount)
)

(define-private (calculate-data-value (data-amount uint) (quality-score uint))
    (let (
        (base-value (* data-amount base-exchange-rate))
        (quality-bonus (if (>= quality-score quality-bonus-threshold) u110 u100))
    )
        (/ (* base-value quality-bonus) u100)
    )
)

(define-private (is-verified-provider (provider principal))
    (match (map-get? data-providers { provider: provider })
        provider-info (get verified provider-info)
        false
    )
)

(define-private (calculate-platform-fee (amount uint))
    (/ (* amount platform-fee-rate) u10000)
)

(define-private (update-provider-reputation (provider principal) (quality-rating uint))
    (let (
        (provider-data (unwrap! (map-get? data-providers { provider: provider }) false))
        (current-reputation (get reputation-score provider-data))
        (new-reputation (/ (+ current-reputation quality-rating) u2))
    )
        (map-set data-providers
            { provider: provider }
            (merge provider-data { 
                reputation-score: new-reputation,
                quality-score: quality-rating
            })
        )
        true
    )
)

(define-private (validate-data-plan (plan-id uint))
    (match (map-get? data-plans { plan-id: plan-id })
        plan-data (and
            (get active plan-data)
            (> (get expires-at plan-data) block-height)
            (> (get data-remaining plan-data) u0)
        )
        false
    )
)

(define-private (convert-mb-to-bytes (mb-amount uint))
    (* mb-amount u1048576) ;; 1 MB = 1,048,576 bytes
)

(define-private (convert-bytes-to-mb (byte-amount uint))
    (/ byte-amount u1048576)
)

;; SIP-010 Compatible Functions

(define-public (transfer (amount uint) (from principal) (to principal) (memo (optional (buff 34))))
    (begin
        (asserts! (or (is-eq tx-sender from) (is-eq contract-caller from)) err-not-token-owner)
        (asserts! (> amount u0) err-invalid-amount)
        (asserts! (not (is-eq from to)) err-invalid-recipient)
        (asserts! (>= (get-balance-uint from) amount) err-insufficient-balance)
        
        (set-balance from (- (get-balance-uint from) amount))
        (set-balance to (+ (get-balance-uint to) amount))
        
        (print {
            type: "data-credit-transfer",
            from: from,
            to: to,
            amount: amount,
            memo: memo
        })
        (ok true)
    )
)

(define-read-only (get-name)
    (ok token-name)
)

(define-read-only (get-symbol)
    (ok token-symbol)
)

(define-read-only (get-decimals)
    (ok token-decimals)
)

(define-read-only (get-balance (account principal))
    (ok (get-balance-uint account))
)

(define-read-only (get-total-supply)
    (ok (var-get total-supply))
)

(define-read-only (get-token-uri)
    (ok (var-get token-uri))
)

;; Extended Functionality

(define-public (register-data-provider
    (name (string-ascii 100))
    (carrier (string-ascii 50))
)
    (let (
        (provider-id (var-get next-provider-id))
    )
        (asserts! (is-none (map-get? data-providers { provider: tx-sender })) err-already-exists)
        
        (map-set data-providers
            { provider: tx-sender }
            {
                provider-id: provider-id,
                name: name,
                carrier: carrier,
                total-data-shared: u0,
                total-earnings: u0,
                reputation-score: u100,
                active-plans: u0,
                registration-time: block-height,
                verified: false,
                quality-score: u100
            }
        )
        
        (var-set next-provider-id (+ provider-id u1))
        
        (print {
            type: "provider-registered",
            provider: tx-sender,
            provider-id: provider-id,
            name: name,
            carrier: carrier
        })
        (ok provider-id)
    )
)

(define-public (tokenize-data
    (plan-name (string-ascii 100))
    (data-amount-mb uint)
    (price-per-mb uint)
    (validity-blocks uint)
    (quality-tier uint)
    (speed-tier (string-ascii 20))
)
    (let (
        (plan-id (var-get next-plan-id))
        (data-bytes (convert-mb-to-bytes data-amount-mb))
        (provider-data (unwrap! (map-get? data-providers { provider: tx-sender }) err-provider-not-found))
    )
        (asserts! (get verified provider-data) err-not-authorized)
        (asserts! (>= data-bytes min-data-amount) err-invalid-amount)
        (asserts! (> validity-blocks u144) err-invalid-amount) ;; At least 1 day
        (asserts! (<= quality-tier u100) err-invalid-amount)
        
        (map-set data-plans
            { plan-id: plan-id }
            {
                provider: tx-sender,
                plan-name: plan-name,
                data-amount: data-bytes,
                price-per-mb: price-per-mb,
                validity-period: validity-blocks,
                created-at: block-height,
                expires-at: (+ block-height validity-blocks),
                data-remaining: data-bytes,
                active: true,
                quality-tier: quality-tier,
                speed-tier: speed-tier
            }
        )
        
        ;; Mint data credits to provider
        (let (
            (credit-amount (calculate-data-value data-bytes quality-tier))
            (new-supply (+ (var-get total-supply) credit-amount))
        )
            (asserts! (<= new-supply max-supply) err-invalid-amount)
            (set-balance tx-sender (+ (get-balance-uint tx-sender) credit-amount))
            (var-set total-supply new-supply)
        )
        
        ;; Update provider stats
        (map-set data-providers
            { provider: tx-sender }
            (merge provider-data {
                active-plans: (+ (get active-plans provider-data) u1)
            })
        )
        
        (var-set next-plan-id (+ plan-id u1))
        
        (print {
            type: "data-tokenized",
            provider: tx-sender,
            plan-id: plan-id,
            data-amount: data-bytes,
            credit-amount: (calculate-data-value data-bytes quality-tier)
        })
        (ok plan-id)
    )
)

(define-public (purchase-data
    (plan-id uint)
    (data-amount-mb uint)
)
    (let (
        (plan-data (unwrap! (map-get? data-plans { plan-id: plan-id }) err-provider-not-found))
        (data-bytes (convert-mb-to-bytes data-amount-mb))
        (total-cost (* data-amount-mb (get price-per-mb plan-data)))
        (platform-fee (calculate-platform-fee total-cost))
        (provider-payment (- total-cost platform-fee))
        (provider (get provider plan-data))
    )
        (asserts! (var-get marketplace-active) err-market-closed)
        (asserts! (validate-data-plan plan-id) err-plan-expired)
        (asserts! (>= (get data-remaining plan-data) data-bytes) err-insufficient-data)
        (asserts! (>= (get-balance-uint tx-sender) total-cost) err-insufficient-balance)
        
        ;; Transfer payment
        (try! (transfer provider-payment tx-sender provider none))
        (try! (transfer platform-fee tx-sender contract-owner none))
        
        ;; Update plan data remaining
        (map-set data-plans
            { plan-id: plan-id }
            (merge plan-data {
                data-remaining: (- (get data-remaining plan-data) data-bytes)
            })
        )
        
        ;; Update user data balance
        (let (
            (current-balance (default-to 
                { available-data: u0, consumed-data: u0, shared-data: u0, earned-credits: u0, last-activity: u0, plan-subscriptions: u0 }
                (map-get? user-data-balances { user: tx-sender })
            ))
        )
            (map-set user-data-balances
                { user: tx-sender }
                (merge current-balance {
                    available-data: (+ (get available-data current-balance) data-bytes),
                    last-activity: block-height,
                    plan-subscriptions: (+ (get plan-subscriptions current-balance) u1)
                })
            )
        )
        
        ;; Update provider earnings
        (let (
            (provider-data (unwrap! (map-get? data-providers { provider: provider }) err-provider-not-found))
        )
            (map-set data-providers
                { provider: provider }
                (merge provider-data {
                    total-earnings: (+ (get total-earnings provider-data) provider-payment),
                    total-data-shared: (+ (get total-data-shared provider-data) data-bytes)
                })
            )
        )
        
        ;; Update global stats
        (var-set total-data-shared (+ (var-get total-data-shared) data-bytes))
        (var-set platform-treasury (+ (var-get platform-treasury) platform-fee))
        
        (print {
            type: "data-purchased",
            buyer: tx-sender,
            provider: provider,
            plan-id: plan-id,
            data-amount: data-bytes,
            total-cost: total-cost
        })
        (ok data-bytes)
    )
)

(define-public (verify-provider (provider principal))
    (let (
        (provider-data (unwrap! (map-get? data-providers { provider: provider }) err-provider-not-found))
    )
        (asserts! (is-eq tx-sender contract-owner) err-owner-only)
        
        (map-set data-providers
            { provider: provider }
            (merge provider-data { verified: true })
        )
        
        (print {
            type: "provider-verified",
            provider: provider
        })
        (ok true)
    )
)

(define-public (rate-provider (provider principal) (rating uint))
    (begin
        (asserts! (<= rating u100) err-invalid-amount)
        (asserts! (>= rating u1) err-invalid-amount)
        
        (update-provider-reputation provider rating)
        
        (print {
            type: "provider-rated",
            provider: provider,
            rating: rating,
            rater: tx-sender
        })
        (ok true)
    )
)

(define-public (register-carrier
    (carrier (string-ascii 50))
    (partner-name (string-ascii 100))
    (api-endpoint (string-ascii 200))
    (commission-rate uint)
)
    (begin
        (asserts! (is-eq tx-sender contract-owner) err-owner-only)
        (asserts! (<= commission-rate u1000) err-invalid-amount) ;; Max 10% commission
        
        (map-set carrier-partnerships
            { carrier: carrier }
            {
                partner-name: partner-name,
                active: true,
                api-endpoint: api-endpoint,
                commission-rate: commission-rate,
                verified-providers: u0,
                total-volume: u0
            }
        )
        (ok true)
    )
)

(define-public (toggle-marketplace)
    (begin
        (asserts! (is-eq tx-sender contract-owner) err-owner-only)
        (var-set marketplace-active (not (var-get marketplace-active)))
        (ok (var-get marketplace-active))
    )
)

(define-public (set-token-uri (new-uri (optional (string-utf8 256))))
    (begin
        (asserts! (is-eq tx-sender contract-owner) err-owner-only)
        (var-set token-uri new-uri)
        (ok true)
    )
)

;; Read-only Functions

(define-read-only (get-provider-info (provider principal))
    (map-get? data-providers { provider: provider })
)

(define-read-only (get-data-plan (plan-id uint))
    (map-get? data-plans { plan-id: plan-id })
)

(define-read-only (get-user-data-balance (user principal))
    (map-get? user-data-balances { user: user })
)

(define-read-only (get-marketplace-order (order-id uint))
    (map-get? marketplace-orders { order-id: order-id })
)

(define-read-only (get-carrier-info (carrier (string-ascii 50)))
    (map-get? carrier-partnerships { carrier: carrier })
)

(define-read-only (get-marketplace-stats)
    {
        total-supply: (var-get total-supply),
        total-data-shared: (var-get total-data-shared),
        active-providers: (- (var-get next-provider-id) u1),
        active-plans: (- (var-get next-plan-id) u1),
        marketplace-active: (var-get marketplace-active),
        platform-treasury: (var-get platform-treasury)
    }
)

(define-read-only (calculate-data-cost (data-amount-mb uint) (price-per-mb uint))
    (let (
        (base-cost (* data-amount-mb price-per-mb))
        (platform-fee (calculate-platform-fee base-cost))
    )
        {
            total-cost: base-cost,
            platform-fee: platform-fee,
            provider-payment: (- base-cost platform-fee)
        }
    )
)

(define-read-only (is-plan-valid (plan-id uint))
    (validate-data-plan plan-id)
)
