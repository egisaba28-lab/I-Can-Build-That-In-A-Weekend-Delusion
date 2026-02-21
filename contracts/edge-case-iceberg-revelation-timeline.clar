;; Edge Case Iceberg Revelation Timeline Contract
;; Logs the moment when 'easy' features reveal 47 hidden complexities you never considered

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-not-found (err u101))
(define-constant err-invalid-input (err u102))
(define-constant err-already-exists (err u103))
(define-constant err-invalid-estimate (err u104))
(define-constant err-invalid-complexity (err u105))

;; Data Variables
(define-data-var project-counter uint u0)
(define-data-var edge-case-counter uint u0)
(define-data-var total-revealed-complexity uint u0)

;; Data Maps

;; Store project estimates with initial confidence
(define-map projects
  { project-id: uint }
  {
    creator: principal,
    project-name: (string-ascii 200),
    initial-estimate-hours: uint,
    actual-hours: uint,
    confidence-level: uint,
    status: (string-ascii 20),
    created-at: uint,
    completed-at: uint,
    edge-case-count: uint
  }
)

;; Store discovered edge cases
(define-map edge-cases
  { edge-case-id: uint }
  {
    project-id: uint,
    description: (string-ascii 500),
    complexity-score: uint,
    discovered-at: uint,
    time-to-fix-hours: uint,
    category: (string-ascii 50),
    severity: (string-ascii 20)
  }
)

;; Developer humility score tracking
(define-map developer-stats
  { developer: principal }
  {
    total-projects: uint,
    total-underestimates: uint,
    average-overrun-percentage: uint,
    humility-score: uint,
    total-edge-cases-encountered: uint
  }
)

;; Project to edge cases mapping
(define-map project-edge-cases
  { project-id: uint, edge-case-id: uint }
  { active: bool }
)

;; Read-only functions

(define-read-only (get-project (project-id uint))
  (map-get? projects { project-id: project-id })
)

(define-read-only (get-edge-case (edge-case-id uint))
  (map-get? edge-cases { edge-case-id: edge-case-id })
)

(define-read-only (get-developer-stats (developer principal))
  (map-get? developer-stats { developer: developer })
)

(define-read-only (get-project-counter)
  (ok (var-get project-counter))
)

(define-read-only (get-edge-case-counter)
  (ok (var-get edge-case-counter))
)

(define-read-only (get-total-revealed-complexity)
  (ok (var-get total-revealed-complexity))
)

(define-read-only (calculate-reality-gap (project-id uint))
  (match (get-project project-id)
    project
    (let
      (
        (initial (get initial-estimate-hours project))
        (actual (get actual-hours project))
      )
      (if (> actual u0)
        (ok (/ (* (- actual initial) u100) initial))
        (ok u0)
      )
    )
    (err err-not-found)
  )
)

(define-read-only (get-humility-score (developer principal))
  (match (get-developer-stats developer)
    stats (ok (get humility-score stats))
    (ok u0)
  )
)

;; Public functions

(define-public (create-project
  (project-name (string-ascii 200))
  (initial-estimate-hours uint)
  (confidence-level uint))
  (let
    (
      (new-project-id (+ (var-get project-counter) u1))
    )
    (asserts! (> (len project-name) u0) err-invalid-input)
    (asserts! (> initial-estimate-hours u0) err-invalid-estimate)
    (asserts! (<= confidence-level u100) err-invalid-input)
    
    (map-set projects
      { project-id: new-project-id }
      {
        creator: tx-sender,
        project-name: project-name,
        initial-estimate-hours: initial-estimate-hours,
        actual-hours: u0,
        confidence-level: confidence-level,
        status: "in-progress",
        created-at: stacks-block-height,
        completed-at: u0,
        edge-case-count: u0
      }
    )
    
    (var-set project-counter new-project-id)
    (update-developer-stats-on-create tx-sender)
    (ok new-project-id)
  )
)

(define-public (reveal-edge-case
  (project-id uint)
  (description (string-ascii 500))
  (complexity-score uint)
  (time-to-fix-hours uint)
  (category (string-ascii 50))
  (severity (string-ascii 20)))
  (let
    (
      (project (unwrap! (get-project project-id) err-not-found))
      (new-edge-case-id (+ (var-get edge-case-counter) u1))
    )
    (asserts! (is-eq (get creator project) tx-sender) err-owner-only)
    (asserts! (> (len description) u0) err-invalid-input)
    (asserts! (<= complexity-score u100) err-invalid-complexity)
    
    (map-set edge-cases
      { edge-case-id: new-edge-case-id }
      {
        project-id: project-id,
        description: description,
        complexity-score: complexity-score,
        discovered-at: stacks-block-height,
        time-to-fix-hours: time-to-fix-hours,
        category: category,
        severity: severity
      }
    )
    
    (map-set project-edge-cases
      { project-id: project-id, edge-case-id: new-edge-case-id }
      { active: true }
    )
    
    (map-set projects
      { project-id: project-id }
      (merge project { edge-case-count: (+ (get edge-case-count project) u1) })
    )
    
    (var-set edge-case-counter new-edge-case-id)
    (var-set total-revealed-complexity (+ (var-get total-revealed-complexity) complexity-score))
    (ok new-edge-case-id)
  )
)

(define-public (update-actual-hours
  (project-id uint)
  (actual-hours uint))
  (let
    (
      (project (unwrap! (get-project project-id) err-not-found))
    )
    (asserts! (is-eq (get creator project) tx-sender) err-owner-only)
    (asserts! (> actual-hours u0) err-invalid-input)
    
    (map-set projects
      { project-id: project-id }
      (merge project { actual-hours: actual-hours })
    )
    (ok true)
  )
)

(define-public (complete-project (project-id uint))
  (let
    (
      (project (unwrap! (get-project project-id) err-not-found))
    )
    (asserts! (is-eq (get creator project) tx-sender) err-owner-only)
    (asserts! (> (get actual-hours project) u0) err-invalid-input)
    
    (map-set projects
      { project-id: project-id }
      (merge project {
        status: "completed",
        completed-at: stacks-block-height
      })
    )
    
    (update-developer-stats-on-complete tx-sender project)
    (ok true)
  )
)

;; Private functions

(define-private (update-developer-stats-on-create (developer principal))
  (match (get-developer-stats developer)
    stats
    (map-set developer-stats
      { developer: developer }
      (merge stats { total-projects: (+ (get total-projects stats) u1) })
    )
    (map-set developer-stats
      { developer: developer }
      {
        total-projects: u1,
        total-underestimates: u0,
        average-overrun-percentage: u0,
        humility-score: u50,
        total-edge-cases-encountered: u0
      }
    )
  )
)

(define-private (update-developer-stats-on-complete (developer principal) (project { creator: principal, project-name: (string-ascii 200), initial-estimate-hours: uint, actual-hours: uint, confidence-level: uint, status: (string-ascii 20), created-at: uint, completed-at: uint, edge-case-count: uint }))
  (let
    (
      (stats (unwrap-panic (get-developer-stats developer)))
      (was-underestimate (> (get actual-hours project) (get initial-estimate-hours project)))
    )
    (map-set developer-stats
      { developer: developer }
      {
        total-projects: (get total-projects stats),
        total-underestimates: (if was-underestimate (+ (get total-underestimates stats) u1) (get total-underestimates stats)),
        average-overrun-percentage: (calculate-new-average stats project),
        humility-score: (calculate-humility-score stats project),
        total-edge-cases-encountered: (+ (get total-edge-cases-encountered stats) (get edge-case-count project))
      }
    )
  )
)

(define-private (calculate-new-average (stats { total-projects: uint, total-underestimates: uint, average-overrun-percentage: uint, humility-score: uint, total-edge-cases-encountered: uint }) (project { creator: principal, project-name: (string-ascii 200), initial-estimate-hours: uint, actual-hours: uint, confidence-level: uint, status: (string-ascii 20), created-at: uint, completed-at: uint, edge-case-count: uint }))
  (let
    (
      (current-avg (get average-overrun-percentage stats))
      (total (get total-projects stats))
      (overrun (if (> (get actual-hours project) (get initial-estimate-hours project))
                  (/ (* (- (get actual-hours project) (get initial-estimate-hours project)) u100) (get initial-estimate-hours project))
                  u0))
    )
    (/ (+ (* current-avg (- total u1)) overrun) total)
  )
)

(define-private (calculate-humility-score (stats { total-projects: uint, total-underestimates: uint, average-overrun-percentage: uint, humility-score: uint, total-edge-cases-encountered: uint }) (project { creator: principal, project-name: (string-ascii 200), initial-estimate-hours: uint, actual-hours: uint, confidence-level: uint, status: (string-ascii 20), created-at: uint, completed-at: uint, edge-case-count: uint }))
  (let
    (
      (edge-case-penalty (* (get edge-case-count project) u2))
      (overrun-penalty (if (> (get actual-hours project) (* (get initial-estimate-hours project) u2)) u10 u5))
      (current-score (get humility-score stats))
    )
    (if (> current-score (+ edge-case-penalty overrun-penalty))
      (- current-score (+ edge-case-penalty overrun-penalty))
      u0
    )
  )
)

;; title: edge-case-iceberg-revelation-timeline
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

