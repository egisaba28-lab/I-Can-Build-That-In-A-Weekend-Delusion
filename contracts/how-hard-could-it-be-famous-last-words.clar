;; How Hard Could It Be - Famous Last Words Contract
;; Archives confident Slack messages before discovering OAuth2, GDPR, and timezone hell

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u200))
(define-constant err-not-found (err u201))
(define-constant err-invalid-input (err u202))
(define-constant err-already-archived (err u203))
(define-constant err-invalid-confidence (err u204))
(define-constant err-quote-too-long (err u205))

;; Data Variables
(define-data-var quote-counter uint u0)
(define-data-var reality-check-counter uint u0)
(define-data-var total-humbling-events uint u0)
(define-data-var legendary-quote-threshold uint u90)

;; Data Maps

;; Store famous last words with context
(define-map quotes
  { quote-id: uint }
  {
    author: principal,
    quote-text: (string-ascii 500),
    confidence-level: uint,
    context: (string-ascii 300),
    technology-mentioned: (string-ascii 100),
    created-at: uint,
    is-legendary: bool,
    reality-check-count: uint,
    upvotes: uint
  }
)

;; Store reality checks (what actually happened)
(define-map reality-checks
  { reality-check-id: uint }
  {
    quote-id: uint,
    what-actually-happened: (string-ascii 600),
    time-elapsed-hours: uint,
    difficulty-multiplier: uint,
    lessons-learned: (string-ascii 400),
    discovered-at: uint,
    pain-level: uint
  }
)

;; Developer confidence tracking
(define-map developer-confidence
  { developer: principal }
  {
    total-quotes: uint,
    total-reality-checks: uint,
    average-confidence: uint,
    legendary-quotes: uint,
    wisdom-score: uint,
    most-humbling-moment: uint
  }
)

;; Quote to reality check mapping
(define-map quote-reality-checks
  { quote-id: uint, reality-check-id: uint }
  { verified: bool }
)

;; Quote upvote tracking
(define-map quote-upvotes
  { quote-id: uint, voter: principal }
  { voted: bool }
)

;; Technology pain index
(define-map technology-pain-scores
  { technology: (string-ascii 100) }
  {
    total-mentions: uint,
    total-reality-checks: uint,
    average-difficulty-multiplier: uint,
    pain-index: uint
  }
)

;; Read-only functions

(define-read-only (get-quote (quote-id uint))
  (map-get? quotes { quote-id: quote-id })
)

(define-read-only (get-reality-check (reality-check-id uint))
  (map-get? reality-checks { reality-check-id: reality-check-id })
)

(define-read-only (get-developer-confidence (developer principal))
  (map-get? developer-confidence { developer: developer })
)

(define-read-only (get-technology-pain-score (technology (string-ascii 100)))
  (map-get? technology-pain-scores { technology: technology })
)

(define-read-only (get-quote-counter)
  (ok (var-get quote-counter))
)

(define-read-only (get-reality-check-counter)
  (ok (var-get reality-check-counter))
)

(define-read-only (get-total-humbling-events)
  (ok (var-get total-humbling-events))
)

(define-read-only (has-voted (quote-id uint) (voter principal))
  (default-to false (get voted (map-get? quote-upvotes { quote-id: quote-id, voter: voter })))
)

(define-read-only (calculate-hubris-index (quote-id uint))
  (match (get-quote quote-id)
    quote-data
    (let
      (
        (confidence (get confidence-level quote-data))
        (reality-check-count-val (get reality-check-count quote-data))
      )
      (ok (* confidence reality-check-count-val))
    )
    (err err-not-found)
  )
)

;; Public functions

(define-public (archive-quote
  (quote-text (string-ascii 500))
  (confidence-level uint)
  (context (string-ascii 300))
  (technology-mentioned (string-ascii 100)))
  (let
    (
      (new-quote-id (+ (var-get quote-counter) u1))
    )
    (asserts! (> (len quote-text) u0) err-invalid-input)
    (asserts! (<= (len quote-text) u500) err-quote-too-long)
    (asserts! (<= confidence-level u100) err-invalid-confidence)
    (asserts! (> confidence-level u0) err-invalid-confidence)
    
    (map-set quotes
      { quote-id: new-quote-id }
      {
        author: tx-sender,
        quote-text: quote-text,
        confidence-level: confidence-level,
        context: context,
        technology-mentioned: technology-mentioned,
        created-at: stacks-block-height,
        is-legendary: (>= confidence-level (var-get legendary-quote-threshold)),
        reality-check-count: u0,
        upvotes: u0
      }
    )
    
    (var-set quote-counter new-quote-id)
    (update-developer-confidence-on-quote tx-sender confidence-level)
    (update-technology-mentions technology-mentioned)
    (ok new-quote-id)
  )
)

(define-public (add-reality-check
  (quote-id uint)
  (what-actually-happened (string-ascii 600))
  (time-elapsed-hours uint)
  (difficulty-multiplier uint)
  (lessons-learned (string-ascii 400))
  (pain-level uint))
  (let
    (
      (quote (unwrap! (get-quote quote-id) err-not-found))
      (new-reality-check-id (+ (var-get reality-check-counter) u1))
    )
    (asserts! (is-eq (get author quote) tx-sender) err-owner-only)
    (asserts! (> (len what-actually-happened) u0) err-invalid-input)
    (asserts! (<= pain-level u100) err-invalid-input)
    (asserts! (> difficulty-multiplier u0) err-invalid-input)
    
    (map-set reality-checks
      { reality-check-id: new-reality-check-id }
      {
        quote-id: quote-id,
        what-actually-happened: what-actually-happened,
        time-elapsed-hours: time-elapsed-hours,
        difficulty-multiplier: difficulty-multiplier,
        lessons-learned: lessons-learned,
        discovered-at: stacks-block-height,
        pain-level: pain-level
      }
    )
    
    (map-set quote-reality-checks
      { quote-id: quote-id, reality-check-id: new-reality-check-id }
      { verified: true }
    )
    
    (map-set quotes
      { quote-id: quote-id }
      (merge quote { reality-check-count: (+ (get reality-check-count quote) u1) })
    )
    
    (var-set reality-check-counter new-reality-check-id)
    (var-set total-humbling-events (+ (var-get total-humbling-events) u1))
    (update-technology-pain-score (get technology-mentioned quote) difficulty-multiplier)
    (ok new-reality-check-id)
  )
)

(define-public (upvote-quote (quote-id uint))
  (let
    (
      (quote (unwrap! (get-quote quote-id) err-not-found))
    )
    (asserts! (not (has-voted quote-id tx-sender)) err-already-archived)
    
    (map-set quote-upvotes
      { quote-id: quote-id, voter: tx-sender }
      { voted: true }
    )
    
    (map-set quotes
      { quote-id: quote-id }
      (merge quote { upvotes: (+ (get upvotes quote) u1) })
    )
    
    (ok true)
  )
)

(define-public (mark-as-legendary (quote-id uint))
  (let
    (
      (quote (unwrap! (get-quote quote-id) err-not-found))
    )
    (asserts! (is-eq contract-owner tx-sender) err-owner-only)
    (asserts! (>= (get upvotes quote) u10) err-invalid-input)
    
    (map-set quotes
      { quote-id: quote-id }
      (merge quote { is-legendary: true })
    )
    
    (ok true)
  )
)

(define-public (update-legendary-threshold (new-threshold uint))
  (begin
    (asserts! (is-eq contract-owner tx-sender) err-owner-only)
    (asserts! (<= new-threshold u100) err-invalid-confidence)
    (var-set legendary-quote-threshold new-threshold)
    (ok true)
  )
)

;; Private functions

(define-private (update-developer-confidence-on-quote (developer principal) (confidence uint))
  (match (get-developer-confidence developer)
    stats
    (let
      (
        (new-total (+ (get total-quotes stats) u1))
        (new-avg (/ (+ (* (get average-confidence stats) (get total-quotes stats)) confidence) new-total))
        (new-legendary (if (>= confidence (var-get legendary-quote-threshold))
                         (+ (get legendary-quotes stats) u1)
                         (get legendary-quotes stats)))
      )
      (map-set developer-confidence
        { developer: developer }
        {
          total-quotes: new-total,
          total-reality-checks: (get total-reality-checks stats),
          average-confidence: new-avg,
          legendary-quotes: new-legendary,
          wisdom-score: (get wisdom-score stats),
          most-humbling-moment: (get most-humbling-moment stats)
        }
      )
    )
    (map-set developer-confidence
      { developer: developer }
      {
        total-quotes: u1,
        total-reality-checks: u0,
        average-confidence: confidence,
        legendary-quotes: (if (>= confidence (var-get legendary-quote-threshold)) u1 u0),
        wisdom-score: u50,
        most-humbling-moment: u0
      }
    )
  )
)

(define-private (update-technology-mentions (technology (string-ascii 100)))
  (match (get-technology-pain-score technology)
    score
    (map-set technology-pain-scores
      { technology: technology }
      (merge score { total-mentions: (+ (get total-mentions score) u1) })
    )
    (map-set technology-pain-scores
      { technology: technology }
      {
        total-mentions: u1,
        total-reality-checks: u0,
        average-difficulty-multiplier: u0,
        pain-index: u0
      }
    )
  )
)

(define-private (update-technology-pain-score (technology (string-ascii 100)) (difficulty uint))
  (match (get-technology-pain-score technology)
    score
    (let
      (
        (new-total-checks (+ (get total-reality-checks score) u1))
        (current-avg (get average-difficulty-multiplier score))
        (new-avg (/ (+ (* current-avg (get total-reality-checks score)) difficulty) new-total-checks))
      )
      (map-set technology-pain-scores
        { technology: technology }
        {
          total-mentions: (get total-mentions score),
          total-reality-checks: new-total-checks,
          average-difficulty-multiplier: new-avg,
          pain-index: (* new-avg new-total-checks)
        }
      )
    )
    true
  )
)

(define-private (calculate-wisdom-gain (confidence uint) (reality-check-count uint))
  (if (> reality-check-count u0)
    (/ (* (- u100 confidence) reality-check-count) u10)
    u0
  )
)

;; title: how-hard-could-it-be-famous-last-words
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

