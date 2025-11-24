;; title: SeedFund
;; version: 1.0.0
;; summary: Investment escrow for startup funding with milestone-based releases
;; description: An investment escrow contract that releases tokenized capital to founders
;; upon verifiable achievement of predetermined on-chain milestones.

;; constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-not-found (err u101))
(define-constant err-already-exists (err u102))
(define-constant err-insufficient-funds (err u103))
(define-constant err-milestone-not-completed (err u104))
(define-constant err-already-released (err u105))
(define-constant err-unauthorized (err u106))
(define-constant err-invalid-amount (err u107))
(define-constant err-campaign-closed (err u108))
(define-constant err-milestone-not-found (err u109))

;; data vars
(define-data-var campaign-nonce uint u0)

;; data maps

;; Campaign structure: tracks startup funding campaigns
(define-map campaigns
  uint
  {
    founder: principal,
    total-funding: uint,
    raised-amount: uint,
    released-amount: uint,
    active: bool,
    created-at: uint
  }
)

;; Milestone structure: tracks specific milestones for each campaign
(define-map milestones
  { campaign-id: uint, milestone-id: uint }
  {
    description: (string-ascii 256),
    funding-amount: uint,
    completed: bool,
    released: bool,
    verifier: (optional principal)
  }
)

;; Track milestone count per campaign
(define-map campaign-milestone-count
  uint
  uint
)

;; Investment tracking: which investors contributed to which campaign
(define-map investments
  { campaign-id: uint, investor: principal }
  uint
)

;; public functions

;; Create a new funding campaign
(define-public (create-campaign (total-funding uint))
  (let
    (
      (campaign-id (var-get campaign-nonce))
    )
    (asserts! (> total-funding u0) err-invalid-amount)
    (map-set campaigns
      campaign-id
      {
        founder: tx-sender,
        total-funding: total-funding,
        raised-amount: u0,
        released-amount: u0,
        active: true,
        created-at: stacks-block-height
      }
    )
    (map-set campaign-milestone-count campaign-id u0)
    (var-set campaign-nonce (+ campaign-id u1))
    (ok campaign-id)
  )
)

;; Add a milestone to a campaign
(define-public (add-milestone
  (campaign-id uint)
  (description (string-ascii 256))
  (funding-amount uint)
  (verifier (optional principal)))
  (let
    (
      (campaign (unwrap! (map-get? campaigns campaign-id) err-not-found))
      (milestone-count (default-to u0 (map-get? campaign-milestone-count campaign-id)))
    )
    (asserts! (is-eq tx-sender (get founder campaign)) err-unauthorized)
    (asserts! (> funding-amount u0) err-invalid-amount)
    (asserts! (get active campaign) err-campaign-closed)

    (map-set milestones
      { campaign-id: campaign-id, milestone-id: milestone-count }
      {
        description: description,
        funding-amount: funding-amount,
        completed: false,
        released: false,
        verifier: verifier
      }
    )
    (map-set campaign-milestone-count campaign-id (+ milestone-count u1))
    (ok milestone-count)
  )
)

;; Invest STX into a campaign
(define-public (invest (campaign-id uint) (amount uint))
  (let
    (
      (campaign (unwrap! (map-get? campaigns campaign-id) err-not-found))
      (current-investment (default-to u0 (map-get? investments { campaign-id: campaign-id, investor: tx-sender })))
    )
    (asserts! (get active campaign) err-campaign-closed)
    (asserts! (> amount u0) err-invalid-amount)

    ;; Transfer STX from investor to contract
    (try! (stx-transfer? amount tx-sender (as-contract tx-sender)))

    ;; Update investment record
    (map-set investments
      { campaign-id: campaign-id, investor: tx-sender }
      (+ current-investment amount)
    )

    ;; Update campaign raised amount
    (map-set campaigns
      campaign-id
      (merge campaign { raised-amount: (+ (get raised-amount campaign) amount) })
    )
    (ok true)
  )
)

;; Mark a milestone as completed (by verifier or founder)
(define-public (complete-milestone (campaign-id uint) (milestone-id uint))
  (let
    (
      (campaign (unwrap! (map-get? campaigns campaign-id) err-not-found))
      (milestone (unwrap! (map-get? milestones { campaign-id: campaign-id, milestone-id: milestone-id }) err-milestone-not-found))
    )
    (asserts! (get active campaign) err-campaign-closed)

    ;; Check if caller is authorized (founder or designated verifier)
    (asserts!
      (or
        (is-eq tx-sender (get founder campaign))
        (match (get verifier milestone)
          verifier-principal (is-eq tx-sender verifier-principal)
          false
        )
      )
      err-unauthorized
    )

    (map-set milestones
      { campaign-id: campaign-id, milestone-id: milestone-id }
      (merge milestone { completed: true })
    )
    (ok true)
  )
)

;; Release funds for a completed milestone
(define-public (release-milestone-funds (campaign-id uint) (milestone-id uint))
  (let
    (
      (campaign (unwrap! (map-get? campaigns campaign-id) err-not-found))
      (milestone (unwrap! (map-get? milestones { campaign-id: campaign-id, milestone-id: milestone-id }) err-milestone-not-found))
      (release-amount (get funding-amount milestone))
    )
    (asserts! (get active campaign) err-campaign-closed)
    (asserts! (get completed milestone) err-milestone-not-completed)
    (asserts! (not (get released milestone)) err-already-released)
    (asserts! (<= (+ (get released-amount campaign) release-amount) (get raised-amount campaign)) err-insufficient-funds)

    ;; Transfer funds from contract to founder
    (try! (as-contract (stx-transfer? release-amount tx-sender (get founder campaign))))

    ;; Update milestone status
    (map-set milestones
      { campaign-id: campaign-id, milestone-id: milestone-id }
      (merge milestone { released: true })
    )

    ;; Update campaign released amount
    (map-set campaigns
      campaign-id
      (merge campaign { released-amount: (+ (get released-amount campaign) release-amount) })
    )
    (ok true)
  )
)

;; Close a campaign (only founder can do this)
(define-public (close-campaign (campaign-id uint))
  (let
    (
      (campaign (unwrap! (map-get? campaigns campaign-id) err-not-found))
    )
    (asserts! (is-eq tx-sender (get founder campaign)) err-unauthorized)
    (asserts! (get active campaign) err-campaign-closed)

    (map-set campaigns
      campaign-id
      (merge campaign { active: false })
    )
    (ok true)
  )
)

;; read only functions

;; Get campaign details
(define-read-only (get-campaign (campaign-id uint))
  (ok (map-get? campaigns campaign-id))
)

;; Get milestone details
(define-read-only (get-milestone (campaign-id uint) (milestone-id uint))
  (ok (map-get? milestones { campaign-id: campaign-id, milestone-id: milestone-id }))
)

;; Get investment amount for a specific investor in a campaign
(define-read-only (get-investment (campaign-id uint) (investor principal))
  (ok (default-to u0 (map-get? investments { campaign-id: campaign-id, investor: investor })))
)

;; Get total milestone count for a campaign
(define-read-only (get-milestone-count (campaign-id uint))
  (ok (default-to u0 (map-get? campaign-milestone-count campaign-id)))
)

;; Get current campaign nonce (total campaigns created)
(define-read-only (get-campaign-nonce)
  (ok (var-get campaign-nonce))
)

;; Check if milestone is completed
(define-read-only (is-milestone-completed (campaign-id uint) (milestone-id uint))
  (match (map-get? milestones { campaign-id: campaign-id, milestone-id: milestone-id })
    milestone (ok (get completed milestone))
    err-milestone-not-found
  )
)

;; Check if milestone funds are released
(define-read-only (is-milestone-released (campaign-id uint) (milestone-id uint))
  (match (map-get? milestones { campaign-id: campaign-id, milestone-id: milestone-id })
    milestone (ok (get released milestone))
    err-milestone-not-found
  )
)
