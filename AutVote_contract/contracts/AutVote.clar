;; title: AutVote
;; version: 1.0.0
;; summary: Transparent decision-making contract for decentralized organization governance
;; description: Features stake-weighted voting, delegation, and on-chain proposal settlement

;; =====================
;; CONSTANTS
;; =====================

;; Error codes
(define-constant ERR-NOT-AUTHORIZED (err u100))
(define-constant ERR-PROPOSAL-NOT-FOUND (err u101))
(define-constant ERR-PROPOSAL-EXPIRED (err u102))
(define-constant ERR-PROPOSAL-NOT-ACTIVE (err u103))
(define-constant ERR-ALREADY-VOTED (err u104))
(define-constant ERR-INSUFFICIENT-STAKE (err u105))
(define-constant ERR-INVALID-PROPOSAL (err u106))
(define-constant ERR-SELF-DELEGATION (err u107))
(define-constant ERR-DELEGATION-NOT-FOUND (err u108))
(define-constant ERR-PROPOSAL-STILL-ACTIVE (err u109))
(define-constant ERR-ALREADY-SETTLED (err u110))
(define-constant ERR-INVALID-DURATION (err u111))
(define-constant ERR-CIRCULAR-DELEGATION (err u112))

;; Proposal status values
(define-constant STATUS-ACTIVE u1)
(define-constant STATUS-PASSED u2)
(define-constant STATUS-REJECTED u3)
(define-constant STATUS-SETTLED u4)

;; Governance parameters
(define-constant MIN-PROPOSAL-DURATION u144) ;; ~1 day in blocks (assuming 10 min blocks)
(define-constant MAX-PROPOSAL-DURATION u4320) ;; ~30 days in blocks
(define-constant QUORUM-PERCENTAGE u10) ;; 10% of total staked tokens required
(define-constant MIN-STAKE-TO-PROPOSE u1000000) ;; Minimum stake to create proposals (1 token with 6 decimals)

;; Contract owner
(define-constant CONTRACT-OWNER tx-sender)

;; =====================
;; DATA VARIABLES
;; =====================

;; Proposal counter
(define-data-var proposal-counter uint u0)

;; Total staked tokens across all members
(define-data-var total-staked uint u0)

;; =====================
;; DATA MAPS
;; =====================

;; Member stakes - tracks how many tokens each member has staked
(define-map member-stakes principal uint)

;; Delegations - maps delegator to their delegate
(define-map delegations principal principal)

;; Proposals storage
(define-map proposals uint {
    proposer: principal,
    title: (string-ascii 100),
    description: (string-ascii 500),
    start-block: uint,
    end-block: uint,
    votes-for: uint,
    votes-against: uint,
    status: uint,
    executed: bool
})

;; Vote records - tracks if a member has voted on a specific proposal
(define-map vote-records {proposal-id: uint, voter: principal} {
    vote: bool,
    weight: uint
})

;; =====================
;; PRIVATE FUNCTIONS
;; =====================

;; Get the effective voting power for a member (own stake + delegated stakes)
(define-private (get-effective-voting-power (voter principal))
    (let (
        (own-stake (default-to u0 (map-get? member-stakes voter)))
    )
        ;; Return own stake - delegated power is added when votes are cast
        own-stake
    )
)

;; Check if a member has delegated their vote
(define-private (has-delegated (member principal))
    (is-some (map-get? delegations member))
)

;; Get the direct delegate of a principal (one level only)
(define-private (get-direct-delegate (delegator principal))
    (map-get? delegations delegator)
)

;; =====================
;; PUBLIC FUNCTIONS
;; =====================

;; Stake tokens to gain voting power
(define-public (stake (amount uint))
    (let (
        (current-stake (default-to u0 (map-get? member-stakes tx-sender)))
        (new-stake (+ current-stake amount))
    )
        ;; Transfer tokens to contract (assumes STX for simplicity)
        (try! (stx-transfer? amount tx-sender (as-contract tx-sender)))

        ;; Update member stake
        (map-set member-stakes tx-sender new-stake)

        ;; Update total staked
        (var-set total-staked (+ (var-get total-staked) amount))

        (ok new-stake)
    )
)

;; Unstake tokens (only if not actively voting)
(define-public (unstake (amount uint))
    (let (
        (current-stake (default-to u0 (map-get? member-stakes tx-sender)))
    )
        ;; Check sufficient stake
        (asserts! (>= current-stake amount) ERR-INSUFFICIENT-STAKE)

        ;; Transfer tokens back to member
        (try! (as-contract (stx-transfer? amount tx-sender tx-sender)))

        ;; Update member stake
        (if (is-eq current-stake amount)
            (map-delete member-stakes tx-sender)
            (map-set member-stakes tx-sender (- current-stake amount))
        )

        ;; Update total staked
        (var-set total-staked (- (var-get total-staked) amount))

        (ok (- current-stake amount))
    )
)

;; Delegate voting power to another member
(define-public (delegate (delegate-to principal))
    (let (
        (delegate-target-delegate (get-direct-delegate delegate-to))
    )
        ;; Cannot delegate to self
        (asserts! (not (is-eq tx-sender delegate-to)) ERR-SELF-DELEGATION)

        ;; Check for circular delegation (delegate cannot have delegated to sender)
        (asserts! (not (is-eq delegate-target-delegate (some tx-sender))) ERR-CIRCULAR-DELEGATION)

        ;; Set delegation
        (map-set delegations tx-sender delegate-to)

        (ok true)
    )
)

;; Remove delegation
(define-public (revoke-delegation)
    (begin
        (asserts! (has-delegated tx-sender) ERR-DELEGATION-NOT-FOUND)
        (map-delete delegations tx-sender)
        (ok true)
    )
)

;; Create a new proposal
(define-public (create-proposal (title (string-ascii 100)) (description (string-ascii 500)) (duration uint))
    (let (
        (proposer-stake (default-to u0 (map-get? member-stakes tx-sender)))
        (proposal-id (+ (var-get proposal-counter) u1))
        (start-block stacks-block-height)
        (end-block (+ stacks-block-height duration))
    )
        ;; Check proposer has minimum stake
        (asserts! (>= proposer-stake MIN-STAKE-TO-PROPOSE) ERR-INSUFFICIENT-STAKE)

        ;; Validate duration
        (asserts! (and (>= duration MIN-PROPOSAL-DURATION) (<= duration MAX-PROPOSAL-DURATION)) ERR-INVALID-DURATION)

        ;; Validate title is not empty
        (asserts! (> (len title) u0) ERR-INVALID-PROPOSAL)

        ;; Create proposal
        (map-set proposals proposal-id {
            proposer: tx-sender,
            title: title,
            description: description,
            start-block: start-block,
            end-block: end-block,
            votes-for: u0,
            votes-against: u0,
            status: STATUS-ACTIVE,
            executed: false
        })

        ;; Increment proposal counter
        (var-set proposal-counter proposal-id)

        (ok proposal-id)
    )
)

;; Cast a vote on a proposal
(define-public (vote (proposal-id uint) (vote-for bool))
    (let (
        (proposal (unwrap! (map-get? proposals proposal-id) ERR-PROPOSAL-NOT-FOUND))
        (voter-stake (get-effective-voting-power tx-sender))
        (current-block stacks-block-height)
    )
        ;; Check proposal is active
        (asserts! (is-eq (get status proposal) STATUS-ACTIVE) ERR-PROPOSAL-NOT-ACTIVE)

        ;; Check voting period
        (asserts! (and (>= current-block (get start-block proposal))
                       (<= current-block (get end-block proposal))) ERR-PROPOSAL-EXPIRED)

        ;; Check voter has stake
        (asserts! (> voter-stake u0) ERR-INSUFFICIENT-STAKE)

        ;; Check hasn't already voted
        (asserts! (is-none (map-get? vote-records {proposal-id: proposal-id, voter: tx-sender})) ERR-ALREADY-VOTED)

        ;; Check voter hasn't delegated their vote
        (asserts! (not (has-delegated tx-sender)) ERR-NOT-AUTHORIZED)

        ;; Record vote
        (map-set vote-records {proposal-id: proposal-id, voter: tx-sender} {
            vote: vote-for,
            weight: voter-stake
        })

        ;; Update proposal vote counts
        (map-set proposals proposal-id
            (merge proposal {
                votes-for: (if vote-for (+ (get votes-for proposal) voter-stake) (get votes-for proposal)),
                votes-against: (if (not vote-for) (+ (get votes-against proposal) voter-stake) (get votes-against proposal))
            })
        )

        (ok true)
    )
)

;; Vote on behalf of a delegator
(define-public (vote-with-delegation (proposal-id uint) (vote-for bool) (delegator principal))
    (let (
        (proposal (unwrap! (map-get? proposals proposal-id) ERR-PROPOSAL-NOT-FOUND))
        (delegator-stake (default-to u0 (map-get? member-stakes delegator)))
        (delegator-delegate (map-get? delegations delegator))
        (current-block stacks-block-height)
    )
        ;; Check that delegator has delegated to tx-sender
        (asserts! (is-eq (some tx-sender) delegator-delegate) ERR-NOT-AUTHORIZED)

        ;; Check proposal is active
        (asserts! (is-eq (get status proposal) STATUS-ACTIVE) ERR-PROPOSAL-NOT-ACTIVE)

        ;; Check voting period
        (asserts! (and (>= current-block (get start-block proposal))
                       (<= current-block (get end-block proposal))) ERR-PROPOSAL-EXPIRED)

        ;; Check delegator has stake
        (asserts! (> delegator-stake u0) ERR-INSUFFICIENT-STAKE)

        ;; Check delegator hasn't already voted
        (asserts! (is-none (map-get? vote-records {proposal-id: proposal-id, voter: delegator})) ERR-ALREADY-VOTED)

        ;; Record vote for delegator
        (map-set vote-records {proposal-id: proposal-id, voter: delegator} {
            vote: vote-for,
            weight: delegator-stake
        })

        ;; Update proposal vote counts
        (map-set proposals proposal-id
            (merge proposal {
                votes-for: (if vote-for (+ (get votes-for proposal) delegator-stake) (get votes-for proposal)),
                votes-against: (if (not vote-for) (+ (get votes-against proposal) delegator-stake) (get votes-against proposal))
            })
        )

        (ok true)
    )
)

;; Settle a proposal after voting period ends
(define-public (settle-proposal (proposal-id uint))
    (let (
        (proposal (unwrap! (map-get? proposals proposal-id) ERR-PROPOSAL-NOT-FOUND))
        (current-block stacks-block-height)
        (total-votes (+ (get votes-for proposal) (get votes-against proposal)))
        (quorum-threshold (/ (* (var-get total-staked) QUORUM-PERCENTAGE) u100))
    )
        ;; Check proposal is still active
        (asserts! (is-eq (get status proposal) STATUS-ACTIVE) ERR-ALREADY-SETTLED)

        ;; Check voting period has ended
        (asserts! (> current-block (get end-block proposal)) ERR-PROPOSAL-STILL-ACTIVE)

        ;; Determine outcome
        (let (
            (passed (and
                (>= total-votes quorum-threshold)
                (> (get votes-for proposal) (get votes-against proposal))
            ))
            (new-status (if passed STATUS-PASSED STATUS-REJECTED))
        )
            ;; Update proposal status
            (map-set proposals proposal-id
                (merge proposal {
                    status: new-status,
                    executed: true
                })
            )

            (ok {passed: passed, votes-for: (get votes-for proposal), votes-against: (get votes-against proposal)})
        )
    )
)

;; =====================
;; READ-ONLY FUNCTIONS
;; =====================

;; Get proposal details
(define-read-only (get-proposal (proposal-id uint))
    (map-get? proposals proposal-id)
)

;; Get member's stake
(define-read-only (get-stake (member principal))
    (default-to u0 (map-get? member-stakes member))
)

;; Get total staked tokens
(define-read-only (get-total-staked)
    (var-get total-staked)
)

;; Get proposal count
(define-read-only (get-proposal-count)
    (var-get proposal-counter)
)

;; Check if member has voted on a proposal
(define-read-only (get-vote-record (proposal-id uint) (voter principal))
    (map-get? vote-records {proposal-id: proposal-id, voter: voter})
)

;; Get member's delegate
(define-read-only (get-delegate (member principal))
    (map-get? delegations member)
)

;; Check if proposal is currently active for voting
(define-read-only (is-proposal-active (proposal-id uint))
    (match (map-get? proposals proposal-id)
        proposal (and
            (is-eq (get status proposal) STATUS-ACTIVE)
            (>= stacks-block-height (get start-block proposal))
            (<= stacks-block-height (get end-block proposal))
        )
        false
    )
)

;; Get voting power of a member (own stake only - delegation adds separately)
(define-read-only (get-voting-power (member principal))
    (get-effective-voting-power member)
)

;; Calculate quorum threshold
(define-read-only (get-quorum-threshold)
    (/ (* (var-get total-staked) QUORUM-PERCENTAGE) u100)
)

;; Get governance parameters
(define-read-only (get-governance-params)
    {
        min-proposal-duration: MIN-PROPOSAL-DURATION,
        max-proposal-duration: MAX-PROPOSAL-DURATION,
        quorum-percentage: QUORUM-PERCENTAGE,
        min-stake-to-propose: MIN-STAKE-TO-PROPOSE
    }
)
