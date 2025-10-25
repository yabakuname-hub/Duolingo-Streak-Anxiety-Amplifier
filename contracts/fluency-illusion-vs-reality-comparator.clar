;; title: fluency-illusion-vs-reality-comparator
;; version: 1.0.0
;; summary: Contrasts 500-day streaks against inability to order food abroad
;; description: This contract provides a reality check mechanism that compares virtual
;;              achievements with actual practical language skills.

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u200))
(define-constant err-not-found (err u201))
(define-constant err-already-exists (err u202))
(define-constant err-invalid-input (err u203))
(define-constant err-unauthorized (err u204))

;; Reality check thresholds
(define-constant streak-impressive u100)
(define-constant streak-obsessive u365)
(define-constant streak-needs-help u500)
(define-constant streak-intervention u1000)

;; Competency levels
(define-constant competency-none u0)
(define-constant competency-tourist u1)
(define-constant competency-basic u2)
(define-constant competency-conversational u3)
(define-constant competency-fluent u4)
(define-constant competency-native u5)

;; Data Variables
(define-data-var total-learners uint u0)
(define-data-var total-assessments uint u0)
(define-data-var global-illusion-score uint u0)

;; Data Maps
;; Track learner streaks and achievements
(define-map learner-achievements
  principal
  {
    current-streak: uint,
    longest-streak: uint,
    total-lessons: uint,
    xp-points: uint,
    badges-earned: uint,
    languages-started: uint,
    last-practice: uint,
    perceived-fluency: uint
  }
)

;; Track real-world competency
(define-map real-world-skills
  principal
  {
    can-order-food: bool,
    can-ask-directions: bool,
    can-have-conversation: bool,
    can-read-menu: bool,
    can-understand-native: bool,
    practical-score: uint,
    embarrassing-moments: uint,
    last-real-usage: uint
  }
)

;; Track individual assessments
(define-map skill-assessments
  { learner: principal, assessment-id: uint }
  {
    timestamp: uint,
    streak-at-time: uint,
    claimed-fluency: uint,
    actual-competency: uint,
    gap-score: uint,
    scenario: (string-ascii 100),
    passed: bool
  }
)

;; Track illusion metrics
(define-map illusion-metrics
  principal
  {
    total-illusion-score: uint,
    peak-delusion: uint,
    reality-checks-failed: uint,
    wake-up-calls: uint,
    denial-level: uint,
    last-reality-check: uint
  }
)

;; Track real-world scenarios
(define-map scenario-results
  { learner: principal, scenario-id: uint }
  {
    scenario-type: (string-ascii 50),
    expected-success: bool,
    actual-success: bool,
    embarrassment-factor: uint,
    lesson-learned: bool
  }
)

;; Public Functions

;; Register a new learner
(define-public (register-learner)
  (let
    (
      (learner tx-sender)
    )
    (asserts! (is-none (map-get? learner-achievements learner)) err-already-exists)
    (map-set learner-achievements learner {
      current-streak: u0,
      longest-streak: u0,
      total-lessons: u0,
      xp-points: u0,
      badges-earned: u0,
      languages-started: u0,
      last-practice: stacks-block-height,
      perceived-fluency: competency-none
    })
    (map-set real-world-skills learner {
      can-order-food: false,
      can-ask-directions: false,
      can-have-conversation: false,
      can-read-menu: false,
      can-understand-native: false,
      practical-score: u0,
      embarrassing-moments: u0,
      last-real-usage: u0
    })
    (map-set illusion-metrics learner {
      total-illusion-score: u0,
      peak-delusion: u0,
      reality-checks-failed: u0,
      wake-up-calls: u0,
      denial-level: u1,
      last-reality-check: u0
    })
    (var-set total-learners (+ (var-get total-learners) u1))
    (ok true)
  )
)

;; Update streak
(define-public (update-streak (days uint))
  (let
    (
      (learner tx-sender)
      (achievements (unwrap! (map-get? learner-achievements learner) err-not-found))
    )
    (map-set learner-achievements learner (merge achievements {
      current-streak: days,
      longest-streak: (if (> days (get longest-streak achievements))
                         days
                         (get longest-streak achievements)),
      last-practice: stacks-block-height
    }))
    (ok true)
  )
)

;; Log virtual achievement
(define-public (log-achievement (lessons uint) (xp uint) (badges uint))
  (let
    (
      (learner tx-sender)
      (achievements (unwrap! (map-get? learner-achievements learner) err-not-found))
    )
    (map-set learner-achievements learner (merge achievements {
      total-lessons: (+ (get total-lessons achievements) lessons),
      xp-points: (+ (get xp-points achievements) xp),
      badges-earned: (+ (get badges-earned achievements) badges)
    }))
    (ok true)
  )
)

;; Conduct reality check
(define-public (conduct-reality-check (scenario (string-ascii 100)) (claimed-fluency uint))
  (let
    (
      (learner tx-sender)
      (achievements (unwrap! (map-get? learner-achievements learner) err-not-found))
      (real-skills (unwrap! (map-get? real-world-skills learner) err-not-found))
      (assessment-id (+ (var-get total-assessments) u1))
      (actual-competency (get practical-score real-skills))
      (gap (calculate-illusion-gap claimed-fluency actual-competency))
    )
    (map-set skill-assessments { learner: learner, assessment-id: assessment-id } {
      timestamp: stacks-block-height,
      streak-at-time: (get current-streak achievements),
      claimed-fluency: claimed-fluency,
      actual-competency: actual-competency,
      gap-score: gap,
      scenario: scenario,
      passed: (<= gap u2)
    })
    (map-set learner-achievements learner (merge achievements {
      perceived-fluency: claimed-fluency
    }))
    (update-illusion-metrics learner gap)
    (var-set total-assessments assessment-id)
    (ok { gap: gap, passed: (<= gap u2) })
  )
)

;; Log real-world attempt
(define-public (log-real-world-attempt 
  (scenario-type (string-ascii 50))
  (expected-success bool)
  (actual-success bool)
  (embarrassment uint))
  (let
    (
      (learner tx-sender)
      (scenario-id (+ (var-get total-assessments) u1))
      (real-skills (unwrap! (map-get? real-world-skills learner) err-not-found))
    )
    (map-set scenario-results { learner: learner, scenario-id: scenario-id } {
      scenario-type: scenario-type,
      expected-success: expected-success,
      actual-success: actual-success,
      embarrassment-factor: embarrassment,
      lesson-learned: (not (is-eq expected-success actual-success))
    })
    (if (not actual-success)
      (map-set real-world-skills learner (merge real-skills {
        embarrassing-moments: (+ (get embarrassing-moments real-skills) u1),
        last-real-usage: stacks-block-height
      }))
      (map-set real-world-skills learner (merge real-skills {
        last-real-usage: stacks-block-height
      }))
    )
    (ok true)
  )
)

;; Update practical skills
(define-public (update-practical-skills
  (food bool)
  (directions bool)
  (conversation bool)
  (menu bool)
  (native bool))
  (let
    (
      (learner tx-sender)
      (real-skills (unwrap! (map-get? real-world-skills learner) err-not-found))
      (new-score (calculate-practical-score food directions conversation menu native))
    )
    (map-set real-world-skills learner {
      can-order-food: food,
      can-ask-directions: directions,
      can-have-conversation: conversation,
      can-read-menu: menu,
      can-understand-native: native,
      practical-score: new-score,
      embarrassing-moments: (get embarrassing-moments real-skills),
      last-real-usage: stacks-block-height
    })
    (ok new-score)
  )
)

;; Read-only Functions

;; Get learner achievements
(define-read-only (get-learner-achievements (learner principal))
  (ok (map-get? learner-achievements learner))
)

;; Get real-world skills
(define-read-only (get-real-world-skills (learner principal))
  (ok (map-get? real-world-skills learner))
)

;; Get assessment details
(define-read-only (get-assessment (learner principal) (assessment-id uint))
  (ok (map-get? skill-assessments { learner: learner, assessment-id: assessment-id }))
)

;; Get illusion metrics
(define-read-only (get-illusion-metrics (learner principal))
  (ok (map-get? illusion-metrics learner))
)

;; Calculate reality gap
(define-read-only (calculate-reality-gap (learner principal))
  (match (map-get? learner-achievements learner)
    achievements
    (match (map-get? real-world-skills learner)
      skills
      (ok {
        streak: (get current-streak achievements),
        perceived-fluency: (get perceived-fluency achievements),
        actual-competency: (get practical-score skills),
        gap: (calculate-illusion-gap (get perceived-fluency achievements) 
                                     (get practical-score skills)),
        delusion-level: (categorize-delusion (get current-streak achievements) 
                                             (get practical-score skills))
      })
      err-not-found
    )
    err-not-found
  )
)

;; Get global statistics
(define-read-only (get-global-stats)
  (ok {
    total-learners: (var-get total-learners),
    total-assessments: (var-get total-assessments),
    global-illusion-score: (var-get global-illusion-score)
  })
)

;; Private Functions

;; Calculate illusion gap
(define-private (calculate-illusion-gap (claimed uint) (actual uint))
  (if (>= claimed actual)
    (- claimed actual)
    u0
  )
)

;; Calculate practical score
(define-private (calculate-practical-score 
  (food bool) 
  (directions bool) 
  (conversation bool) 
  (menu bool) 
  (native bool))
  (+ (if food u1 u0)
     (if directions u1 u0)
     (if conversation u1 u0)
     (if menu u1 u0)
     (if native u1 u0))
)

;; Categorize delusion level
(define-private (categorize-delusion (streak uint) (actual-skill uint))
  (if (and (>= streak streak-intervention) (< actual-skill competency-basic))
    u10
    (if (and (>= streak streak-needs-help) (< actual-skill competency-conversational))
      u7
      (if (and (>= streak streak-obsessive) (< actual-skill competency-fluent))
        u5
        (if (> streak actual-skill)
          (/ streak u100)
          u1
        )
      )
    )
  )
)

;; Update illusion metrics
(define-private (update-illusion-metrics (learner principal) (gap uint))
  (match (map-get? illusion-metrics learner)
    metrics
    (let
      (
        (new-total (+ (get total-illusion-score metrics) gap))
        (failed (if (> gap u3) u1 u0))
      )
      (map-set illusion-metrics learner {
        total-illusion-score: new-total,
        peak-delusion: (if (> gap (get peak-delusion metrics))
                          gap
                          (get peak-delusion metrics)),
        reality-checks-failed: (+ (get reality-checks-failed metrics) failed),
        wake-up-calls: (if (> gap u5)
                          (+ (get wake-up-calls metrics) u1)
                          (get wake-up-calls metrics)),
        denial-level: (if (> gap u0) 
                         (+ (get denial-level metrics) u1) 
                         (get denial-level metrics)),
        last-reality-check: stacks-block-height
      })
      (var-set global-illusion-score (+ (var-get global-illusion-score) gap))
      true
    )
    false
  )
)

