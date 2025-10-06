;; Ecora Smart Contract
;; A comprehensive environmental conservation and carbon offset tracking system

;; Constants
(define-constant contract-admin tx-sender)
(define-constant err-admin-only (err u200))
(define-constant err-not-exists (err u201))
(define-constant err-forbidden (err u202))
(define-constant err-invalid-value (err u203))
(define-constant err-duplicate-entry (err u204))
(define-constant err-invalid-state (err u205))
(define-constant err-balance-too-low (err u206))

;; Data Variables
(define-data-var next-initiative-id uint u1)
(define-data-var next-milestone-id uint u1)
(define-data-var system-locked bool false)
(define-data-var auditor-fee uint u1000000) ;; 1 STX in microSTX

;; Initiative State Enum
(define-constant state-draft u0)
(define-constant state-live u1)
(define-constant state-finished u2)
(define-constant state-certified u3)
(define-constant state-declined u4)

;; Data Maps
(define-map conservation-initiatives
  { initiative-id: uint }
  {
    coordinator: principal,
    name: (string-ascii 100),
    details: (string-ascii 500),
    eco-type: (string-ascii 50),
    goal-amount: uint,
    current-amount: uint,
    state: uint,
    launched-at: uint,
    certified-at: (optional uint),
    auditor: (optional principal)
  }
)

(define-map initiative-milestones
  { initiative-id: uint, milestone-id: uint }
  {
    achievement: (string-ascii 100),
    quantity: uint,
    measurement: (string-ascii 20),
    logged-at: uint,
    certified: bool,
    auditor: (optional principal)
  }
)

(define-map initiative-backers
  { initiative-id: uint, backer: principal }
  {
    contribution: uint,
    backed-at: uint
  }
)

(define-map certified-conservationists
  { conservationist: principal }
  {
    org-name: (string-ascii 100),
    certified-at: uint,
    auditor: principal
  }
)

(define-map eco-profiles
  { eco-user: principal }
  {
    display-name: (string-ascii 100),
    eco-score: uint,
    total-contributed: uint,
    initiatives-launched: uint,
    initiatives-finished: uint
  }
)

;; Authorization Maps
(define-map environmental-auditors
  { auditor: principal }
  { approved: bool }
)

;; Public Functions

;; Launch a new conservation initiative
(define-public (launch-initiative (name (string-ascii 100)) (details (string-ascii 500)) (eco-type (string-ascii 50)) (goal-amount uint))
  (let (
    (initiative-id (var-get next-initiative-id))
    (current-height burn-block-height)
  )
    (asserts! (not (var-get system-locked)) (err u207))
    (asserts! (> goal-amount u0) err-invalid-value)
    
    (map-set conservation-initiatives
      { initiative-id: initiative-id }
      {
        coordinator: tx-sender,
        name: name,
        details: details,
        eco-type: eco-type,
        goal-amount: goal-amount,
        current-amount: u0,
        state: state-draft,
        launched-at: current-height,
        certified-at: none,
        auditor: none
      }
    )
    
    ;; Update eco profile
    (update-eco-profile-initiatives tx-sender)
    
    ;; Increment next initiative ID
    (var-set next-initiative-id (+ initiative-id u1))
    
    (ok initiative-id)
  )
)

;; Support an initiative with funding
(define-public (support-initiative (initiative-id uint) (contribution uint))
  (let (
    (initiative (unwrap! (map-get? conservation-initiatives { initiative-id: initiative-id }) err-not-exists))
    (current-height burn-block-height)
  )
    (asserts! (not (var-get system-locked)) (err u207))
    (asserts! (> contribution u0) err-invalid-value)
    (asserts! (is-eq (get state initiative) state-live) err-invalid-state)
    
    ;; Transfer STX from sender to contract
    (try! (stx-transfer? contribution tx-sender (as-contract tx-sender)))
    
    ;; Update initiative funding
    (map-set conservation-initiatives
      { initiative-id: initiative-id }
      (merge initiative { current-amount: (+ (get current-amount initiative) contribution) })
    )
    
    ;; Record backer
    (map-set initiative-backers
      { initiative-id: initiative-id, backer: tx-sender }
      {
        contribution: (+ contribution (default-to u0 (get contribution (map-get? initiative-backers { initiative-id: initiative-id, backer: tx-sender })))),
        backed-at: current-height
      }
    )
    
    ;; Update eco profile
    (update-eco-profile-contributions tx-sender contribution)
    
    (ok true)
  )
)

;; Log environmental milestone
(define-public (log-milestone (initiative-id uint) (achievement (string-ascii 100)) (quantity uint) (measurement (string-ascii 20)))
  (let (
    (initiative (unwrap! (map-get? conservation-initiatives { initiative-id: initiative-id }) err-not-exists))
    (milestone-id (var-get next-milestone-id))
    (current-height burn-block-height)
  )
    (asserts! (not (var-get system-locked)) (err u207))
    (asserts! (is-eq (get coordinator initiative) tx-sender) err-forbidden)
    (asserts! (>= (get state initiative) state-live) err-invalid-state)
    
    (map-set initiative-milestones
      { initiative-id: initiative-id, milestone-id: milestone-id }
      {
        achievement: achievement,
        quantity: quantity,
        measurement: measurement,
        logged-at: current-height,
        certified: false,
        auditor: none
      }
    )
    
    (var-set next-milestone-id (+ milestone-id u1))
    
    (ok milestone-id)
  )
)

;; Certify milestone (only authorized auditors)
(define-public (certify-milestone (initiative-id uint) (milestone-id uint))
  (let (
    (milestone (unwrap! (map-get? initiative-milestones { initiative-id: initiative-id, milestone-id: milestone-id }) err-not-exists))
    (auditor-status (default-to { approved: false } (map-get? environmental-auditors { auditor: tx-sender })))
  )
    (asserts! (not (var-get system-locked)) (err u207))
    (asserts! (get approved auditor-status) err-forbidden)
    
    (map-set initiative-milestones
      { initiative-id: initiative-id, milestone-id: milestone-id }
      (merge milestone { certified: true, auditor: (some tx-sender) })
    )
    
    (ok true)
  )
)

;; Certify initiative (only authorized auditors)
(define-public (certify-initiative (initiative-id uint))
  (let (
    (initiative (unwrap! (map-get? conservation-initiatives { initiative-id: initiative-id }) err-not-exists))
    (auditor-status (default-to { approved: false } (map-get? environmental-auditors { auditor: tx-sender })))
    (current-height burn-block-height)
  )
    (asserts! (not (var-get system-locked)) (err u207))
    (asserts! (get approved auditor-status) err-forbidden)
    (asserts! (is-eq (get state initiative) state-finished) err-invalid-state)
    
    ;; Pay auditor fee
    (try! (stx-transfer? (var-get auditor-fee) tx-sender (as-contract tx-sender)))
    
    (map-set conservation-initiatives
      { initiative-id: initiative-id }
      (merge initiative { 
        state: state-certified,
        certified-at: (some current-height),
        auditor: (some tx-sender)
      })
    )
    
    ;; Update coordinator's eco score
    (boost-eco-score (get coordinator initiative) u10)
    
    (ok true)
  )
)

;; Make initiative live (coordinator only)
(define-public (make-initiative-live (initiative-id uint))
  (let (
    (initiative (unwrap! (map-get? conservation-initiatives { initiative-id: initiative-id }) err-not-exists))
  )
    (asserts! (not (var-get system-locked)) (err u207))
    (asserts! (is-eq (get coordinator initiative) tx-sender) err-forbidden)
    (asserts! (is-eq (get state initiative) state-draft) err-invalid-state)
    
    (map-set conservation-initiatives
      { initiative-id: initiative-id }
      (merge initiative { state: state-live })
    )
    
    (ok true)
  )
)

;; Mark initiative as finished (coordinator only)
(define-public (finish-initiative (initiative-id uint))
  (let (
    (initiative (unwrap! (map-get? conservation-initiatives { initiative-id: initiative-id }) err-not-exists))
  )
    (asserts! (not (var-get system-locked)) (err u207))
    (asserts! (is-eq (get coordinator initiative) tx-sender) err-forbidden)
    (asserts! (is-eq (get state initiative) state-live) err-invalid-state)
    
    (map-set conservation-initiatives
      { initiative-id: initiative-id }
      (merge initiative { state: state-finished })
    )
    
    ;; Update eco profile
    (update-eco-profile-completion tx-sender)
    
    (ok true)
  )
)

;; Release funds (coordinator only, for finished initiatives)
(define-public (release-funds (initiative-id uint) (amount uint))
  (let (
    (initiative (unwrap! (map-get? conservation-initiatives { initiative-id: initiative-id }) err-not-exists))
  )
    (asserts! (not (var-get system-locked)) (err u207))
    (asserts! (is-eq (get coordinator initiative) tx-sender) err-forbidden)
    (asserts! (>= (get state initiative) state-finished) err-invalid-state)
    (asserts! (<= amount (get current-amount initiative)) err-balance-too-low)
    
    ;; Transfer STX from contract to coordinator
    (try! (as-contract (stx-transfer? amount tx-sender (get coordinator initiative))))
    
    ;; Update current amount
    (map-set conservation-initiatives
      { initiative-id: initiative-id }
      (merge initiative { current-amount: (- (get current-amount initiative) amount) })
    )
    
    (ok true)
  )
)

;; Register eco profile
(define-public (register-eco-profile (display-name (string-ascii 100)))
  (begin
    (asserts! (not (var-get system-locked)) (err u207))
    (asserts! (is-none (map-get? eco-profiles { eco-user: tx-sender })) err-duplicate-entry)
    
    (map-set eco-profiles
      { eco-user: tx-sender }
      {
        display-name: display-name,
        eco-score: u0,
        total-contributed: u0,
        initiatives-launched: u0,
        initiatives-finished: u0
      }
    )
    
    (ok true)
  )
)

;; Admin Functions

;; Approve auditor (contract admin only)
(define-public (approve-auditor (auditor principal))
  (begin
    (asserts! (is-eq tx-sender contract-admin) err-admin-only)
    
    (map-set environmental-auditors
      { auditor: auditor }
      { approved: true }
    )
    
    (ok true)
  )
)

;; Revoke auditor (contract admin only)
(define-public (revoke-auditor (auditor principal))
  (begin
    (asserts! (is-eq tx-sender contract-admin) err-admin-only)
    
    (map-set environmental-auditors
      { auditor: auditor }
      { approved: false }
    )
    
    (ok true)
  )
)

;; Update auditor fee (contract admin only)
(define-public (update-auditor-fee (fee uint))
  (begin
    (asserts! (is-eq tx-sender contract-admin) err-admin-only)
    (var-set auditor-fee fee)
    (ok true)
  )
)

;; Lock/unlock system (contract admin only)
(define-public (toggle-system-lock (locked bool))
  (begin
    (asserts! (is-eq tx-sender contract-admin) err-admin-only)
    (var-set system-locked locked)
    (ok true)
  )
)

;; Private Functions

;; Update eco profile for new initiative
(define-private (update-eco-profile-initiatives (eco-user principal))
  (let (
    (profile (default-to { display-name: "", eco-score: u0, total-contributed: u0, initiatives-launched: u0, initiatives-finished: u0 } 
                        (map-get? eco-profiles { eco-user: eco-user })))
  )
    (map-set eco-profiles
      { eco-user: eco-user }
      (merge profile { initiatives-launched: (+ (get initiatives-launched profile) u1) })
    )
  )
)

;; Update eco profile for contributions
(define-private (update-eco-profile-contributions (eco-user principal) (amount uint))
  (let (
    (profile (default-to { display-name: "", eco-score: u0, total-contributed: u0, initiatives-launched: u0, initiatives-finished: u0 } 
                        (map-get? eco-profiles { eco-user: eco-user })))
  )
    (map-set eco-profiles
      { eco-user: eco-user }
      (merge profile { 
        total-contributed: (+ (get total-contributed profile) amount),
        eco-score: (+ (get eco-score profile) u1)
      })
    )
  )
)

;; Update eco profile for completion
(define-private (update-eco-profile-completion (eco-user principal))
  (let (
    (profile (default-to { display-name: "", eco-score: u0, total-contributed: u0, initiatives-launched: u0, initiatives-finished: u0 } 
                        (map-get? eco-profiles { eco-user: eco-user })))
  )
    (map-set eco-profiles
      { eco-user: eco-user }
      (merge profile { 
        initiatives-finished: (+ (get initiatives-finished profile) u1),
        eco-score: (+ (get eco-score profile) u5)
      })
    )
  )
)

;; Boost eco score
(define-private (boost-eco-score (eco-user principal) (points uint))
  (let (
    (profile (default-to { display-name: "", eco-score: u0, total-contributed: u0, initiatives-launched: u0, initiatives-finished: u0 } 
                        (map-get? eco-profiles { eco-user: eco-user })))
  )
    (map-set eco-profiles
      { eco-user: eco-user }
      (merge profile { eco-score: (+ (get eco-score profile) points) })
    )
  )
)

;; Read-only Functions

;; Get initiative details
(define-read-only (get-initiative (initiative-id uint))
  (map-get? conservation-initiatives { initiative-id: initiative-id })
)

;; Get initiative milestone
(define-read-only (get-milestone (initiative-id uint) (milestone-id uint))
  (map-get? initiative-milestones { initiative-id: initiative-id, milestone-id: milestone-id })
)

;; Get backer contribution
(define-read-only (get-backer-contribution (initiative-id uint) (backer principal))
  (map-get? initiative-backers { initiative-id: initiative-id, backer: backer })
)

;; Get eco profile
(define-read-only (get-eco-profile (eco-user principal))
  (map-get? eco-profiles { eco-user: eco-user })
)

;; Check if auditor is approved
(define-read-only (is-approved-auditor (auditor principal))
  (default-to false (get approved (map-get? environmental-auditors { auditor: auditor })))
)

;; Get system statistics
(define-read-only (get-system-stats)
  {
    total-initiatives: (- (var-get next-initiative-id) u1),
    total-milestones: (- (var-get next-milestone-id) u1),
    auditor-fee: (var-get auditor-fee),
    system-locked: (var-get system-locked)
  }
)

;; Get contract reserves
(define-read-only (get-contract-reserves)
  (stx-get-balance (as-contract tx-sender))
)