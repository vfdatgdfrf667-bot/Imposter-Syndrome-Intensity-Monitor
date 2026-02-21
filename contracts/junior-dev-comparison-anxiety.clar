;; title: junior-dev-comparison-anxiety
;; version: 1.0.0
;; summary: Measures anxiety triggered when encountering younger developers with superior knowledge
;; description: This contract tracks and quantifies the emotional impact when senior developers
;;              discover that junior developers know frameworks, tools, or concepts they don't.
;;              Features include anxiety event logging, age-differential analysis, and coping mechanism tracking.

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u200))
(define-constant err-invalid-age (err u201))
(define-constant err-invalid-intensity (err u202))
(define-constant err-event-not-found (err u203))
(define-constant err-invalid-framework (err u204))
(define-constant err-unauthorized (err u205))
(define-constant err-contract-paused (err u206))

;; Validation constants
(define-constant min-age u18)
(define-constant max-age u80)
(define-constant min-intensity u1)
(define-constant max-intensity u10)
(define-constant max-framework-length u128)
(define-constant min-framework-length u1)

;; Data Variables
(define-data-var total-anxiety-events uint u0)
(define-data-var total-affected-developers uint u0)
(define-data-var event-id-nonce uint u0)
(define-data-var contract-active bool true)
(define-data-var global-average-anxiety uint u0)

;; Data Maps

;; Track individual anxiety events
(define-map anxiety-events
  { event-id: uint }
  {
    senior-dev: principal,
    junior-dev-age: uint,
    unknown-framework: (string-ascii 128),
    anxiety-intensity: uint,
    age-differential: uint,
    coping-mechanism: (string-ascii 256),
    block-height: uint,
    resolved: bool
  }
)

;; Track senior developer anxiety profiles
(define-map developer-anxiety-profile
  { developer: principal }
  {
    total-events: uint,
    average-anxiety: uint,
    peak-anxiety: uint,
    unknown-frameworks: (list 20 (string-ascii 128)),
    youngest-trigger-age: uint,
    first-event-block: uint,
    last-event-block: uint,
    total-resolved: uint
  }
)

;; Track framework discovery patterns
(define-map framework-impact
  { framework: (string-ascii 128) }
  {
    discovery-count: uint,
    average-anxiety-caused: uint,
    most-affected-age-group: uint,
    first-discovered-at: uint
  }
)

;; Track age-differential statistics
(define-map age-differential-stats
  { differential-range: uint }
  {
    event-count: uint,
    average-anxiety: uint,
    most-common-framework: (string-ascii 128)
  }
)

;; Coping mechanisms effectiveness tracking
(define-map coping-mechanisms
  { mechanism-id: uint }
  {
    description: (string-ascii 256),
    times-used: uint,
    average-effectiveness: uint,
    developer: principal
  }
)

;; Developer settings and preferences
(define-map developer-settings
  { developer: principal }
  {
    anonymous-mode: bool,
    track-coping: bool,
    share-statistics: bool
  }
)

;; Private Functions

;; Calculate age differential impact multiplier
(define-private (calculate-age-impact (age-diff uint))
  (if (<= age-diff u5) u1
   (if (<= age-diff u10) u2
   (if (<= age-diff u15) u3
   (if (<= age-diff u20) u4
   u5))))
)

;; Calculate composite anxiety score
(define-private (calculate-composite-score (base-intensity uint) (age-diff uint))
  (let
    (
      (impact-multiplier (calculate-age-impact age-diff))
      (raw-score (* base-intensity impact-multiplier))
    )
    (if (> raw-score max-intensity)
      max-intensity
      raw-score
    )
  )
)

;; Update framework impact statistics
(define-private (update-framework-impact (framework (string-ascii 128)) (anxiety uint))
  (let
    (
      (current-impact (default-to
        {
          discovery-count: u0,
          average-anxiety-caused: u0,
          most-affected-age-group: u0,
          first-discovered-at: stacks-block-height
        }
        (map-get? framework-impact { framework: framework })))
      (new-count (+ (get discovery-count current-impact) u1))
      (new-avg (/ (+ (* (get average-anxiety-caused current-impact) (get discovery-count current-impact)) anxiety) new-count))
    )
    (map-set framework-impact
      { framework: framework }
      (merge current-impact {
        discovery-count: new-count,
        average-anxiety-caused: new-avg
      })
    )
  )
)

;; Update developer anxiety profile
(define-private (update-developer-profile (developer principal) (framework (string-ascii 128)) (anxiety uint) (junior-age uint))
  (let
    (
      (current-profile (default-to
        {
          total-events: u0,
          average-anxiety: u0,
          peak-anxiety: u0,
          unknown-frameworks: (list),
          youngest-trigger-age: u100,
          first-event-block: stacks-block-height,
          last-event-block: stacks-block-height,
          total-resolved: u0
        }
        (map-get? developer-anxiety-profile { developer: developer })))
      (new-total (+ (get total-events current-profile) u1))
      (new-avg (/ (+ (* (get average-anxiety current-profile) (get total-events current-profile)) anxiety) new-total))
      (new-peak (if (> anxiety (get peak-anxiety current-profile)) anxiety (get peak-anxiety current-profile)))
      (new-youngest (if (< junior-age (get youngest-trigger-age current-profile)) junior-age (get youngest-trigger-age current-profile)))
    )
    (map-set developer-anxiety-profile
      { developer: developer }
      {
        total-events: new-total,
        average-anxiety: new-avg,
        peak-anxiety: new-peak,
        unknown-frameworks: (get unknown-frameworks current-profile),
        youngest-trigger-age: new-youngest,
        first-event-block: (get first-event-block current-profile),
        last-event-block: stacks-block-height,
        total-resolved: (get total-resolved current-profile)
      }
    )
  )
)

;; Validate framework name length
(define-private (is-valid-framework (framework (string-ascii 128)))
  (let ((fw-len (len framework)))
    (and (>= fw-len min-framework-length) (<= fw-len max-framework-length))
  )
)

;; Public Functions

;; Record a new anxiety event
(define-public (record-anxiety-event
    (junior-dev-age uint)
    (unknown-framework (string-ascii 128))
    (anxiety-intensity uint)
    (senior-dev-age uint)
    (coping-mechanism (string-ascii 256)))
  (let
    (
      (event-id (var-get event-id-nonce))
      (age-diff (if (> senior-dev-age junior-dev-age) (- senior-dev-age junior-dev-age) u0))
      (composite-score (calculate-composite-score anxiety-intensity age-diff))
    )
    (asserts! (var-get contract-active) err-contract-paused)
    (asserts! (and (>= junior-dev-age min-age) (<= junior-dev-age max-age)) err-invalid-age)
    (asserts! (and (>= senior-dev-age min-age) (<= senior-dev-age max-age)) err-invalid-age)
    (asserts! (and (>= anxiety-intensity min-intensity) (<= anxiety-intensity max-intensity)) err-invalid-intensity)
    (asserts! (is-valid-framework unknown-framework) err-invalid-framework)
    
    ;; Store anxiety event
    (map-set anxiety-events
      { event-id: event-id }
      {
        senior-dev: tx-sender,
        junior-dev-age: junior-dev-age,
        unknown-framework: unknown-framework,
        anxiety-intensity: composite-score,
        age-differential: age-diff,
        coping-mechanism: coping-mechanism,
        block-height: stacks-block-height,
        resolved: false
      }
    )
    
    ;; Update statistics
    (update-framework-impact unknown-framework composite-score)
    (update-developer-profile tx-sender unknown-framework composite-score junior-dev-age)
    
    ;; Update global counters
    (var-set total-anxiety-events (+ (var-get total-anxiety-events) u1))
    (var-set event-id-nonce (+ event-id u1))
    
    (ok event-id)
  )
)

;; Mark an anxiety event as resolved
(define-public (resolve-anxiety-event (event-id uint))
  (let
    (
      (event (unwrap! (map-get? anxiety-events { event-id: event-id }) err-event-not-found))
    )
    (asserts! (is-eq (get senior-dev event) tx-sender) err-unauthorized)
    (asserts! (not (get resolved event)) (err u207))
    
    ;; Update event status
    (map-set anxiety-events
      { event-id: event-id }
      (merge event { resolved: true })
    )
    
    ;; Update developer resolved count
    (let
      (
        (profile (unwrap! (map-get? developer-anxiety-profile { developer: tx-sender }) err-unauthorized))
      )
      (map-set developer-anxiety-profile
        { developer: tx-sender }
        (merge profile { total-resolved: (+ (get total-resolved profile) u1) })
      )
    )
    
    (ok true)
  )
)

;; Update developer settings
(define-public (update-settings (anonymous bool) (track-coping bool) (share-stats bool))
  (begin
    (map-set developer-settings
      { developer: tx-sender }
      {
        anonymous-mode: anonymous,
        track-coping: track-coping,
        share-statistics: share-stats
      }
    )
    (ok true)
  )
)

;; Toggle contract active state (owner only)
(define-public (toggle-contract-state)
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (var-set contract-active (not (var-get contract-active)))
    (ok (var-get contract-active))
  )
)

;; Read-Only Functions

;; Get anxiety event details
(define-read-only (get-anxiety-event (event-id uint))
  (ok (map-get? anxiety-events { event-id: event-id }))
)

;; Get developer anxiety profile
(define-read-only (get-developer-profile (developer principal))
  (ok (map-get? developer-anxiety-profile { developer: developer }))
)

;; Get framework impact statistics
(define-read-only (get-framework-impact (framework (string-ascii 128)))
  (ok (map-get? framework-impact { framework: framework }))
)

;; Get total anxiety events
(define-read-only (get-total-events)
  (ok (var-get total-anxiety-events))
)

;; Get current event ID
(define-read-only (get-current-event-id)
  (ok (var-get event-id-nonce))
)

;; Check if contract is active
(define-read-only (is-contract-active)
  (ok (var-get contract-active))
)

;; Get developer settings
(define-read-only (get-developer-settings (developer principal))
  (ok (map-get? developer-settings { developer: developer }))
)

;; Calculate support level based on anxiety intensity
(define-read-only (get-support-recommendation (anxiety-level uint))
  (ok (if (<= anxiety-level u3) "Self-reflection sufficient"
       (if (<= anxiety-level u6) "Consider peer discussion"
       (if (<= anxiety-level u8) "Seek mentorship"
       "Professional support recommended"))))
)

;; Get age differential statistics
(define-read-only (get-age-differential-stats (differential uint))
  (ok (map-get? age-differential-stats { differential-range: differential }))
)

