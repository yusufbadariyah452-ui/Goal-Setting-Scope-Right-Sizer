;; title: minimum-viable-progress-finder
;; version: 1.0.0
;; summary: Identifies the smallest actionable steps that produce meaningful progress
;; description: This contract helps users break down large goals into minimum viable progress (MVP)
;;              milestones that are achievable and lead to real wins.

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u200))
(define-constant err-not-found (err u201))
(define-constant err-unauthorized (err u202))
(define-constant err-invalid-input (err u203))
(define-constant err-already-completed (err u204))
(define-constant err-dependencies-not-met (err u205))
(define-constant err-invalid-sequence (err u206))

;; Milestone types
(define-constant type-learning "learning")
(define-constant type-building "building")
(define-constant type-practicing "practicing")
(define-constant type-validating "validating")

;; Milestone sizes (effort estimate in hours)
(define-constant size-tiny u1)     ;; 1 hour or less
(define-constant size-small u4)    ;; 2-4 hours
(define-constant size-medium u8)   ;; 5-8 hours
(define-constant size-large u16)   ;; 9-16 hours

;; Data Variables
(define-data-var milestone-id-nonce uint u0)
(define-data-var goal-id-nonce uint u0)
(define-data-var total-milestones-created uint u0)
(define-data-var total-milestones-completed uint u0)
(define-data-var total-mvp-wins uint u0)

;; Data Maps

;; Goal definitions
(define-map goals
  { goal-id: uint }
  {
    owner: principal,
    title: (string-ascii 200),
    description: (string-ascii 500),
    total-milestones: uint,
    completed-milestones: uint,
    creation-time: uint,
    is-active: bool
  }
)

;; Milestone storage
(define-map milestones
  { milestone-id: uint }
  {
    goal-id: uint,
    owner: principal,
    title: (string-ascii 200),
    description: (string-ascii 500),
    milestone-type: (string-ascii 20),
    estimated-effort: uint,
    actual-effort: uint,
    is-mvp: bool,
    is-completed: bool,
    sequence-number: uint,
    depends-on: (optional uint),
    completion-time: (optional uint),
    validation-criteria: (string-ascii 300)
  }
)

;; User milestone tracking
(define-map user-milestones
  { owner: principal }
  {
    active-milestones: (list 100 uint),
    completed-milestones: (list 100 uint),
    mvp-wins: uint,
    total-effort-spent: uint,
    current-streak: uint
  }
)

;; MVP milestone registry (quick lookup for MVP milestones)
(define-map mvp-milestones
  { mvp-id: uint }
  {
    milestone-id: uint,
    goal-id: uint,
    impact-score: uint,
    achievability-score: uint
  }
)

;; Milestone achievements (rewards/recognition)
(define-map achievements
  { milestone-id: uint }
  {
    owner: principal,
    achievement-type: (string-ascii 50),
    earned-points: uint,
    completion-date: uint,
    notes: (string-ascii 200)
  }
)

;; Private Functions

;; Calculate impact score based on milestone properties
(define-private (calculate-impact (is-mvp bool) (milestone-type (string-ascii 20)))
  (if is-mvp
    (if (is-eq milestone-type type-validating)
      u10  ;; Highest impact
      (if (is-eq milestone-type type-building)
        u8   ;; High impact
        (if (is-eq milestone-type type-practicing)
          u6   ;; Medium impact
          u4   ;; Lower impact (learning)
        )
      )
    )
    u2  ;; Non-MVP milestone
  )
)

;; Calculate achievability score based on effort and dependencies
(define-private (calculate-achievability (effort uint) (has-dependency bool))
  (let
    (
      (base-score (if (<= effort size-tiny)
                    u10
                    (if (<= effort size-small)
                      u8
                      (if (<= effort size-medium)
                        u6
                        u4))))
    )
    (if has-dependency
      (if (> base-score u2) (- base-score u2) u1)
      base-score
    )
  )
)

;; Determine if milestone qualifies as MVP
(define-private (is-mvp-candidate (effort uint) (milestone-type (string-ascii 20)))
  (and
    (<= effort size-medium)  ;; Must be achievable
    (or
      (is-eq milestone-type type-building)
      (is-eq milestone-type type-validating)
    )
  )
)

;; Public Functions

;; Create a new goal for milestone tracking
(define-public (create-goal (title (string-ascii 200)) (description (string-ascii 500)))
  (let
    (
      (new-goal-id (+ (var-get goal-id-nonce) u1))
    )
    (asserts! (> (len title) u0) err-invalid-input)
    (asserts! (> (len description) u0) err-invalid-input)
    
    (map-set goals
      { goal-id: new-goal-id }
      {
        owner: tx-sender,
        title: title,
        description: description,
        total-milestones: u0,
        completed-milestones: u0,
        creation-time: stacks-block-height,
        is-active: true
      }
    )
    
    (var-set goal-id-nonce new-goal-id)
    (ok new-goal-id)
  )
)

;; Add a milestone to a goal
(define-public (add-milestone 
    (goal-id uint) 
    (title (string-ascii 200)) 
    (description (string-ascii 500))
    (milestone-type (string-ascii 20))
    (estimated-effort uint)
    (sequence-number uint)
    (depends-on (optional uint))
    (validation-criteria (string-ascii 300)))
  (let
    (
      (goal (unwrap! (map-get? goals { goal-id: goal-id }) err-not-found))
      (new-milestone-id (+ (var-get milestone-id-nonce) u1))
      (is-mvp (is-mvp-candidate estimated-effort milestone-type))
    )
    (asserts! (is-eq (get owner goal) tx-sender) err-unauthorized)
    (asserts! (get is-active goal) err-invalid-input)
    (asserts! (> (len title) u0) err-invalid-input)
    (asserts! (> estimated-effort u0) err-invalid-input)
    
    ;; If has dependency, verify it exists and belongs to same goal
    (asserts! 
      (match depends-on
        dep-id
          (match (map-get? milestones { milestone-id: dep-id })
            dep-milestone
              (is-eq (get goal-id dep-milestone) goal-id)
            false
          )
        true
      )
      err-invalid-sequence
    )
    
    ;; Create milestone
    (map-set milestones
      { milestone-id: new-milestone-id }
      {
        goal-id: goal-id,
        owner: tx-sender,
        title: title,
        description: description,
        milestone-type: milestone-type,
        estimated-effort: estimated-effort,
        actual-effort: u0,
        is-mvp: is-mvp,
        is-completed: false,
        sequence-number: sequence-number,
        depends-on: depends-on,
        completion-time: none,
        validation-criteria: validation-criteria
      }
    )
    
    ;; Update goal milestone count
    (map-set goals
      { goal-id: goal-id }
      (merge goal { total-milestones: (+ (get total-milestones goal) u1) })
    )
    
    ;; Add to user's active milestones
    (match (map-get? user-milestones { owner: tx-sender })
      user-data
        (map-set user-milestones
          { owner: tx-sender }
          (merge user-data {
            active-milestones: (unwrap-panic (as-max-len? (append (get active-milestones user-data) new-milestone-id) u100))
          })
        )
      ;; First milestone for user
      (map-set user-milestones
        { owner: tx-sender }
        {
          active-milestones: (list new-milestone-id),
          completed-milestones: (list),
          mvp-wins: u0,
          total-effort-spent: u0,
          current-streak: u0
        }
      )
    )
    
    (var-set milestone-id-nonce new-milestone-id)
    (var-set total-milestones-created (+ (var-get total-milestones-created) u1))
    (ok new-milestone-id)
  )
)

;; Mark milestone as MVP (can be done after creation)
(define-public (designate-as-mvp (milestone-id uint) (impact-score uint) (achievability-score uint))
  (let
    (
      (milestone (unwrap! (map-get? milestones { milestone-id: milestone-id }) err-not-found))
      (mvp-id (var-get total-mvp-wins))
    )
    (asserts! (is-eq (get owner milestone) tx-sender) err-unauthorized)
    (asserts! (not (get is-completed milestone)) err-already-completed)
    (asserts! (<= impact-score u10) err-invalid-input)
    (asserts! (<= achievability-score u10) err-invalid-input)
    
    ;; Update milestone
    (map-set milestones
      { milestone-id: milestone-id }
      (merge milestone { is-mvp: true })
    )
    
    ;; Register as MVP
    (map-set mvp-milestones
      { mvp-id: (+ mvp-id u1) }
      {
        milestone-id: milestone-id,
        goal-id: (get goal-id milestone),
        impact-score: impact-score,
        achievability-score: achievability-score
      }
    )
    
    (ok true)
  )
)

;; Complete a milestone
(define-public (complete-milestone (milestone-id uint) (actual-effort uint) (notes (string-ascii 200)))
  (let
    (
      (milestone (unwrap! (map-get? milestones { milestone-id: milestone-id }) err-not-found))
      (goal (unwrap! (map-get? goals { goal-id: (get goal-id milestone) }) err-not-found))
      (user-data (unwrap! (map-get? user-milestones { owner: tx-sender }) err-not-found))
    )
    (asserts! (is-eq (get owner milestone) tx-sender) err-unauthorized)
    (asserts! (not (get is-completed milestone)) err-already-completed)
    (asserts! (> actual-effort u0) err-invalid-input)
    
    ;; Check dependencies are met
    (match (get depends-on milestone)
      dep-id
        (let
          (
            (dep-milestone (unwrap! (map-get? milestones { milestone-id: dep-id }) err-not-found))
          )
          (asserts! (get is-completed dep-milestone) err-dependencies-not-met)
        )
      true
    )
    
    ;; Update milestone
    (map-set milestones
      { milestone-id: milestone-id }
      (merge milestone {
        is-completed: true,
        actual-effort: actual-effort,
        completion-time: (some stacks-block-height)
      })
    )
    
    ;; Update goal
    (map-set goals
      { goal-id: (get goal-id milestone) }
      (merge goal {
        completed-milestones: (+ (get completed-milestones goal) u1)
      })
    )
    
    ;; Calculate achievement points
    (let
      (
        (base-points (if (get is-mvp milestone) u100 u50))
        (efficiency-bonus (if (<= actual-effort (get estimated-effort milestone)) u25 u0))
        (total-points (+ base-points efficiency-bonus))
      )
      ;; Record achievement
      (map-set achievements
        { milestone-id: milestone-id }
        {
          owner: tx-sender,
          achievement-type: (if (get is-mvp milestone) "MVP-WIN" "MILESTONE"),
          earned-points: total-points,
          completion-date: stacks-block-height,
          notes: notes
        }
      )
    )
    
    ;; Update user stats
    (map-set user-milestones
      { owner: tx-sender }
      (merge user-data {
        completed-milestones: (unwrap-panic (as-max-len? (append (get completed-milestones user-data) milestone-id) u100)),
        mvp-wins: (if (get is-mvp milestone) (+ (get mvp-wins user-data) u1) (get mvp-wins user-data)),
        total-effort-spent: (+ (get total-effort-spent user-data) actual-effort),
        current-streak: (+ (get current-streak user-data) u1)
      })
    )
    
    (var-set total-milestones-completed (+ (var-get total-milestones-completed) u1))
    (if (get is-mvp milestone)
      (var-set total-mvp-wins (+ (var-get total-mvp-wins) u1))
      true
    )
    
    (ok true)
  )
)

;; Update milestone effort estimate
(define-public (update-effort-estimate (milestone-id uint) (new-estimate uint))
  (let
    (
      (milestone (unwrap! (map-get? milestones { milestone-id: milestone-id }) err-not-found))
    )
    (asserts! (is-eq (get owner milestone) tx-sender) err-unauthorized)
    (asserts! (not (get is-completed milestone)) err-already-completed)
    (asserts! (> new-estimate u0) err-invalid-input)
    
    (map-set milestones
      { milestone-id: milestone-id }
      (merge milestone { estimated-effort: new-estimate })
    )
    (ok true)
  )
)

;; Break down a milestone into smaller sub-milestones
(define-public (break-down-milestone (milestone-id uint))
  (let
    (
      (milestone (unwrap! (map-get? milestones { milestone-id: milestone-id }) err-not-found))
    )
    (asserts! (is-eq (get owner milestone) tx-sender) err-unauthorized)
    (asserts! (not (get is-completed milestone)) err-already-completed)
    (asserts! (> (get estimated-effort milestone) size-medium) err-invalid-input)
    
    ;; Mark original as non-MVP and suggest breaking down
    (map-set milestones
      { milestone-id: milestone-id }
      (merge milestone { is-mvp: false })
    )
    (ok true)
  )
)

;; Read-only Functions

;; Get goal details
(define-read-only (get-goal (goal-id uint))
  (ok (map-get? goals { goal-id: goal-id }))
)

;; Get milestone details
(define-read-only (get-milestone (milestone-id uint))
  (ok (map-get? milestones { milestone-id: milestone-id }))
)

;; Get user milestone summary
(define-read-only (get-user-progress (user principal))
  (ok (map-get? user-milestones { owner: user }))
)

;; Get achievement for a milestone
(define-read-only (get-achievement (milestone-id uint))
  (ok (map-get? achievements { milestone-id: milestone-id }))
)

;; Get MVP milestone details
(define-read-only (get-mvp-details (mvp-id uint))
  (ok (map-get? mvp-milestones { mvp-id: mvp-id }))
)

;; Get contract statistics
(define-read-only (get-contract-stats)
  (ok {
    total-milestones: (var-get total-milestones-created),
    completed-milestones: (var-get total-milestones-completed),
    active-milestones: (- (var-get total-milestones-created) (var-get total-milestones-completed)),
    total-mvp-wins: (var-get total-mvp-wins)
  })
)

;; Check if milestone dependencies are met
(define-read-only (check-dependencies-met (milestone-id uint))
  (match (map-get? milestones { milestone-id: milestone-id })
    milestone
      (match (get depends-on milestone)
        dep-id
          (match (map-get? milestones { milestone-id: dep-id })
            dep-milestone
              (ok (get is-completed dep-milestone))
            (ok false)
          )
        (ok true)  ;; No dependencies
      )
    (ok false)
  )
)

