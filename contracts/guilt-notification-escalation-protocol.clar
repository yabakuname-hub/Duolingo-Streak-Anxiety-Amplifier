;; title: guilt-notification-escalation-protocol
;; version: 1.0.0
;; summary: Tracks increasingly passive-aggressive reminders from a cartoon bird
;; description: This contract monitors notification escalation patterns, guilt metrics,
;;              and user engagement with the omnipresent owl's demands.

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-not-found (err u101))
(define-constant err-already-exists (err u102))
(define-constant err-invalid-intensity (err u103))
(define-constant err-unauthorized (err u104))

;; Intensity levels for escalation
(define-constant intensity-gentle u1)
(define-constant intensity-reminder u2)
(define-constant intensity-concerned u3)
(define-constant intensity-disappointed u4)
(define-constant intensity-threatening u5)
(define-constant intensity-apocalyptic u6)

;; Data Variables
(define-data-var total-users uint u0)
(define-data-var total-notifications uint u0)
(define-data-var global-guilt-score uint u0)

;; Data Maps
;; Track user notification history
(define-map user-notifications
  principal
  {
    total-received: uint,
    last-notification: uint,
    current-intensity: uint,
    ignored-count: uint,
    response-rate: uint,
    streak-broken: bool,
    guilt-multiplier: uint
  }
)

;; Track individual notification details
(define-map notification-details
  { user: principal, notification-id: uint }
  {
    timestamp: uint,
    intensity-level: uint,
    message-type: (string-ascii 50),
    was-responded: bool,
    guilt-score: uint,
    escalation-reason: (string-ascii 100)
  }
)

;; Track passive-aggressive message templates
(define-map message-templates
  uint
  (string-ascii 200)
)

;; Track user guilt metrics
(define-map user-guilt-metrics
  principal
  {
    total-guilt: uint,
    peak-guilt: uint,
    current-guilt: uint,
    guilt-reduction-attempts: uint,
    last-guilt-update: uint
  }
)

;; Public Functions

;; Register a new user in the system
(define-public (register-user)
  (let
    (
      (user tx-sender)
    )
    (asserts! (is-none (map-get? user-notifications user)) err-already-exists)
    (map-set user-notifications user {
      total-received: u0,
      last-notification: u0,
      current-intensity: intensity-gentle,
      ignored-count: u0,
      response-rate: u100,
      streak-broken: false,
      guilt-multiplier: u1
    })
    (map-set user-guilt-metrics user {
      total-guilt: u0,
      peak-guilt: u0,
      current-guilt: u0,
      guilt-reduction-attempts: u0,
      last-guilt-update: stacks-block-height
    })
    (var-set total-users (+ (var-get total-users) u1))
    (ok true)
  )
)

;; Send a notification to user
(define-public (send-notification (recipient principal) (intensity uint) (message-type (string-ascii 50)))
  (let
    (
      (user-data (unwrap! (map-get? user-notifications recipient) err-not-found))
      (notification-id (+ (get total-received user-data) u1))
      (guilt-score (calculate-guilt-score intensity (get ignored-count user-data)))
    )
    (asserts! (<= intensity intensity-apocalyptic) err-invalid-intensity)
    (map-set notification-details { user: recipient, notification-id: notification-id } {
      timestamp: stacks-block-height,
      intensity-level: intensity,
      message-type: message-type,
      was-responded: false,
      guilt-score: guilt-score,
      escalation-reason: "Consecutive days without practice detected"
    })
    (map-set user-notifications recipient (merge user-data {
      total-received: notification-id,
      last-notification: stacks-block-height,
      current-intensity: intensity
    }))
    (var-set total-notifications (+ (var-get total-notifications) u1))
    (update-guilt-metrics recipient guilt-score)
    (ok notification-id)
  )
)

;; User responds to notification
(define-public (respond-to-notification (notification-id uint))
  (let
    (
      (user tx-sender)
      (user-data (unwrap! (map-get? user-notifications user) err-not-found))
      (notif-key { user: user, notification-id: notification-id })
      (notif-data (unwrap! (map-get? notification-details notif-key) err-not-found))
    )
    (map-set notification-details notif-key (merge notif-data { was-responded: true }))
    (map-set user-notifications user (merge user-data {
      current-intensity: (if (> (get current-intensity user-data) intensity-gentle)
                            (- (get current-intensity user-data) u1)
                            intensity-gentle),
      response-rate: (calculate-response-rate (get total-received user-data) 
                                               (get ignored-count user-data))
    }))
    (reduce-guilt user (/ (get guilt-score notif-data) u2))
    (ok true)
  )
)

;; Ignore notification (increases escalation)
(define-public (ignore-notification (notification-id uint))
  (let
    (
      (user tx-sender)
      (user-data (unwrap! (map-get? user-notifications user) err-not-found))
      (new-intensity (if (< (get current-intensity user-data) intensity-apocalyptic)
                        (+ (get current-intensity user-data) u1)
                        intensity-apocalyptic))
    )
    (map-set user-notifications user (merge user-data {
      ignored-count: (+ (get ignored-count user-data) u1),
      current-intensity: new-intensity,
      guilt-multiplier: (+ (get guilt-multiplier user-data) u1)
    }))
    (ok new-intensity)
  )
)

;; Break streak (nuclear option)
(define-public (break-streak)
  (let
    (
      (user tx-sender)
      (user-data (unwrap! (map-get? user-notifications user) err-not-found))
    )
    (map-set user-notifications user (merge user-data {
      streak-broken: true,
      current-intensity: intensity-apocalyptic,
      guilt-multiplier: u10
    }))
    (update-guilt-metrics user u1000)
    (ok true)
  )
)

;; Read-only Functions

;; Get user notification data
(define-read-only (get-user-notifications (user principal))
  (ok (map-get? user-notifications user))
)

;; Get specific notification details
(define-read-only (get-notification-details (user principal) (notification-id uint))
  (ok (map-get? notification-details { user: user, notification-id: notification-id }))
)

;; Get user guilt metrics
(define-read-only (get-user-guilt-metrics (user principal))
  (ok (map-get? user-guilt-metrics user))
)

;; Get global statistics
(define-read-only (get-global-stats)
  (ok {
    total-users: (var-get total-users),
    total-notifications: (var-get total-notifications),
    global-guilt-score: (var-get global-guilt-score)
  })
)

;; Calculate current intensity for user
(define-read-only (calculate-current-intensity (user principal))
  (match (map-get? user-notifications user)
    user-data (ok (get current-intensity user-data))
    err-not-found
  )
)

;; Private Functions

;; Calculate guilt score based on intensity and ignored count
(define-private (calculate-guilt-score (intensity uint) (ignored uint))
  (* intensity (+ ignored u1))
)

;; Calculate response rate
(define-private (calculate-response-rate (total uint) (ignored uint))
  (if (is-eq total u0)
    u100
    (* (/ (- total ignored) total) u100)
  )
)

;; Update guilt metrics
(define-private (update-guilt-metrics (user principal) (additional-guilt uint))
  (match (map-get? user-guilt-metrics user)
    metrics
    (let
      (
        (new-current (+ (get current-guilt metrics) additional-guilt))
        (new-total (+ (get total-guilt metrics) additional-guilt))
      )
      (map-set user-guilt-metrics user {
        total-guilt: new-total,
        peak-guilt: (if (> new-current (get peak-guilt metrics)) 
                       new-current 
                       (get peak-guilt metrics)),
        current-guilt: new-current,
        guilt-reduction-attempts: (get guilt-reduction-attempts metrics),
        last-guilt-update: stacks-block-height
      })
      (var-set global-guilt-score (+ (var-get global-guilt-score) additional-guilt))
      true
    )
    false
  )
)

;; Reduce guilt
(define-private (reduce-guilt (user principal) (reduction uint))
  (match (map-get? user-guilt-metrics user)
    metrics
    (let
      (
        (new-current (if (> (get current-guilt metrics) reduction)
                        (- (get current-guilt metrics) reduction)
                        u0))
      )
      (map-set user-guilt-metrics user (merge metrics {
        current-guilt: new-current,
        guilt-reduction-attempts: (+ (get guilt-reduction-attempts metrics) u1),
        last-guilt-update: stacks-block-height
      }))
      true
    )
    false
  )
)

