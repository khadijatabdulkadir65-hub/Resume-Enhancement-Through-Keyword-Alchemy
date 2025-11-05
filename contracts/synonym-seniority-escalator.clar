;; Synonym Seniority Escalator Contract
;; Transforms modest career descriptions into impactful professional achievements
;; Implements a progressive enhancement system with reputation tracking

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-not-found (err u101))
(define-constant err-invalid-level (err u102))
(define-constant err-unauthorized (err u103))
(define-constant err-already-exists (err u104))
(define-constant err-invalid-term (err u105))

;; Enhancement levels
(define-constant level-basic u1)
(define-constant level-intermediate u2)
(define-constant level-executive u3)
(define-constant level-strategic u4)

;; Data Variables
(define-data-var total-enhancements uint u0)
(define-data-var active-users uint u0)

;; Data Maps

;; User profile with level and reputation
(define-map user-profiles
  principal
  {
    level: uint,
    reputation-score: uint,
    total-enhancements: uint,
    joined-at: uint
  }
)

;; Enhancement history for each user
(define-map enhancement-history
  { user: principal, enhancement-id: uint }
  {
    original-term: (string-ascii 50),
    enhanced-term: (string-ascii 50),
    level-used: uint,
    timestamp: uint
  }
)

;; Term mappings for each level
(define-map term-escalations
  { term: (string-ascii 50), level: uint }
  (string-ascii 50)
)

;; User enhancement counter
(define-map user-enhancement-counter
  principal
  uint
)

;; Initialize default term escalations
(map-set term-escalations { term: "helped", level: level-basic } "contributed")
(map-set term-escalations { term: "helped", level: level-intermediate } "spearheaded")
(map-set term-escalations { term: "helped", level: level-executive } "executive architected")
(map-set term-escalations { term: "helped", level: level-strategic } "strategically pioneered")

(map-set term-escalations { term: "worked", level: level-basic } "collaborated")
(map-set term-escalations { term: "worked", level: level-intermediate } "orchestrated")
(map-set term-escalations { term: "worked", level: level-executive } "directed")
(map-set term-escalations { term: "worked", level: level-strategic } "championed")

(map-set term-escalations { term: "managed", level: level-basic } "oversaw")
(map-set term-escalations { term: "managed", level: level-intermediate } "led")
(map-set term-escalations { term: "managed", level: level-executive } "governed")
(map-set term-escalations { term: "managed", level: level-strategic } "masterminded")

(map-set term-escalations { term: "created", level: level-basic } "developed")
(map-set term-escalations { term: "created", level: level-intermediate } "engineered")
(map-set term-escalations { term: "created", level: level-executive } "architected")
(map-set term-escalations { term: "created", level: level-strategic } "innovated")

;; Read-only functions

;; Get user profile
(define-read-only (get-user-profile (user principal))
  (ok (map-get? user-profiles user))
)

;; Get enhancement history
(define-read-only (get-enhancement-history (user principal) (enhancement-id uint))
  (ok (map-get? enhancement-history { user: user, enhancement-id: enhancement-id }))
)

;; Get escalated term
(define-read-only (get-escalated-term (term (string-ascii 50)) (level uint))
  (ok (map-get? term-escalations { term: term, level: level }))
)

;; Get total enhancements
(define-read-only (get-total-enhancements)
  (ok (var-get total-enhancements))
)

;; Get active users count
(define-read-only (get-active-users)
  (ok (var-get active-users))
)

;; Get user enhancement count
(define-read-only (get-user-enhancement-count (user principal))
  (ok (default-to u0 (map-get? user-enhancement-counter user)))
)

;; Check if user exists
(define-read-only (user-exists (user principal))
  (ok (is-some (map-get? user-profiles user)))
)

;; Public functions

;; Register new user
(define-public (register-user)
  (let
    (
      (user tx-sender)
    )
    (asserts! (is-none (map-get? user-profiles user)) err-already-exists)
    (map-set user-profiles user {
      level: level-basic,
      reputation-score: u0,
      total-enhancements: u0,
      joined-at: stacks-block-height
    })
    (map-set user-enhancement-counter user u0)
    (var-set active-users (+ (var-get active-users) u1))
    (ok true)
  )
)

;; Escalate a term
(define-public (escalate-term (original-term (string-ascii 50)))
  (let
    (
      (user tx-sender)
      (user-profile (unwrap! (map-get? user-profiles user) err-not-found))
      (user-level (get level user-profile))
      (enhanced-term (unwrap! (map-get? term-escalations { term: original-term, level: user-level }) err-invalid-term))
      (current-count (default-to u0 (map-get? user-enhancement-counter user)))
      (new-count (+ current-count u1))
    )
    ;; Record enhancement
    (map-set enhancement-history
      { user: user, enhancement-id: new-count }
      {
        original-term: original-term,
        enhanced-term: enhanced-term,
        level-used: user-level,
        timestamp: stacks-block-height
      }
    )
    ;; Update counters
    (map-set user-enhancement-counter user new-count)
    (map-set user-profiles user (merge user-profile {
      total-enhancements: new-count,
      reputation-score: (+ (get reputation-score user-profile) u10)
    }))
    (var-set total-enhancements (+ (var-get total-enhancements) u1))
    (ok enhanced-term)
  )
)

;; Update user level
(define-public (update-user-level (new-level uint))
  (let
    (
      (user tx-sender)
      (user-profile (unwrap! (map-get? user-profiles user) err-not-found))
    )
    (asserts! (<= new-level level-strategic) err-invalid-level)
    (asserts! (>= new-level level-basic) err-invalid-level)
    (map-set user-profiles user (merge user-profile { level: new-level }))
    (ok true)
  )
)

;; Admin: Add new term escalation
(define-public (add-term-escalation (term (string-ascii 50)) (level uint) (escalated (string-ascii 50)))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (asserts! (<= level level-strategic) err-invalid-level)
    (map-set term-escalations { term: term, level: level } escalated)
    (ok true)
  )
)

;; Admin: Update user reputation
(define-public (update-user-reputation (user principal) (new-reputation uint))
  (let
    (
      (user-profile (unwrap! (map-get? user-profiles user) err-not-found))
    )
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (map-set user-profiles user (merge user-profile { reputation-score: new-reputation }))
    (ok true)
  )
)

;; title: synonym-seniority-escalator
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

