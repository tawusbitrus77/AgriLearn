;; AgriLearn - Blockchain Agricultural Training Rewards System
;; Certifies skill upgrades for farmers and distributes rewards

;; Constants
(define-constant CONTRACT_OWNER tx-sender)
(define-constant ERR_UNAUTHORIZED (err u1001))
(define-constant ERR_NOT_FOUND (err u1002))
(define-constant ERR_ALREADY_EXISTS (err u1003))
(define-constant ERR_INVALID_PARAMS (err u1004))
(define-constant ERR_INSUFFICIENT_BALANCE (err u1005))
(define-constant ERR_COURSE_INACTIVE (err u1006))
(define-constant ERR_NOT_ENROLLED (err u1007))
(define-constant ERR_ALREADY_COMPLETED (err u1008))
(define-constant ERR_INSTRUCTOR_NOT_VERIFIED (err u1009))
(define-constant ERR_REWARDS_ALREADY_CLAIMED (err u1010))

;; Data Variables
(define-data-var next-course-id uint u1)
(define-data-var next-certificate-id uint u1)
(define-data-var base-reward-amount uint u1000)
(define-data-var excellence-bonus uint u500)
(define-data-var contract-balance uint u0)

;; Data Maps

;; Course Management
(define-map courses
  { course-id: uint }
  {
    title: (string-ascii 100),
    description: (string-ascii 500),
    instructor: principal,
    duration-hours: uint,
    reward-amount: uint,
    max-participants: uint,
    current-participants: uint,
    is-active: bool,
    created-at: uint,
    category: (string-ascii 50)
  }
)

;; Instructor Registry
(define-map instructors
  { instructor: principal }
  {
    name: (string-ascii 100),
    specialization: (string-ascii 100),
    is-verified: bool,
    courses-taught: uint,
    rating: uint,
    joined-at: uint
  }
)

;; Farmer Profiles
(define-map farmers
  { farmer: principal }
  {
    name: (string-ascii 100),
    total-courses: uint,
    total-rewards: uint,
    skill-level: uint,
    joined-at: uint,
    active-enrollments: uint
  }
)

;; Course Enrollments
(define-map enrollments
  { farmer: principal, course-id: uint }
  {
    enrolled-at: uint,
    progress-percentage: uint,
    is-completed: bool,
    completion-date: (optional uint),
    performance-score: uint,
    rewards-claimed: bool
  }
)

;; Certificates
(define-map certificates
  { certificate-id: uint }
  {
    farmer: principal,
    course-id: uint,
    instructor: principal,
    issued-at: uint,
    performance-score: uint,
    certificate-hash: (string-ascii 64),
    is-valid: bool
  }
)

;; Admin Registry
(define-map admins
  { admin: principal }
  { is-admin: bool }
)

;; Course Categories
(define-map categories
  { category: (string-ascii 50) }
  { course-count: uint }
)

;; Private Functions

;; Check if caller is admin
(define-private (is-admin (caller principal))
  (or 
    (is-eq caller CONTRACT_OWNER)
    (default-to false (get is-admin (map-get? admins { admin: caller })))
  )
)

;; Check if instructor is verified
(define-private (is-verified-instructor (instructor principal))
  (default-to false (get is-verified (map-get? instructors { instructor: instructor })))
)

;; Calculate reward amount based on performance
(define-private (calculate-reward (base-amount uint) (performance-score uint))
  (let (
    (bonus (if (>= performance-score u90)
             (var-get excellence-bonus)
             u0
           ))
  )
    (+ base-amount bonus)
  )
)

;; Generate certificate hash
(define-private (generate-cert-hash (farmer principal) (course-id uint) (timestamp uint))
  "certificate-hash-placeholder"
)

;; Minimum function helper
(define-private (min-uint (a uint) (b uint))
  (if (< a b) a b)
)

;; Update farmer stats
(define-private (update-farmer-stats (farmer principal) (reward-amount uint))
  (let (
    (farmer-data (default-to 
                   { name: "", total-courses: u0, total-rewards: u0, 
                     skill-level: u1, joined-at: stacks-block-height, active-enrollments: u0 }
                   (map-get? farmers { farmer: farmer })))
  )
    (map-set farmers 
      { farmer: farmer }
      (merge farmer-data {
        total-courses: (+ (get total-courses farmer-data) u1),
        total-rewards: (+ (get total-rewards farmer-data) reward-amount),
        skill-level: (min-uint (+ (get skill-level farmer-data) u1) u10)
      })
    )
  )
)

;; Public Functions

;; Initialize contract (only owner)
(define-public (initialize)
  (begin
    (asserts! (is-eq tx-sender CONTRACT_OWNER) ERR_UNAUTHORIZED)
    (map-set admins { admin: CONTRACT_OWNER } { is-admin: true })
    (ok true)
  )
)

;; Add admin (only existing admin)
(define-public (add-admin (new-admin principal))
  (begin
    (asserts! (is-admin tx-sender) ERR_UNAUTHORIZED)
    (map-set admins { admin: new-admin } { is-admin: true })
    (ok true)
  )
)

;; Register new course (admin only)
(define-public (register-course 
  (title (string-ascii 100))
  (description (string-ascii 500))
  (instructor principal)
  (duration-hours uint)
  (reward-amount uint)
  (max-participants uint)
  (category (string-ascii 50))
)
  (let (
    (course-id (var-get next-course-id))
  )
    (asserts! (is-admin tx-sender) ERR_UNAUTHORIZED)
    (asserts! (is-verified-instructor instructor) ERR_INSTRUCTOR_NOT_VERIFIED)
    (asserts! (> duration-hours u0) ERR_INVALID_PARAMS)
    (asserts! (> max-participants u0) ERR_INVALID_PARAMS)
    
    (map-set courses
      { course-id: course-id }
      {
        title: title,
        description: description,
        instructor: instructor,
        duration-hours: duration-hours,
        reward-amount: reward-amount,
        max-participants: max-participants,
        current-participants: u0,
        is-active: true,
        created-at: stacks-block-height,
        category: category
      }
    )
    
    ;; Update category count
    (map-set categories 
      { category: category }
      { course-count: (+ (default-to u0 (get course-count (map-get? categories { category: category }))) u1) }
    )
    
    (var-set next-course-id (+ course-id u1))
    (ok course-id)
  )
)

;; Verify instructor (admin only)
(define-public (verify-instructor 
  (instructor principal)
  (name (string-ascii 100))
  (specialization (string-ascii 100))
)
  (begin
    (asserts! (is-admin tx-sender) ERR_UNAUTHORIZED)
    (map-set instructors
      { instructor: instructor }
      {
        name: name,
        specialization: specialization,
        is-verified: true,
        courses-taught: u0,
        rating: u50, ;; Default rating out of 100
        joined-at: stacks-block-height
      }
    )
    (ok true)
  )
)

;; Register farmer profile
(define-public (register-farmer (name (string-ascii 100)))
  (begin
    (asserts! (is-none (map-get? farmers { farmer: tx-sender })) ERR_ALREADY_EXISTS)
    (map-set farmers
      { farmer: tx-sender }
      {
        name: name,
        total-courses: u0,
        total-rewards: u0,
        skill-level: u1,
        joined-at: stacks-block-height,
        active-enrollments: u0
      }
    )
    (ok true)
  )
)

;; Enroll in course
(define-public (enroll-in-course (course-id uint))
  (let (
    (course (unwrap! (map-get? courses { course-id: course-id }) ERR_NOT_FOUND))
    (farmer-data (default-to 
                   { name: "", total-courses: u0, total-rewards: u0, 
                     skill-level: u1, joined-at: stacks-block-height, active-enrollments: u0 }
                   (map-get? farmers { farmer: tx-sender })))
  )
    (asserts! (get is-active course) ERR_COURSE_INACTIVE)
    (asserts! (< (get current-participants course) (get max-participants course)) ERR_INVALID_PARAMS)
    (asserts! (is-none (map-get? enrollments { farmer: tx-sender, course-id: course-id })) ERR_ALREADY_EXISTS)
    
    ;; Create enrollment record
    (map-set enrollments
      { farmer: tx-sender, course-id: course-id }
      {
        enrolled-at: stacks-block-height,
        progress-percentage: u0,
        is-completed: false,
        completion-date: none,
        performance-score: u0,
        rewards-claimed: false
      }
    )
    
    ;; Update course participant count
    (map-set courses
      { course-id: course-id }
      (merge course { current-participants: (+ (get current-participants course) u1) })
    )
    
    ;; Update farmer active enrollments
    (map-set farmers
      { farmer: tx-sender }
      (merge farmer-data { active-enrollments: (+ (get active-enrollments farmer-data) u1) })
    )
    
    (ok true)
  )
)

;; Complete training (instructor only)
(define-public (complete-training 
  (farmer principal)
  (course-id uint)
  (performance-score uint)
)
  (let (
    (course (unwrap! (map-get? courses { course-id: course-id }) ERR_NOT_FOUND))
    (enrollment (unwrap! (map-get? enrollments { farmer: farmer, course-id: course-id }) ERR_NOT_ENROLLED))
  )
    (asserts! (is-eq tx-sender (get instructor course)) ERR_UNAUTHORIZED)
    (asserts! (not (get is-completed enrollment)) ERR_ALREADY_COMPLETED)
    (asserts! (<= performance-score u100) ERR_INVALID_PARAMS)
    
    ;; Update enrollment as completed
    (map-set enrollments
      { farmer: farmer, course-id: course-id }
      (merge enrollment {
        is-completed: true,
        completion-date: (some stacks-block-height),
        performance-score: performance-score,
        progress-percentage: u100
      })
    )
    
    (ok true)
  )
)

;; Issue certificate (instructor only)
(define-public (issue-certificate 
  (farmer principal)
  (course-id uint)
)
  (let (
    (course (unwrap! (map-get? courses { course-id: course-id }) ERR_NOT_FOUND))
    (enrollment (unwrap! (map-get? enrollments { farmer: farmer, course-id: course-id }) ERR_NOT_ENROLLED))
    (certificate-id (var-get next-certificate-id))
  )
    (asserts! (is-eq tx-sender (get instructor course)) ERR_UNAUTHORIZED)
    (asserts! (get is-completed enrollment) ERR_INVALID_PARAMS)
    
    ;; Create certificate
    (map-set certificates
      { certificate-id: certificate-id }
      {
        farmer: farmer,
        course-id: course-id,
        instructor: tx-sender,
        issued-at: stacks-block-height,
        performance-score: (get performance-score enrollment),
        certificate-hash: (generate-cert-hash farmer course-id stacks-block-height),
        is-valid: true
      }
    )
    
    (var-set next-certificate-id (+ certificate-id u1))
    (ok certificate-id)
  )
)

;; Claim rewards
(define-public (claim-rewards (course-id uint))
  (let (
    (course (unwrap! (map-get? courses { course-id: course-id }) ERR_NOT_FOUND))
    (enrollment (unwrap! (map-get? enrollments { farmer: tx-sender, course-id: course-id }) ERR_NOT_ENROLLED))
    (reward-amount (calculate-reward (get reward-amount course) (get performance-score enrollment)))
  )
    (asserts! (get is-completed enrollment) ERR_INVALID_PARAMS)
    (asserts! (not (get rewards-claimed enrollment)) ERR_REWARDS_ALREADY_CLAIMED)
    (asserts! (>= (var-get contract-balance) reward-amount) ERR_INSUFFICIENT_BALANCE)
    
    ;; Mark rewards as claimed
    (map-set enrollments
      { farmer: tx-sender, course-id: course-id }
      (merge enrollment { rewards-claimed: true })
    )
    
    ;; Update farmer stats
    (update-farmer-stats tx-sender reward-amount)
    
    ;; Update contract balance
    (var-set contract-balance (- (var-get contract-balance) reward-amount))
    
    (ok reward-amount)
  )
)

;; Fund contract (admin only)
(define-public (fund-contract (amount uint))
  (begin
    (asserts! (is-admin tx-sender) ERR_UNAUTHORIZED)
    (asserts! (> amount u0) ERR_INVALID_PARAMS)
    
    ;; In a real implementation, this would handle STX transfers
    (var-set contract-balance (+ (var-get contract-balance) amount))
    (ok true)
  )
)

;; Set reward parameters (admin only)
(define-public (set-reward-parameters (base-reward uint) (excellence-bonus-amount uint))
  (begin
    (asserts! (is-admin tx-sender) ERR_UNAUTHORIZED)
    (asserts! (> base-reward u0) ERR_INVALID_PARAMS)
    
    (var-set base-reward-amount base-reward)
    (var-set excellence-bonus excellence-bonus-amount)
    (ok true)
  )
)

;; Read-only functions

;; Get course details
(define-read-only (get-course (course-id uint))
  (map-get? courses { course-id: course-id })
)

;; Get farmer profile
(define-read-only (get-farmer-profile (farmer principal))
  (map-get? farmers { farmer: farmer })
)

;; Get enrollment details
(define-read-only (get-enrollment (farmer principal) (course-id uint))
  (map-get? enrollments { farmer: farmer, course-id: course-id })
)

;; Get certificate details
(define-read-only (get-certificate (certificate-id uint))
  (map-get? certificates { certificate-id: certificate-id })
)

;; Get instructor profile
(define-read-only (get-instructor (instructor principal))
  (map-get? instructors { instructor: instructor })
)

;; Get contract stats
(define-read-only (get-contract-stats)
  {
    total-courses: (- (var-get next-course-id) u1),
    total-certificates: (- (var-get next-certificate-id) u1),
    contract-balance: (var-get contract-balance),
    base-reward: (var-get base-reward-amount),
    excellence-bonus: (var-get excellence-bonus)
  }
)
