;; Wallet Oracle Contract
;; Feeds and aggregates off-chain data for wallet operations

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-not-found (err u101))
(define-constant err-unauthorized (err u102))
(define-constant err-stale-data (err u103))
(define-constant err-invalid-price (err u104))
(define-constant err-insufficient-sources (err u105))
(define-constant err-already-exists (err u106))
(define-constant err-invalid-threshold (err u107))

;; Data freshness threshold (in blocks)
(define-constant max-data-age u144) ;; ~24 hours

;; Data Variables
(define-data-var admin principal contract-owner)
(define-data-var price-feed-nonce uint u0)
(define-data-var consensus-threshold uint u2) ;; Minimum sources needed
(define-data-var deviation-tolerance uint u500) ;; 5% max deviation

;; Data Maps
(define-map authorized-oracles principal bool)
(define-map price-feeds
  { asset: (string-ascii 50), oracle: principal }
  {
    price: uint,
    decimals: uint,
    timestamp: uint,
    confidence: uint
  }
)

(define-map aggregated-prices
  (string-ascii 50)
  {
    price: uint,
    decimals: uint,
    last-update: uint,
    source-count: uint,
    deviation: uint
  }
)

(define-map asset-sources (string-ascii 50) (list 20 principal))
(define-map oracle-stats
  principal
  {
    submissions: uint,
    last-submission: uint,
    accuracy-score: uint
  }
)

(define-map supported-assets (string-ascii 50) bool)

;; Oracle Authorization

(define-public (register-oracle)
  (begin
    (map-set authorized-oracles tx-sender true)
    (map-set oracle-stats tx-sender {
      submissions: u0,
      last-submission: u0,
      accuracy-score: u100
    })
    (ok true)
  )
)

(define-public (revoke-oracle (oracle principal))
  (begin
    (asserts! (is-eq tx-sender (var-get admin)) err-owner-only)
    (ok (map-set authorized-oracles oracle false))
  )
)

(define-read-only (is-authorized-oracle (oracle principal))
  (default-to false (map-get? authorized-oracles oracle))
)

;; Asset Management

(define-public (add-asset (asset (string-ascii 50)))
  (begin
    (asserts! (is-eq tx-sender (var-get admin)) err-owner-only)
    (asserts! (is-none (map-get? supported-assets asset)) err-already-exists)
    (map-set supported-assets asset true)
    (map-set asset-sources asset (list))
    (ok true)
  )
)

(define-public (remove-asset (asset (string-ascii 50)))
  (begin
    (asserts! (is-eq tx-sender (var-get admin)) err-owner-only)
    (ok (map-delete supported-assets asset))
  )
)

(define-read-only (is-supported-asset (asset (string-ascii 50)))
  (default-to false (map-get? supported-assets asset))
)

;; Price Feed Submission

(define-public (submit-price-feed
  (asset (string-ascii 50))
  (price uint)
  (decimals uint)
  (confidence uint)
)
  (let
    (
      (oracle tx-sender)
      (current-stats (default-to { submissions: u0, last-submission: u0, accuracy-score: u100 }
        (map-get? oracle-stats oracle)))
    )
    (asserts! (is-authorized-oracle oracle) err-unauthorized)
    (asserts! (is-supported-asset asset) err-not-found)
    (asserts! (> price u0) err-invalid-price)
    (asserts! (<= confidence u100) err-invalid-price)
    
    (map-set price-feeds { asset: asset, oracle: oracle } {
      price: price,
      decimals: decimals,
      timestamp: stacks-block-height,
      confidence: confidence
    })
    
    ;; Update oracle stats
    (map-set oracle-stats oracle {
      submissions: (+ (get submissions current-stats) u1),
      last-submission: stacks-block-height,
      accuracy-score: (get accuracy-score current-stats)
    })
    
    ;; Add oracle to asset sources if not already present
    (let
      (
        (current-sources (default-to (list) (map-get? asset-sources asset)))
      )
      (if (is-none (index-of? current-sources oracle))
        (map-set asset-sources asset
          (unwrap! (as-max-len? (append current-sources oracle) u20) err-insufficient-sources)
        )
        true
      )
    )
    
    (ok true)
  )
)

;; Price Aggregation

(define-public (aggregate-price (asset (string-ascii 50)))
  (let
    (
      (sources (unwrap! (map-get? asset-sources asset) err-not-found))
    )
    (asserts! (>= (len sources) (var-get consensus-threshold)) err-insufficient-sources)
    
    ;; In production, implement median calculation
    ;; For now, using simplified average of first valid sources
    (let
      (
        (valid-prices (get-valid-prices asset sources))
      )
      (asserts! (> (len valid-prices) u0) err-stale-data)
      
      (let
        (
          (avg-price (calculate-average valid-prices))
        )
        (map-set aggregated-prices asset {
          price: avg-price,
          decimals: u8,
          last-update: stacks-block-height,
          source-count: (len valid-prices),
          deviation: u0
        })
        (ok avg-price)
      )
    )
  )
)

;; Helper function to get valid prices
(define-private (get-valid-prices (asset (string-ascii 50)) (sources (list 20 principal)))
  (fold check-and-add-price sources (list))
)

(define-private (check-and-add-price (oracle principal) (acc (list 20 uint)))
  (match (map-get? price-feeds { asset: "BTC", oracle: oracle })
    feed
      (if (and 
            (>= (+ (get timestamp feed) max-data-age) stacks-block-height)
            (> (get price feed) u0)
          )
        (unwrap! (as-max-len? (append acc (get price feed)) u20) acc)
        acc
      )
    acc
  )
)

;; Calculate average price
(define-private (calculate-average (prices (list 20 uint)))
  (if (is-eq (len prices) u0)
    u0
    (/ (fold + prices u0) (len prices))
  )
)

;; Query Functions

(define-read-only (get-price-feed (asset (string-ascii 50)) (oracle principal))
  (ok (map-get? price-feeds { asset: asset, oracle: oracle }))
)

(define-read-only (get-aggregated-price (asset (string-ascii 50)))
  (ok (map-get? aggregated-prices asset))
)

(define-read-only (get-asset-sources (asset (string-ascii 50)))
  (ok (map-get? asset-sources asset))
)

(define-read-only (get-oracle-stats (oracle principal))
  (ok (map-get? oracle-stats oracle))
)

(define-read-only (is-price-fresh (asset (string-ascii 50)))
  (match (map-get? aggregated-prices asset)
    price-data (ok (>= (+ (get last-update price-data) max-data-age) stacks-block-height))
    (ok false)
  )
)

(define-read-only (get-price-age (asset (string-ascii 50)))
  (match (map-get? aggregated-prices asset)
    price-data (ok (- stacks-block-height (get last-update price-data)))
    err-not-found
  )
)

;; Admin Functions

(define-public (set-consensus-threshold (new-threshold uint))
  (begin
    (asserts! (is-eq tx-sender (var-get admin)) err-owner-only)
    (asserts! (> new-threshold u0) err-invalid-threshold)
    (asserts! (<= new-threshold u20) err-invalid-threshold)
    (ok (var-set consensus-threshold new-threshold))
  )
)

(define-public (set-deviation-tolerance (new-tolerance uint))
  (begin
    (asserts! (is-eq tx-sender (var-get admin)) err-owner-only)
    (asserts! (<= new-tolerance u5000) err-invalid-threshold) ;; Max 50%
    (ok (var-set deviation-tolerance new-tolerance))
  )
)

(define-public (transfer-admin (new-admin principal))
  (begin
    (asserts! (is-eq tx-sender (var-get admin)) err-owner-only)
    (ok (var-set admin new-admin))
  )
)

(define-read-only (get-admin)
  (ok (var-get admin))
)

(define-read-only (get-consensus-threshold)
  (ok (var-get consensus-threshold))
)

(define-read-only (get-deviation-tolerance)
  (ok (var-get deviation-tolerance))
)

;; Initialize contract owner as authorized oracle
(map-set authorized-oracles contract-owner true)

;; title: wallet-oracle
;; version:
;; summary:
;; description:

;; traits
;;

;; token definitions
;;

;; constants
;;

;; data vars
;;

;; data maps
;;

;; public functions
;;

;; read only functions
;;

;; private functions
;;

