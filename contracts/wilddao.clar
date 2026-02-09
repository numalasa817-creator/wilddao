;; WildDAO - Tokenized Wildlife Adoption DAO (v1 minimal, corrected)
;; Single-contract implementation with sponsorships and owner-governed management.
;; No cross-contract calls or traits. Uses only core Clarity functionality.

;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;
;; Constants & Error Codes
;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;

(define-constant ERR-NOT-OWNER u100)
(define-constant ERR-NOT-ACTIVE-ANIMAL u110)
(define-constant ERR-INVALID u111)
(define-constant ERR-INSUFFICIENT u112)

;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;
;; Data Variables
;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;

(define-data-var owner principal tx-sender)
(define-data-var animal-count uint u0)
(define-data-var position-count uint u0)

;; Governance knobs (owner-governed in v1)
(define-data-var min-quorum-ustx uint u1000000)
(define-data-var voting-period uint u144)

;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;
;; Data Maps (explicit tuple types)
;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;

(define-map animals
  (tuple (id uint))
  (tuple (name (buff 64))
         (species (buff 64))
         (goal-ustx uint)
         (funded-ustx uint)
         (active bool)))

(define-map positions
  (tuple (id uint))
  (tuple (owner principal)
         (animal-id uint)
         (amount-ustx uint)
         (created-at uint)))

(define-map balances
  (tuple (who principal))
  (tuple (total-ustx uint)))

;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;
;; Internal Helpers
;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;

(define-private (is-owner (who principal))
  (is-eq who (var-get owner)))

(define-private (assert-owner)
  (if (is-owner tx-sender)
      (ok true)
      (err ERR-NOT-OWNER)))

(define-private (get-balance (who principal))
  (default-to u0 (get total-ustx (map-get? balances { who: who }))))

(define-private (add-balance (who principal) (delta uint))
  (let ((prev (get-balance who)))
    (map-set balances { who: who } { total-ustx: (+ prev delta) })
    true))

(define-private (next-animal-id)
  (begin
    (var-set animal-count (+ u1 (var-get animal-count)))
    (var-get animal-count)))

(define-private (next-position-id)
  (begin
    (var-set position-count (+ u1 (var-get position-count)))
    (var-get position-count)))

(define-read-only (contract-principal)
  (as-contract tx-sender))

;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;
;; Administrative
;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;

(define-public (set-owner (new-owner principal))
  (begin
    (try! (assert-owner))
    (var-set owner new-owner)
    (ok true)))

(define-public (set-quorum (new-quorum uint))
  (begin
    (try! (assert-owner))
    (var-set min-quorum-ustx new-quorum)
    (ok true)))

(define-public (set-voting-period (new-period uint))
  (begin
    (try! (assert-owner))
    (var-set voting-period new-period)
    (ok true)))

;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;
;; Animals
;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;

(define-public (add-animal (name (buff 64)) (species (buff 64)) (goal-ustx uint))
  (begin
    (try! (assert-owner))
    (let ((aid (next-animal-id)))
      (map-set animals { id: aid }
        { name: name, species: species, goal-ustx: goal-ustx, funded-ustx: u0, active: true })
      (ok aid))))

(define-public (deactivate-animal (animal-id uint))
  (begin
    (try! (assert-owner))
    (let ((a (map-get? animals { id: animal-id })))
      (match a
        some-a (begin
                 (map-set animals { id: animal-id }
                   { name: (get name some-a),
                     species: (get species some-a),
                     goal-ustx: (get goal-ustx some-a),
                     funded-ustx: (get funded-ustx some-a),
                     active: false })
                 (ok true))
        (err ERR-INVALID)))))

(define-public (set-animal-goal (animal-id uint) (new-goal uint))
  (begin
    (try! (assert-owner))
    (let ((a (map-get? animals { id: animal-id })))
      (match a
        some-a (if (>= new-goal (get funded-ustx some-a))
                    (begin
                      (map-set animals { id: animal-id }
                        { name: (get name some-a),
                          species: (get species some-a),
                          goal-ustx: new-goal,
                          funded-ustx: (get funded-ustx some-a),
                          active: (get active some-a) })
                      (ok true))
                    (err ERR-INVALID))
        (err ERR-INVALID)))))

(define-read-only (get-animal (animal-id uint))
  (map-get? animals { id: animal-id }))

(define-read-only (get-animal-count)
  (ok (var-get animal-count)))

;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;
;; Sponsorships
;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;

(define-public (sponsor (animal-id uint) (amount-ustx uint) (memo (buff 80)))
  (begin
    (if (<= amount-ustx u0)
        (err ERR-INVALID)
        (let ((a (map-get? animals { id: animal-id })))
          (match a
            some-a (if (not (get active some-a))
                        (err ERR-NOT-ACTIVE-ANIMAL)
                        (begin
                          (try! (stx-transfer? amount-ustx tx-sender (as-contract tx-sender)))
                          (let ((pid (next-position-id)))
                            (map-set positions { id: pid }
                              { owner: tx-sender,
                                animal-id: animal-id,
                                amount-ustx: amount-ustx,
                                created-at: u0 })
                            (map-set animals { id: animal-id }
                              { name: (get name some-a),
                                species: (get species some-a),
                                goal-ustx: (get goal-ustx some-a),
                                funded-ustx: (+ (get funded-ustx some-a) amount-ustx),
                                active: (get active some-a) })
                            (add-balance tx-sender amount-ustx)
                            (ok pid))))
            (err ERR-INVALID))))))

(define-read-only (get-position (position-id uint))
  (map-get? positions { id: position-id }))

(define-read-only (get-position-count)
  (ok (var-get position-count)))

(define-read-only (get-sponsored (who principal))
  (ok (get-balance who)))

;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;
;; Read-only summaries
;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;

(define-read-only (get-params)
  { owner: (var-get owner),
    min-quorum-ustx: (var-get min-quorum-ustx),
    voting-period: (var-get voting-period) })

(define-read-only (animal-progress (animal-id uint))
  (let ((a (map-get? animals { id: animal-id })))
    (match a
      some-a (ok { goal: (get goal-ustx some-a), funded: (get funded-ustx some-a), active: (get active some-a) })
      (err ERR-INVALID))))

(define-read-only (contract-balance)
  (let ((self (as-contract tx-sender)))
    (ok (stx-get-balance self))))
