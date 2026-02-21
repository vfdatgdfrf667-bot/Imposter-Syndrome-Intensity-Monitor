;; title: google-basic-syntax-frequency
;; version: 1.0.0
;; summary: Tracks how often developers search for basic programming syntax they should already know
;; description: This contract logs developer searches for fundamental programming concepts,
;;              calculating an "imposter intensity score" based on experience level vs. search complexity.
;;              Features include search logging, statistical analysis, and anonymous leaderboards.

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-invalid-language (err u101))
(define-constant err-invalid-experience (err u102))
(define-constant err-search-not-found (err u103))
(define-constant err-invalid-intensity (err u104))
(define-constant err-unauthorized (err u105))

;; Maximum values for validation
(define-constant max-experience-years u50)
(define-constant max-intensity-score u100)
(define-constant min-string-length u1)
(define-constant max-string-length u256)

;; Data Variables
(define-data-var total-searches uint u0)
(define-data-var total-developers uint u0)
(define-data-var contract-paused bool false)
(define-data-var search-id-nonce uint u0)

;; Data Maps

;; Track individual search events
(define-map searches
  { search-id: uint }
  {
    developer: principal,
    language: (string-ascii 64),
    query: (string-ascii 256),
    experience-years: uint,
    intensity-score: uint,
    block-height: uint,
    timestamp: uint
  }
)

;; Track developer statistics
(define-map developer-stats
  { developer: principal }
  {
    total-searches: uint,
    languages-searched: (list 10 (string-ascii 64)),
    average-intensity: uint,
    first-search-block: uint,
    last-search-block: uint,
    most-embarrassing-score: uint
  }
)

;; Track language-specific statistics
(define-map language-stats
  { language: (string-ascii 64) }
  {
    total-searches: uint,
    total-developers: uint,
    average-intensity: uint,
    most-common-query: (string-ascii 256)
  }
)

;; Track daily aggregates for analytics
(define-map daily-aggregates
  { date-key: uint }
  {
    total-searches: uint,
    unique-developers: uint,
    average-intensity: uint,
    peak-language: (string-ascii 64)
  }
)

;; Developer permissions for data management
(define-map developer-permissions
  { developer: principal }
  { can-delete-own-data: bool }
)

;; Private Functions

;; Calculate intensity score based on experience and query complexity
(define-private (calculate-intensity-score (experience-years uint) (query (string-ascii 256)))
  (let
    (
      (base-score (if (< experience-years u2) u20
                   (if (< experience-years u5) u40
                   (if (< experience-years u10) u60
                   u80))))
      (query-length (len query))
      (complexity-multiplier (if (< query-length u20) u1
                              (if (< query-length u50) u2
                              u3)))
    )
    (/ (* base-score complexity-multiplier) u2)
  )
)

;; Update language statistics
(define-private (update-language-stats (language (string-ascii 64)) (intensity uint))
  (let
    (
      (current-stats (default-to
        { total-searches: u0, total-developers: u0, average-intensity: u0, most-common-query: "" }
        (map-get? language-stats { language: language })))
      (new-total (+ (get total-searches current-stats) u1))
      (new-avg (/ (+ (* (get average-intensity current-stats) (get total-searches current-stats)) intensity) new-total))
    )
    (map-set language-stats
      { language: language }
      (merge current-stats {
        total-searches: new-total,
        average-intensity: new-avg
      })
    )
  )
)

;; Update developer statistics
(define-private (update-developer-stats (developer principal) (language (string-ascii 64)) (intensity uint) (block uint))
  (let
    (
      (current-stats (default-to
        {
          total-searches: u0,
          languages-searched: (list),
          average-intensity: u0,
          first-search-block: block,
          last-search-block: block,
          most-embarrassing-score: u0
        }
        (map-get? developer-stats { developer: developer })))
      (new-total (+ (get total-searches current-stats) u1))
      (new-avg (/ (+ (* (get average-intensity current-stats) (get total-searches current-stats)) intensity) new-total))
      (new-max-score (if (> intensity (get most-embarrassing-score current-stats)) intensity (get most-embarrassing-score current-stats)))
    )
    (map-set developer-stats
      { developer: developer }
      {
        total-searches: new-total,
        languages-searched: (get languages-searched current-stats),
        average-intensity: new-avg,
        first-search-block: (get first-search-block current-stats),
        last-search-block: block,
        most-embarrassing-score: new-max-score
      }
    )
  )
)

;; Validate string length
(define-private (is-valid-string-length (str (string-ascii 256)))
  (let ((str-len (len str)))
    (and (>= str-len min-string-length) (<= str-len max-string-length))
  )
)

;; Public Functions

;; Log a new search event
(define-public (log-search (language (string-ascii 64)) (query (string-ascii 256)) (experience-years uint))
  (let
    (
      (search-id (var-get search-id-nonce))
      (intensity (calculate-intensity-score experience-years query))
    )
    (asserts! (not (var-get contract-paused)) (err u106))
    (asserts! (is-valid-string-length query) err-invalid-language)
    (asserts! (<= experience-years max-experience-years) err-invalid-experience)
    
    ;; Store search record
    (map-set searches
      { search-id: search-id }
      {
        developer: tx-sender,
        language: language,
        query: query,
        experience-years: experience-years,
        intensity-score: intensity,
        block-height: stacks-block-height,
        timestamp: u0
      }
    )
    
    ;; Update statistics
    (update-language-stats language intensity)
    (update-developer-stats tx-sender language intensity stacks-block-height)
    
    ;; Update global counters
    (var-set total-searches (+ (var-get total-searches) u1))
    (var-set search-id-nonce (+ search-id u1))
    
    (ok search-id)
  )
)

;; Allow developers to update their permissions
(define-public (set-data-permission (can-delete bool))
  (begin
    (map-set developer-permissions
      { developer: tx-sender }
      { can-delete-own-data: can-delete }
    )
    (ok true)
  )
)

;; Emergency pause function (owner only)
(define-public (toggle-contract-pause)
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (var-set contract-paused (not (var-get contract-paused)))
    (ok (var-get contract-paused))
  )
)

;; Read-Only Functions

;; Get search details by ID
(define-read-only (get-search (search-id uint))
  (ok (map-get? searches { search-id: search-id }))
)

;; Get developer statistics
(define-read-only (get-developer-stats (developer principal))
  (ok (map-get? developer-stats { developer: developer }))
)

;; Get language statistics
(define-read-only (get-language-stats (language (string-ascii 64)))
  (ok (map-get? language-stats { language: language }))
)

;; Get total searches across all developers
(define-read-only (get-total-searches)
  (ok (var-get total-searches))
)

;; Get current search ID nonce
(define-read-only (get-current-search-id)
  (ok (var-get search-id-nonce))
)

;; Check if contract is paused
(define-read-only (is-contract-paused)
  (ok (var-get contract-paused))
)

;; Get developer permission status
(define-read-only (get-developer-permission (developer principal))
  (ok (map-get? developer-permissions { developer: developer }))
)

;; Calculate shame level based on intensity score
(define-read-only (get-shame-level (intensity uint))
  (ok (if (< intensity u25) "Acceptable"
       (if (< intensity u50) "Concerning"
       (if (< intensity u75) "Embarrassing"
       "Career-Questioning"))))
)

