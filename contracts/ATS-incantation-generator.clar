;; ATS Incantation Generator Contract
;; Optimizes resumes for Applicant Tracking Systems through strategic keyword placement
;; Implements keyword generation, tracking, and density optimization

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u200))
(define-constant err-not-found (err u201))
(define-constant err-invalid-density (err u202))
(define-constant err-unauthorized (err u203))
(define-constant err-already-exists (err u204))
(define-constant err-invalid-role (err u205))
(define-constant err-max-keywords-reached (err u206))

;; Maximum keyword repetitions (the magic number)
(define-constant max-keyword-repetition u23)
(define-constant min-keyword-density u1)
(define-constant optimal-keyword-density u15)

;; Data Variables
(define-data-var total-keyword-generations uint u0)
(define-data-var total-users uint u0)

;; Data Maps

;; User keyword profile
(define-map user-keyword-profiles
  principal
  {
    total-generations: uint,
    ats-score: uint,
    last-generated: uint,
    preferred-role: (string-ascii 50)
  }
)

;; Keyword generation history
(define-map keyword-history
  { user: principal, generation-id: uint }
  {
    role: (string-ascii 50),
    keyword-count: uint,
    density-score: uint,
    timestamp: uint
  }
)

;; Role-specific keyword mappings
(define-map role-keywords
  (string-ascii 50)
  {
    primary-keywords: (list 10 (string-ascii 30)),
    secondary-keywords: (list 10 (string-ascii 30)),
    keyword-count: uint
  }
)

;; Keyword usage tracking per user
(define-map user-keyword-usage
  { user: principal, keyword: (string-ascii 30) }
  {
    usage-count: uint,
    last-used: uint
  }
)

;; User generation counter
(define-map user-generation-counter
  principal
  uint
)

;; Initialize default role keywords
(map-set role-keywords "software-engineer"
  {
    primary-keywords: (list "cloud" "agile" "devops" "api" "microservices" "ci-cd" "kubernetes" "docker" "scalable" "architecture"),
    secondary-keywords: (list "python" "java" "javascript" "aws" "react" "node" "sql" "git" "scrum" "testing"),
    keyword-count: u20
  }
)

(map-set role-keywords "product-manager"
  {
    primary-keywords: (list "roadmap" "stakeholder" "agile" "product-strategy" "cross-functional" "user-stories" "prioritization" "market-analysis" "kpis" "vision"),
    secondary-keywords: (list "jira" "scrum" "analytics" "customer-research" "mvp" "backlog" "launch" "metrics" "growth" "optimization"),
    keyword-count: u20
  }
)

(map-set role-keywords "data-scientist"
  {
    primary-keywords: (list "machine-learning" "python" "statistical-analysis" "predictive-models" "data-visualization" "big-data" "algorithms" "deep-learning" "tensorflow" "neural-networks"),
    secondary-keywords: (list "pandas" "numpy" "sql" "spark" "tableau" "scikit-learn" "nlp" "regression" "classification" "clustering"),
    keyword-count: u20
  }
)

(map-set role-keywords "marketing-manager"
  {
    primary-keywords: (list "digital-marketing" "seo" "content-strategy" "brand-awareness" "campaign-management" "analytics" "social-media" "lead-generation" "roi" "market-research"),
    secondary-keywords: (list "google-analytics" "sem" "email-marketing" "crm" "conversion" "engagement" "b2b" "b2c" "funnel" "automation"),
    keyword-count: u20
  }
)

;; Read-only functions

;; Get user keyword profile
(define-read-only (get-user-keyword-profile (user principal))
  (ok (map-get? user-keyword-profiles user))
)

;; Get keyword history
(define-read-only (get-keyword-history (user principal) (generation-id uint))
  (ok (map-get? keyword-history { user: user, generation-id: generation-id }))
)

;; Get role keywords
(define-read-only (get-role-keywords (role (string-ascii 50)))
  (ok (map-get? role-keywords role))
)

;; Get keyword usage
(define-read-only (get-keyword-usage (user principal) (keyword (string-ascii 30)))
  (ok (map-get? user-keyword-usage { user: user, keyword: keyword }))
)

;; Get total keyword generations
(define-read-only (get-total-generations)
  (ok (var-get total-keyword-generations))
)

;; Get user generation count
(define-read-only (get-user-generation-count (user principal))
  (ok (default-to u0 (map-get? user-generation-counter user)))
)

;; Calculate keyword density score
(define-read-only (calculate-density-score (keyword-count uint))
  (ok 
    (if (<= keyword-count optimal-keyword-density)
      (* keyword-count u5)
      (- u100 (* (- keyword-count optimal-keyword-density) u3))
    )
  )
)

;; Validate ATS compliance
(define-read-only (validate-ats-compliance (keyword-count uint))
  (ok 
    (and 
      (>= keyword-count min-keyword-density)
      (<= keyword-count max-keyword-repetition)
    )
  )
)

;; Public functions

;; Register user for keyword generation
(define-public (register-keyword-user (preferred-role (string-ascii 50)))
  (let
    (
      (user tx-sender)
    )
    (asserts! (is-none (map-get? user-keyword-profiles user)) err-already-exists)
    (map-set user-keyword-profiles user {
      total-generations: u0,
      ats-score: u0,
      last-generated: u0,
      preferred-role: preferred-role
    })
    (map-set user-generation-counter user u0)
    (var-set total-users (+ (var-get total-users) u1))
    (ok true)
  )
)

;; Generate keywords for a role
(define-public (generate-keywords (role (string-ascii 50)))
  (let
    (
      (user tx-sender)
      (user-profile (unwrap! (map-get? user-keyword-profiles user) err-not-found))
      (role-data (unwrap! (map-get? role-keywords role) err-invalid-role))
      (current-count (default-to u0 (map-get? user-generation-counter user)))
      (new-count (+ current-count u1))
      (density-score (unwrap-panic (calculate-density-score (get keyword-count role-data))))
    )
    ;; Record generation history
    (map-set keyword-history
      { user: user, generation-id: new-count }
      {
        role: role,
        keyword-count: (get keyword-count role-data),
        density-score: density-score,
        timestamp: stacks-block-height
      }
    )
    ;; Update counters
    (map-set user-generation-counter user new-count)
    (map-set user-keyword-profiles user (merge user-profile {
      total-generations: new-count,
      ats-score: (+ (get ats-score user-profile) density-score),
      last-generated: stacks-block-height,
      preferred-role: role
    }))
    (var-set total-keyword-generations (+ (var-get total-keyword-generations) u1))
    (ok role-data)
  )
)

;; Track keyword usage
(define-public (track-keyword-usage (keyword (string-ascii 30)))
  (let
    (
      (user tx-sender)
      (current-usage (map-get? user-keyword-usage { user: user, keyword: keyword }))
      (usage-count (match current-usage
        some-usage (get usage-count some-usage)
        u0
      ))
    )
    (asserts! (< usage-count max-keyword-repetition) err-max-keywords-reached)
    (map-set user-keyword-usage
      { user: user, keyword: keyword }
      {
        usage-count: (+ usage-count u1),
        last-used: stacks-block-height
      }
    )
    (ok (+ usage-count u1))
  )
)

;; Update ATS score manually
(define-public (update-ats-score (new-score uint))
  (let
    (
      (user tx-sender)
      (user-profile (unwrap! (map-get? user-keyword-profiles user) err-not-found))
    )
    (map-set user-keyword-profiles user (merge user-profile { ats-score: new-score }))
    (ok true)
  )
)

;; Admin: Add new role keywords
(define-public (add-role-keywords 
    (role (string-ascii 50)) 
    (primary (list 10 (string-ascii 30))) 
    (secondary (list 10 (string-ascii 30)))
    (count uint)
  )
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (map-set role-keywords role {
      primary-keywords: primary,
      secondary-keywords: secondary,
      keyword-count: count
    })
    (ok true)
  )
)

;; Admin: Update user ATS score
(define-public (admin-update-ats-score (user principal) (new-score uint))
  (let
    (
      (user-profile (unwrap! (map-get? user-keyword-profiles user) err-not-found))
    )
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (map-set user-keyword-profiles user (merge user-profile { ats-score: new-score }))
    (ok true)
  )
)

;; title: ATS-incantation-generator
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

