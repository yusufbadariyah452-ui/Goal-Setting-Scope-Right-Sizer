;; title: ambition-to-effort-translator
;; version: 1.0.0
;; summary: Converts abstract goals and vibes into quantifiable effort estimates with calendar scheduling
;; description: This contract helps users translate their ambitions into concrete time-bound action plans
;;              by estimating required effort hours, tracking progress, and generating calendar-ready data.

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-not-found (err u101))
(define-constant err-unauthorized (err u102))
(define-constant err-invalid-input (err u103))
(define-constant err-already-exists (err u104))
(define-constant err-invalid-status (err u105))

;; Status constants
(define-constant status-pending "pending")
(define-constant status-in-progress "in-progress")
(define-constant status-completed "completed")
(define-constant status-abandoned "abandoned")

;; Effort calculation constants
(define-constant hours-per-day u8)
(define-constant hours-per-week u40)
(define-constant max-description-length u500)

;; Data Variables
(define-data-var goal-id-nonce uint u0)
(define-data-var calendar-event-nonce uint u0)
(define-data-var total-goals-created uint u0)
(define-data-var total-goals-completed uint u0)

;; Data Maps

;; Main goal storage
(define-map goals
  { goal-id: uint }
  {
    owner: principal,
    description: (string-ascii 500),
    estimated-effort-hours: uint,
    actual-effort-hours: uint,
    creation-time: uint,
    start-time: (optional uint),
    completion-time: (optional uint),
    status: (string-ascii 20),
    priority: uint,
    weekly-hour-allocation: uint
  }
)

;; Calendar event mapping for goals
(define-map calendar-events
  { event-id: uint }
  {
    goal-id: uint,
    owner: principal,
    event-description: (string-ascii 200),
    scheduled-date: uint,
    scheduled-hours: uint,
    is-completed: bool
  }
)

;; User goal tracking
(define-map user-goals
  { owner: principal }
  {
    active-goals: (list 100 uint),
    completed-goals: (list 100 uint),
    total-estimated-hours: uint,
    total-actual-hours: uint
  }
)

;; Effort calculations cache
(define-map effort-calculations
  { goal-id: uint }
  {
    estimated-days: uint,
    estimated-weeks: uint,
    daily-hours-needed: uint,
    completion-probability: uint,
    difficulty-score: uint
  }
)

;; Private Functions

;; Calculate estimated days for completion
(define-private (calculate-days (total-hours uint) (daily-hours uint))
  (if (is-eq daily-hours u0)
    u0
    (/ (+ total-hours (- daily-hours u1)) daily-hours)
  )
)

;; Calculate estimated weeks for completion
(define-private (calculate-weeks (total-hours uint) (weekly-hours uint))
  (if (is-eq weekly-hours u0)
    u0
    (/ (+ total-hours (- weekly-hours u1)) weekly-hours)
  )
)

;; Calculate difficulty score based on effort hours
(define-private (calculate-difficulty (hours uint))
  (if (<= hours u10)
    u1  ;; Easy
    (if (<= hours u50)
      u2  ;; Medium
      (if (<= hours u100)
        u3  ;; Hard
        u4  ;; Very Hard
      )
    )
  )
)

;; Calculate completion probability based on various factors
(define-private (calculate-probability (hours uint) (weekly-allocation uint))
  (let
    (
      (weeks-needed (calculate-weeks hours weekly-allocation))
    )
    (if (<= weeks-needed u4)
      u90  ;; High probability for short-term goals
      (if (<= weeks-needed u12)
        u70  ;; Medium probability for medium-term goals
        (if (<= weeks-needed u26)
          u50  ;; Lower probability for long-term goals
          u30  ;; Low probability for very long-term goals
        )
      )
    )
  )
)

;; Public Functions

;; Register a new goal with effort estimation
(define-public (register-goal (description (string-ascii 500)) (estimated-hours uint) (priority uint) (weekly-hours uint))
  (let
    (
      (new-goal-id (+ (var-get goal-id-nonce) u1))
      (current-time stacks-block-height)
    )
    (asserts! (> (len description) u0) err-invalid-input)
    (asserts! (> estimated-hours u0) err-invalid-input)
    (asserts! (<= priority u10) err-invalid-input)
    (asserts! (and (> weekly-hours u0) (<= weekly-hours hours-per-week)) err-invalid-input)
    
    ;; Store goal data
    (map-set goals
      { goal-id: new-goal-id }
      {
        owner: tx-sender,
        description: description,
        estimated-effort-hours: estimated-hours,
        actual-effort-hours: u0,
        creation-time: current-time,
        start-time: none,
        completion-time: none,
        status: status-pending,
        priority: priority,
        weekly-hour-allocation: weekly-hours
      }
    )
    
    ;; Calculate and store effort metrics
    (map-set effort-calculations
      { goal-id: new-goal-id }
      {
        estimated-days: (calculate-days estimated-hours hours-per-day),
        estimated-weeks: (calculate-weeks estimated-hours weekly-hours),
        daily-hours-needed: (if (> (calculate-days estimated-hours hours-per-day) u0)
                              (/ estimated-hours (calculate-days estimated-hours hours-per-day))
                              u0),
        completion-probability: (calculate-probability estimated-hours weekly-hours),
        difficulty-score: (calculate-difficulty estimated-hours)
      }
    )
    
    ;; Update user goals
    (match (map-get? user-goals { owner: tx-sender })
      user-data
        (map-set user-goals
          { owner: tx-sender }
          {
            active-goals: (unwrap-panic (as-max-len? (append (get active-goals user-data) new-goal-id) u100)),
            completed-goals: (get completed-goals user-data),
            total-estimated-hours: (+ (get total-estimated-hours user-data) estimated-hours),
            total-actual-hours: (get total-actual-hours user-data)
          }
        )
      ;; First goal for user
      (map-set user-goals
        { owner: tx-sender }
        {
          active-goals: (list new-goal-id),
          completed-goals: (list),
          total-estimated-hours: estimated-hours,
          total-actual-hours: u0
        }
      )
    )
    
    (var-set goal-id-nonce new-goal-id)
    (var-set total-goals-created (+ (var-get total-goals-created) u1))
    (ok new-goal-id)
  )
)

;; Start working on a goal
(define-public (start-goal (goal-id uint))
  (let
    (
      (goal (unwrap! (map-get? goals { goal-id: goal-id }) err-not-found))
    )
    (asserts! (is-eq (get owner goal) tx-sender) err-unauthorized)
    (asserts! (is-eq (get status goal) status-pending) err-invalid-status)
    
    (map-set goals
      { goal-id: goal-id }
      (merge goal {
        status: status-in-progress,
        start-time: (some stacks-block-height)
      })
    )
    (ok true)
  )
)

;; Update actual effort hours spent on a goal
(define-public (log-effort (goal-id uint) (hours-spent uint))
  (let
    (
      (goal (unwrap! (map-get? goals { goal-id: goal-id }) err-not-found))
    )
    (asserts! (is-eq (get owner goal) tx-sender) err-unauthorized)
    (asserts! (> hours-spent u0) err-invalid-input)
    
    (map-set goals
      { goal-id: goal-id }
      (merge goal {
        actual-effort-hours: (+ (get actual-effort-hours goal) hours-spent)
      })
    )
    (ok true)
  )
)

;; Mark a goal as completed
(define-public (complete-goal (goal-id uint))
  (let
    (
      (goal (unwrap! (map-get? goals { goal-id: goal-id }) err-not-found))
      (user-data (unwrap! (map-get? user-goals { owner: tx-sender }) err-not-found))
    )
    (asserts! (is-eq (get owner goal) tx-sender) err-unauthorized)
    (asserts! (is-eq (get status goal) status-in-progress) err-invalid-status)
    
    ;; Update goal status
    (map-set goals
      { goal-id: goal-id }
      (merge goal {
        status: status-completed,
        completion-time: (some stacks-block-height)
      })
    )
    
    ;; Update user stats
    (map-set user-goals
      { owner: tx-sender }
      (merge user-data {
        completed-goals: (unwrap-panic (as-max-len? (append (get completed-goals user-data) goal-id) u100)),
        total-actual-hours: (+ (get total-actual-hours user-data) (get actual-effort-hours goal))
      })
    )
    
    (var-set total-goals-completed (+ (var-get total-goals-completed) u1))
    (ok true)
  )
)

;; Create a calendar event for a goal
(define-public (create-calendar-event (goal-id uint) (event-desc (string-ascii 200)) (scheduled-date uint) (scheduled-hours uint))
  (let
    (
      (goal (unwrap! (map-get? goals { goal-id: goal-id }) err-not-found))
      (new-event-id (+ (var-get calendar-event-nonce) u1))
    )
    (asserts! (is-eq (get owner goal) tx-sender) err-unauthorized)
    (asserts! (> (len event-desc) u0) err-invalid-input)
    (asserts! (> scheduled-hours u0) err-invalid-input)
    
    (map-set calendar-events
      { event-id: new-event-id }
      {
        goal-id: goal-id,
        owner: tx-sender,
        event-description: event-desc,
        scheduled-date: scheduled-date,
        scheduled-hours: scheduled-hours,
        is-completed: false
      }
    )
    
    (var-set calendar-event-nonce new-event-id)
    (ok new-event-id)
  )
)

;; Mark calendar event as completed
(define-public (complete-calendar-event (event-id uint))
  (let
    (
      (event (unwrap! (map-get? calendar-events { event-id: event-id }) err-not-found))
    )
    (asserts! (is-eq (get owner event) tx-sender) err-unauthorized)
    
    (map-set calendar-events
      { event-id: event-id }
      (merge event { is-completed: true })
    )
    (ok true)
  )
)

;; Read-only Functions

;; Get goal details
(define-read-only (get-goal (goal-id uint))
  (ok (map-get? goals { goal-id: goal-id }))
)

;; Get effort calculations for a goal
(define-read-only (get-effort-estimate (goal-id uint))
  (ok (map-get? effort-calculations { goal-id: goal-id }))
)

;; Get user goals summary
(define-read-only (get-user-goals (user principal))
  (ok (map-get? user-goals { owner: user }))
)

;; Get calendar event details
(define-read-only (get-calendar-event (event-id uint))
  (ok (map-get? calendar-events { event-id: event-id }))
)

;; Get contract statistics
(define-read-only (get-contract-stats)
  (ok {
    total-goals: (var-get total-goals-created),
    completed-goals: (var-get total-goals-completed),
    active-goals: (- (var-get total-goals-created) (var-get total-goals-completed))
  })
)

;; Get current goal nonce
(define-read-only (get-goal-nonce)
  (ok (var-get goal-id-nonce))
)

