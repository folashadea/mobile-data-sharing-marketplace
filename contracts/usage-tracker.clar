;; usage-tracker
;; Real-time usage monitoring and validation system for mobile data sharing marketplace
;; Tracks data consumption, validates usage against credits, and manages billing

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-not-found (err u101))
(define-constant err-already-exists (err u102))
(define-constant err-invalid-input (err u103))
(define-constant err-unauthorized (err u104))
(define-constant err-session-expired (err u105))
(define-constant err-insufficient-data (err u106))
(define-constant err-usage-limit-exceeded (err u107))
(define-constant err-validation-failed (err u108))
(define-constant err-device-not-found (err u109))

(define-constant max-session-duration u8640) ;; 6 days in blocks
(define-constant min-usage-report-interval u10) ;; 10 blocks minimum between reports
(define-constant max-daily-usage u10737418240) ;; 10GB daily limit
(define-constant usage-validation-threshold u95) ;; 95% accuracy threshold
(define-constant session-timeout u1440) ;; 24 hours session timeout
(define-constant quality-measurement_interval u144) ;; Measure quality every ~1 day

;; Data Variables
(define-data-var next-session-id uint u1)
(define-data-var next-device-id uint u1)
(define-data-var next-usage-id uint u1)
(define-data-var total-data-consumed uint u0)
(define-data-var active-sessions uint u0)
(define-data-var validation-enabled bool true)
(define-data-var usage-reporting-fee uint u100) ;; Fee for usage reports in microSTX

;; Data Maps
(define-map usage-sessions
    { session-id: uint }
    {
        user: principal,
        device-id: uint,
        plan-id: uint,
        data-allocated: uint,
        data-consumed: uint,
        session-start: uint,
        session-end: (optional uint),
        last-usage-report: uint,
        active: bool,
        quality-score: uint,
        speed-mbps: uint,
        provider: principal
    }
)

(define-map user-devices
    { device-id: uint }
    {
        owner: principal,
        device-name: (string-ascii 100),
        device-type: (string-ascii 50),
        imei: (string-ascii 20),
        carrier: (string-ascii 50),
        registered-at: uint,
        last-active: uint,
        total-data-used: uint,
        verified: bool,
        trust-score: uint
    }
)

(define-map usage-reports
    { usage-id: uint }
    {
        session-id: uint,
        reporter: principal,
        data-used: uint,
        timestamp: uint,
        location: (string-ascii 100),
        network-quality: uint,
        speed-test-result: uint,
        validated: bool,
        validator: (optional principal)
    }
)

(define-map daily-usage-stats
    { user: principal, date: uint }
    {
        total-data-used: uint,
        sessions-count: uint,
        average-quality: uint,
        peak-speed: uint,
        total-cost: uint,
        providers-used: uint
    }
)

(define-map usage-validators
    { validator: principal }
    {
        authorized: bool,
        validations-performed: uint,
        accuracy-rate: uint,
        stake-amount: uint,
        registration-time: uint
    }
)

(define-map network-quality-metrics
    { session-id: uint, measurement-time: uint }
    {
        latency-ms: uint,
        jitter-ms: uint,
        packet-loss: uint,
        download-speed: uint,
        upload-speed: uint,
        signal-strength: uint,
        network-type: (string-ascii 20)
    }
)

(define-map fraud-detection
    { detection-id: uint }
    {
        user: principal,
        session-id: uint,
        suspicious-activity: (string-ascii 200),
        risk-score: uint,
        auto-flagged: bool,
        investigation-status: (string-ascii 50),
        resolved: bool
    }
)

(define-map usage-billing
    { billing-id: uint }
    {
        user: principal,
        session-id: uint,
        data-consumed: uint,
        base-cost: uint,
        quality-adjustments: uint,
        final-cost: uint,
        payment-status: (string-ascii 20),
        billing-timestamp: uint
    }
)

;; Private Functions

(define-private (is-authorized-validator (validator principal))
    (match (map-get? usage-validators { validator: validator })
        validator-info (get authorized validator-info)
        false
    )
)

(define-private (calculate-usage-cost (data-used uint) (quality-score uint) (base-rate uint))
    (let (
        (base-cost (* data-used base-rate))
        (quality-adjustment (if (>= quality-score usage-validation-threshold) u95 u100)) ;; 5% discount for high quality
    )
        (/ (* base-cost quality-adjustment) u100)
    )
)

(define-private (validate-usage-data (reported-usage uint) (session-data (tuple (user principal) (device-id uint) (plan-id uint) (data-allocated uint) (data-consumed uint) (session-start uint) (session-end (optional uint)) (last-usage-report uint) (active bool) (quality-score uint) (speed-mbps uint) (provider principal))))
    (let (
        (allocated-data (get data-allocated session-data))
        (current-consumed (get data-consumed session-data))
        (remaining-data (- allocated-data current-consumed))
    )
        (and
            (<= reported-usage remaining-data)
            (> reported-usage u0)
            (<= reported-usage max-daily-usage)
        )
    )
)

(define-private (calculate-quality-score (latency uint) (jitter uint) (packet-loss uint) (speed uint))
    (let (
        (latency-score (if (<= latency u50) u25 (if (<= latency u100) u20 u10)))
        (jitter-score (if (<= jitter u10) u25 (if (<= jitter u30) u15 u5)))
        (loss-score (if (is-eq packet-loss u0) u25 (if (<= packet-loss u1) u15 u5)))
        (speed-score (if (>= speed u10) u25 (if (>= speed u5) u15 u10)))
    )
        (+ latency-score jitter-score loss-score speed-score)
    )
)

(define-private (update-daily-stats (user principal) (data-used uint) (cost uint) (quality uint))
    (let (
        (current-date (/ block-height u144)) ;; Approximate daily blocks
        (current-stats (default-to 
            { total-data-used: u0, sessions-count: u0, average-quality: u0, peak-speed: u0, total-cost: u0, providers-used: u0 }
            (map-get? daily-usage-stats { user: user, date: current-date })
        ))
    )
        (map-set daily-usage-stats
            { user: user, date: current-date }
            (merge current-stats {
                total-data-used: (+ (get total-data-used current-stats) data-used),
                sessions-count: (+ (get sessions-count current-stats) u1),
                average-quality: (/ (+ (get average-quality current-stats) quality) u2),
                total-cost: (+ (get total-cost current-stats) cost)
            })
        )
        true
    )
)

(define-private (detect-suspicious-usage (session-id uint) (reported-usage uint))
    (match (map-get? usage-sessions { session-id: session-id })
        session-data (let (
            (time-since-last-report (- block-height (get last-usage-report session-data)))
            (usage-rate (if (> time-since-last-report u0) (/ reported-usage time-since-last-report) u0))
            (expected-max-rate u1048576) ;; 1MB per block max expected
        )
            (or
                (> usage-rate expected-max-rate)
                (< time-since-last-report min-usage-report-interval)
                (> reported-usage (/ (get data-allocated session-data) u2)) ;; Using >50% in single report
            )
        )
        false
    )
)

;; Public Functions

(define-public (register-device
    (device-name (string-ascii 100))
    (device-type (string-ascii 50))
    (imei (string-ascii 20))
    (carrier (string-ascii 50))
)
    (let (
        (device-id (var-get next-device-id))
    )
        (map-set user-devices
            { device-id: device-id }
            {
                owner: tx-sender,
                device-name: device-name,
                device-type: device-type,
                imei: imei,
                carrier: carrier,
                registered-at: block-height,
                last-active: block-height,
                total-data-used: u0,
                verified: false,
                trust-score: u100
            }
        )
        
        (var-set next-device-id (+ device-id u1))
        
        (print {
            type: "device-registered",
            device-id: device-id,
            owner: tx-sender,
            device-name: device-name,
            carrier: carrier
        })
        (ok device-id)
    )
)

(define-public (start-usage-session
    (device-id uint)
    (plan-id uint)
    (data-allocation uint)
    (provider principal)
)
    (let (
        (session-id (var-get next-session-id))
        (device-data (unwrap! (map-get? user-devices { device-id: device-id }) err-device-not-found))
    )
        (asserts! (is-eq tx-sender (get owner device-data)) err-unauthorized)
        (asserts! (> data-allocation u0) err-invalid-input)
        (asserts! (<= data-allocation max-daily-usage) err-usage-limit-exceeded)
        
        (map-set usage-sessions
            { session-id: session-id }
            {
                user: tx-sender,
                device-id: device-id,
                plan-id: plan-id,
                data-allocated: data-allocation,
                data-consumed: u0,
                session-start: block-height,
                session-end: none,
                last-usage-report: block-height,
                active: true,
                quality-score: u0,
                speed-mbps: u0,
                provider: provider
            }
        )
        
        ;; Update device activity
        (map-set user-devices
            { device-id: device-id }
            (merge device-data { last-active: block-height })
        )
        
        (var-set next-session-id (+ session-id u1))
        (var-set active-sessions (+ (var-get active-sessions) u1))
        
        (print {
            type: "session-started",
            session-id: session-id,
            user: tx-sender,
            device-id: device-id,
            plan-id: plan-id,
            data-allocation: data-allocation
        })
        (ok session-id)
    )
)

(define-public (report-usage
    (session-id uint)
    (data-used uint)
    (location (string-ascii 100))
    (network-quality uint)
    (speed-test-result uint)
)
    (let (
        (session-data (unwrap! (map-get? usage-sessions { session-id: session-id }) err-not-found))
        (usage-id (var-get next-usage-id))
        (is-suspicious (detect-suspicious-usage session-id data-used))
    )
        (asserts! (get active session-data) err-session-expired)
        (asserts! (is-eq tx-sender (get user session-data)) err-unauthorized)
        (asserts! (validate-usage-data data-used session-data) err-validation-failed)
        (asserts! (> (- block-height (get last-usage-report session-data)) min-usage-report-interval) err-invalid-input)
        
        ;; Create usage report
        (map-set usage-reports
            { usage-id: usage-id }
            {
                session-id: session-id,
                reporter: tx-sender,
                data-used: data-used,
                timestamp: block-height,
                location: location,
                network-quality: network-quality,
                speed-test-result: speed-test-result,
                validated: (not is-suspicious),
                validator: none
            }
        )
        
        ;; Update session data consumption
        (map-set usage-sessions
            { session-id: session-id }
            (merge session-data {
                data-consumed: (+ (get data-consumed session-data) data-used),
                last-usage-report: block-height,
                quality-score: network-quality,
                speed-mbps: speed-test-result
            })
        )
        
        ;; Update device total usage
        (let (
            (device-data (unwrap! (map-get? user-devices { device-id: (get device-id session-data) }) err-device-not-found))
        )
            (map-set user-devices
                { device-id: (get device-id session-data) }
                (merge device-data {
                    total-data-used: (+ (get total-data-used device-data) data-used),
                    last-active: block-height
                })
            )
        )
        
        ;; Update global stats
        (var-set total-data-consumed (+ (var-get total-data-consumed) data-used))
        (var-set next-usage-id (+ usage-id u1))
        
        ;; Update daily stats
        (update-daily-stats tx-sender data-used u0 network-quality)
        
        ;; Flag suspicious activity if detected
        (if is-suspicious
            (map-set fraud-detection
                { detection-id: usage-id }
                {
                    user: tx-sender,
                    session-id: session-id,
                    suspicious-activity: "Unusual usage pattern detected",
                    risk-score: u75,
                    auto-flagged: true,
                    investigation-status: "pending",
                    resolved: false
                }
            )
            true
        )
        
        (print {
            type: "usage-reported",
            session-id: session-id,
            usage-id: usage-id,
            data-used: data-used,
            quality-score: network-quality,
            suspicious: is-suspicious
        })
        (ok usage-id)
    )
)

(define-public (end-usage-session (session-id uint))
    (let (
        (session-data (unwrap! (map-get? usage-sessions { session-id: session-id }) err-not-found))
    )
        (asserts! (get active session-data) err-session-expired)
        (asserts! (is-eq tx-sender (get user session-data)) err-unauthorized)
        
        (map-set usage-sessions
            { session-id: session-id }
            (merge session-data {
                session-end: (some block-height),
                active: false
            })
        )
        
        (var-set active-sessions (- (var-get active-sessions) u1))
        
        (print {
            type: "session-ended",
            session-id: session-id,
            total-data-consumed: (get data-consumed session-data),
            session-duration: (- block-height (get session-start session-data))
        })
        (ok true)
    )
)

(define-public (validate-usage-report (usage-id uint) (validation-result bool))
    (let (
        (usage-report (unwrap! (map-get? usage-reports { usage-id: usage-id }) err-not-found))
    )
        (asserts! (is-authorized-validator tx-sender) err-unauthorized)
        (asserts! (not (get validated usage-report)) err-already-exists)
        
        (map-set usage-reports
            { usage-id: usage-id }
            (merge usage-report {
                validated: validation-result,
                validator: (some tx-sender)
            })
        )
        
        ;; Update validator stats
        (let (
            (validator-stats (default-to 
                { authorized: true, validations-performed: u0, accuracy-rate: u100, stake-amount: u0, registration-time: block-height }
                (map-get? usage-validators { validator: tx-sender })
            ))
        )
            (map-set usage-validators
                { validator: tx-sender }
                (merge validator-stats {
                    validations-performed: (+ (get validations-performed validator-stats) u1)
                })
            )
        )
        
        (print {
            type: "usage-validated",
            usage-id: usage-id,
            validator: tx-sender,
            result: validation-result
        })
        (ok true)
    )
)

(define-public (record-quality-metrics
    (session-id uint)
    (latency-ms uint)
    (jitter-ms uint)
    (packet-loss uint)
    (download-speed uint)
    (upload-speed uint)
    (signal-strength uint)
    (network-type (string-ascii 20))
)
    (let (
        (session-data (unwrap! (map-get? usage-sessions { session-id: session-id }) err-not-found))
        (quality-score (calculate-quality-score latency-ms jitter-ms packet-loss download-speed))
    )
        (asserts! (is-eq tx-sender (get user session-data)) err-unauthorized)
        (asserts! (get active session-data) err-session-expired)
        
        (map-set network-quality-metrics
            { session-id: session-id, measurement-time: block-height }
            {
                latency-ms: latency-ms,
                jitter-ms: jitter-ms,
                packet-loss: packet-loss,
                download-speed: download-speed,
                upload-speed: upload-speed,
                signal-strength: signal-strength,
                network-type: network-type
            }
        )
        
        ;; Update session quality score
        (map-set usage-sessions
            { session-id: session-id }
            (merge session-data {
                quality-score: quality-score,
                speed-mbps: download-speed
            })
        )
        
        (print {
            type: "quality-metrics-recorded",
            session-id: session-id,
            quality-score: quality-score
        })
        (ok quality-score)
    )
)

(define-public (authorize-validator (validator principal) (stake-amount uint))
    (begin
        (asserts! (is-eq tx-sender contract-owner) err-owner-only)
        
        (map-set usage-validators
            { validator: validator }
            {
                authorized: true,
                validations-performed: u0,
                accuracy-rate: u100,
                stake-amount: stake-amount,
                registration-time: block-height
            }
        )
        (ok true)
    )
)

(define-public (verify-device (device-id uint))
    (let (
        (device-data (unwrap! (map-get? user-devices { device-id: device-id }) err-device-not-found))
    )
        (asserts! (is-eq tx-sender contract-owner) err-owner-only)
        
        (map-set user-devices
            { device-id: device-id }
            (merge device-data { verified: true })
        )
        (ok true)
    )
)

;; Read-only Functions

(define-read-only (get-usage-session (session-id uint))
    (map-get? usage-sessions { session-id: session-id })
)

(define-read-only (get-device-info (device-id uint))
    (map-get? user-devices { device-id: device-id })
)

(define-read-only (get-usage-report (usage-id uint))
    (map-get? usage-reports { usage-id: usage-id })
)

(define-read-only (get-daily-stats (user principal) (date uint))
    (map-get? daily-usage-stats { user: user, date: date })
)

(define-read-only (get-quality-metrics (session-id uint) (measurement-time uint))
    (map-get? network-quality-metrics { session-id: session-id, measurement-time: measurement-time })
)

(define-read-only (get-system-stats)
    {
        total-data-consumed: (var-get total-data-consumed),
        active-sessions: (var-get active-sessions),
        total-devices: (- (var-get next-device-id) u1),
        total-sessions: (- (var-get next-session-id) u1),
        validation-enabled: (var-get validation-enabled)
    }
)

(define-read-only (is-session-active (session-id uint))
    (match (map-get? usage-sessions { session-id: session-id })
        session-data (get active session-data)
        false
    )
)

(define-read-only (calculate-session-cost (session-id uint) (base-rate uint))
    (match (map-get? usage-sessions { session-id: session-id })
        session-data (calculate-usage-cost 
            (get data-consumed session-data) 
            (get quality-score session-data) 
            base-rate
        )
        u0
    )
)
