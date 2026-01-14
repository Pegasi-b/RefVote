;; title: RefVote
;; version: 1.0.0
;; summary: On-chain referendum contract for public ballot measures and constitutional amendments
;; description: Enables public ballot measures and constitutional amendment voting through
;;              oracle-verified eligibility and unanimous aggregation logic

;; traits
;;

;; token definitions
;;

;; constants
(define-constant CONTRACT-OWNER tx-sender)

;; Error codes
(define-constant ERR-NOT-AUTHORIZED (err u100))
(define-constant ERR-REFERENDUM-NOT-FOUND (err u101))
(define-constant ERR-REFERENDUM-CLOSED (err u102))
(define-constant ERR-ALREADY-VOTED (err u103))
(define-constant ERR-NOT-ELIGIBLE (err u104))
(define-constant ERR-INVALID-REFERENDUM-TYPE (err u105))
(define-constant ERR-REFERENDUM-NOT-ENDED (err u106))
(define-constant ERR-ALREADY-FINALIZED (err u107))
(define-constant ERR-INVALID-VOTE-OPTION (err u108))
(define-constant ERR-ORACLE-NOT-SET (err u109))
(define-constant ERR-INVALID-TITLE (err u110))
(define-constant ERR-INVALID-DURATION (err u111))

;; Referendum types
(define-constant REFERENDUM-TYPE-BALLOT u1)
(define-constant REFERENDUM-TYPE-AMENDMENT u2)

;; Vote options
(define-constant VOTE-YES u1)
(define-constant VOTE-NO u2)
(define-constant VOTE-ABSTAIN u3)

;; data vars
(define-data-var referendum-counter uint u0)
(define-data-var oracle-address (optional principal) none)

;; data maps

;; Referendum details
(define-map referendums
  { referendum-id: uint }
  {
    title: (string-ascii 100),
    description: (string-ascii 500),
    referendum-type: uint,
    creator: principal,
    start-block: uint,
    end-block: uint,
    is-finalized: bool,
    total-yes: uint,
    total-no: uint,
    total-abstain: uint,
    unanimous-required: bool,
    passed: bool
  }
)

;; Voter eligibility (set by oracle)
(define-map voter-eligibility
  { voter: principal, referendum-id: uint }
  { eligible: bool, verified-at: uint }
)

;; Vote records
(define-map votes
  { voter: principal, referendum-id: uint }
  { vote-option: uint, voted-at: uint }
)

;; public functions

;; Set the oracle address (only contract owner)
(define-public (set-oracle (oracle principal))
  (begin
    (asserts! (is-eq tx-sender CONTRACT-OWNER) ERR-NOT-AUTHORIZED)
    (var-set oracle-address (some oracle))
    (ok true)
  )
)

;; Create a new referendum (ballot measure)
(define-public (create-ballot-measure
  (title (string-ascii 100))
  (description (string-ascii 500))
  (duration uint)
  (unanimous-required bool)
)
  (let
    (
      (referendum-id (+ (var-get referendum-counter) u1))
      (start-block stacks-block-height)
      (end-block (+ stacks-block-height duration))
    )
    (asserts! (> (len title) u0) ERR-INVALID-TITLE)
    (asserts! (> duration u0) ERR-INVALID-DURATION)
    (map-set referendums
      { referendum-id: referendum-id }
      {
        title: title,
        description: description,
        referendum-type: REFERENDUM-TYPE-BALLOT,
        creator: tx-sender,
        start-block: start-block,
        end-block: end-block,
        is-finalized: false,
        total-yes: u0,
        total-no: u0,
        total-abstain: u0,
        unanimous-required: unanimous-required,
        passed: false
      }
    )
    (var-set referendum-counter referendum-id)
    (ok referendum-id)
  )
)

;; Create a constitutional amendment referendum
(define-public (create-amendment-referendum
  (title (string-ascii 100))
  (description (string-ascii 500))
  (duration uint)
)
  (let
    (
      (referendum-id (+ (var-get referendum-counter) u1))
      (start-block stacks-block-height)
      (end-block (+ stacks-block-height duration))
    )
    (asserts! (> (len title) u0) ERR-INVALID-TITLE)
    (asserts! (> duration u0) ERR-INVALID-DURATION)
    ;; Constitutional amendments always require unanimous approval
    (map-set referendums
      { referendum-id: referendum-id }
      {
        title: title,
        description: description,
        referendum-type: REFERENDUM-TYPE-AMENDMENT,
        creator: tx-sender,
        start-block: start-block,
        end-block: end-block,
        is-finalized: false,
        total-yes: u0,
        total-no: u0,
        total-abstain: u0,
        unanimous-required: true,
        passed: false
      }
    )
    (var-set referendum-counter referendum-id)
    (ok referendum-id)
  )
)

;; Oracle function to verify voter eligibility
(define-public (verify-voter-eligibility (voter principal) (referendum-id uint))
  (let
    (
      (oracle (var-get oracle-address))
    )
    (asserts! (is-some oracle) ERR-ORACLE-NOT-SET)
    (asserts! (is-eq tx-sender (unwrap-panic oracle)) ERR-NOT-AUTHORIZED)
    (asserts! (is-some (map-get? referendums { referendum-id: referendum-id })) ERR-REFERENDUM-NOT-FOUND)
    (map-set voter-eligibility
      { voter: voter, referendum-id: referendum-id }
      { eligible: true, verified-at: stacks-block-height }
    )
    (ok true)
  )
)

;; Oracle function to revoke voter eligibility
(define-public (revoke-voter-eligibility (voter principal) (referendum-id uint))
  (let
    (
      (oracle (var-get oracle-address))
    )
    (asserts! (is-some oracle) ERR-ORACLE-NOT-SET)
    (asserts! (is-eq tx-sender (unwrap-panic oracle)) ERR-NOT-AUTHORIZED)
    (asserts! (is-some (map-get? referendums { referendum-id: referendum-id })) ERR-REFERENDUM-NOT-FOUND)
    (map-set voter-eligibility
      { voter: voter, referendum-id: referendum-id }
      { eligible: false, verified-at: stacks-block-height }
    )
    (ok true)
  )
)

;; Cast a vote on a referendum
(define-public (cast-vote (referendum-id uint) (vote-option uint))
  (let
    (
      (referendum (unwrap! (map-get? referendums { referendum-id: referendum-id }) ERR-REFERENDUM-NOT-FOUND))
      (eligibility (map-get? voter-eligibility { voter: tx-sender, referendum-id: referendum-id }))
      (existing-vote (map-get? votes { voter: tx-sender, referendum-id: referendum-id }))
    )
    ;; Check referendum is still active
    (asserts! (>= stacks-block-height (get start-block referendum)) ERR-REFERENDUM-CLOSED)
    (asserts! (<= stacks-block-height (get end-block referendum)) ERR-REFERENDUM-CLOSED)
    (asserts! (not (get is-finalized referendum)) ERR-REFERENDUM-CLOSED)

    ;; Check voter hasn't already voted
    (asserts! (is-none existing-vote) ERR-ALREADY-VOTED)

    ;; Check voter is eligible (oracle-verified)
    (asserts! (is-some eligibility) ERR-NOT-ELIGIBLE)
    (asserts! (get eligible (unwrap-panic eligibility)) ERR-NOT-ELIGIBLE)

    ;; Validate vote option
    (asserts! (or (is-eq vote-option VOTE-YES) (is-eq vote-option VOTE-NO) (is-eq vote-option VOTE-ABSTAIN)) ERR-INVALID-VOTE-OPTION)

    ;; Record the vote
    (map-set votes
      { voter: tx-sender, referendum-id: referendum-id }
      { vote-option: vote-option, voted-at: stacks-block-height }
    )

    ;; Update vote tallies
    (map-set referendums
      { referendum-id: referendum-id }
      (merge referendum {
        total-yes: (if (is-eq vote-option VOTE-YES) (+ (get total-yes referendum) u1) (get total-yes referendum)),
        total-no: (if (is-eq vote-option VOTE-NO) (+ (get total-no referendum) u1) (get total-no referendum)),
        total-abstain: (if (is-eq vote-option VOTE-ABSTAIN) (+ (get total-abstain referendum) u1) (get total-abstain referendum))
      })
    )

    (ok true)
  )
)

;; Finalize a referendum after voting period ends
(define-public (finalize-referendum (referendum-id uint))
  (let
    (
      (referendum (unwrap! (map-get? referendums { referendum-id: referendum-id }) ERR-REFERENDUM-NOT-FOUND))
      (total-votes (+ (+ (get total-yes referendum) (get total-no referendum)) (get total-abstain referendum)))
      (passed (calculate-result
        (get total-yes referendum)
        (get total-no referendum)
        (get unanimous-required referendum)
      ))
    )
    ;; Check voting period has ended
    (asserts! (> stacks-block-height (get end-block referendum)) ERR-REFERENDUM-NOT-ENDED)

    ;; Check not already finalized
    (asserts! (not (get is-finalized referendum)) ERR-ALREADY-FINALIZED)

    ;; Update referendum with final result
    (map-set referendums
      { referendum-id: referendum-id }
      (merge referendum {
        is-finalized: true,
        passed: passed
      })
    )

    (ok passed)
  )
)

;; read only functions

;; Get referendum details
(define-read-only (get-referendum (referendum-id uint))
  (map-get? referendums { referendum-id: referendum-id })
)

;; Get voter eligibility status
(define-read-only (get-voter-eligibility (voter principal) (referendum-id uint))
  (map-get? voter-eligibility { voter: voter, referendum-id: referendum-id })
)

;; Get a voter's vote on a referendum
(define-read-only (get-vote (voter principal) (referendum-id uint))
  (map-get? votes { voter: voter, referendum-id: referendum-id })
)

;; Check if a voter has voted on a referendum
(define-read-only (has-voted (voter principal) (referendum-id uint))
  (is-some (map-get? votes { voter: voter, referendum-id: referendum-id }))
)

;; Check if a voter is eligible for a referendum
(define-read-only (is-eligible (voter principal) (referendum-id uint))
  (match (map-get? voter-eligibility { voter: voter, referendum-id: referendum-id })
    eligibility (get eligible eligibility)
    false
  )
)

;; Get the current referendum count
(define-read-only (get-referendum-count)
  (var-get referendum-counter)
)

;; Get the oracle address
(define-read-only (get-oracle)
  (var-get oracle-address)
)

;; Check if a referendum is currently active
(define-read-only (is-referendum-active (referendum-id uint))
  (match (map-get? referendums { referendum-id: referendum-id })
    referendum (and
      (>= stacks-block-height (get start-block referendum))
      (<= stacks-block-height (get end-block referendum))
      (not (get is-finalized referendum))
    )
    false
  )
)

;; Get vote tallies for a referendum
(define-read-only (get-vote-tallies (referendum-id uint))
  (match (map-get? referendums { referendum-id: referendum-id })
    referendum (some {
      yes: (get total-yes referendum),
      no: (get total-no referendum),
      abstain: (get total-abstain referendum),
      total: (+ (+ (get total-yes referendum) (get total-no referendum)) (get total-abstain referendum))
    })
    none
  )
)

;; Check if referendum requires unanimous approval
(define-read-only (requires-unanimous (referendum-id uint))
  (match (map-get? referendums { referendum-id: referendum-id })
    referendum (get unanimous-required referendum)
    false
  )
)

;; private functions

;; Calculate if a referendum passed based on voting rules
(define-private (calculate-result (yes-votes uint) (no-votes uint) (unanimous bool))
  (if unanimous
    ;; Unanimous: all votes must be yes (no 'no' votes allowed)
    (and (> yes-votes u0) (is-eq no-votes u0))
    ;; Simple majority: more yes than no
    (> yes-votes no-votes)
  )
)
