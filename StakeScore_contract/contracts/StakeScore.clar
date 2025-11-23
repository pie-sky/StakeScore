;; title: StakeScore
;; version: 1.0.0
;; summary: Staking behavior reputation oracle tracking commitment duration, early withdrawal penalties, and compound participation
;; description: This contract implements a reputation system that scores staking behavior based on commitment duration,
;;              early withdrawal penalties, and compound participation with time-lock weighted scoring.

;; traits
;;

;; token definitions
;;

;; constants
;;

;; Error codes
(define-constant ERR_UNAUTHORIZED (err u100))
(define-constant ERR_ALREADY_STAKED (err u101))
(define-constant ERR_NOT_STAKED (err u102))
(define-constant ERR_INVALID_AMOUNT (err u103))
(define-constant ERR_INVALID_DURATION (err u104))
(define-constant ERR_EARLY_WITHDRAWAL (err u105))
(define-constant ERR_INSUFFICIENT_BALANCE (err u106))

;; Contract owner
(define-constant CONTRACT_OWNER tx-sender)

;; Scoring parameters
(define-constant BASE_SCORE u100)
(define-constant EARLY_WITHDRAWAL_PENALTY_PERCENT u20) ;; 20% penalty
(define-constant COMPOUND_BONUS_PERCENT u10) ;; 10% bonus per compound
(define-constant TIME_WEIGHT_MULTIPLIER u5) ;; Points per block committed

;; Minimum stake amount and duration
(define-constant MIN_STAKE_AMOUNT u1000000) ;; 1 STX in micro-STX
(define-constant MIN_COMMITMENT_BLOCKS u144) ;; ~1 day

;; data vars
;;

;; Total staked across all users
(define-data-var total-staked uint u0)

;; data maps
;;

;; Stake position tracking
(define-map stakes
    principal
    {
        amount: uint,
        start-block: uint,
        commitment-blocks: uint,
        compound-count: uint,
        total-commitment-time: uint
    }
)

;; Reputation score tracking
(define-map reputation-scores
    principal
    {
        score: uint,
        total-stakes: uint,
        early-withdrawals: uint,
        successful-completions: uint,
        last-updated: uint
    }
)

;; Stake history for analytics
(define-map stake-history
    { user: principal, stake-id: uint }
    {
        amount: uint,
        duration: uint,
        completed: bool,
        early-withdrawal: bool,
        compound-count: uint,
        final-score: uint
    }
)

;; Track stake history count per user
(define-map user-stake-count principal uint)

;; public functions
;;

;; Create a new stake with commitment duration
(define-public (stake (amount uint) (commitment-blocks uint))
    (let
        (
            (staker tx-sender)
        )
        ;; Validations
        (asserts! (>= amount MIN_STAKE_AMOUNT) ERR_INVALID_AMOUNT)
        (asserts! (>= commitment-blocks MIN_COMMITMENT_BLOCKS) ERR_INVALID_DURATION)
        (asserts! (is-none (map-get? stakes staker)) ERR_ALREADY_STAKED)

        ;; Transfer STX to contract
        (try! (stx-transfer? amount staker (as-contract tx-sender)))

        ;; Create stake position
        (map-set stakes staker {
            amount: amount,
            start-block: stacks-block-height,
            commitment-blocks: commitment-blocks,
            compound-count: u0,
            total-commitment-time: u0
        })

        ;; Initialize reputation if first time
        (if (is-none (map-get? reputation-scores staker))
            (map-set reputation-scores staker {
                score: BASE_SCORE,
                total-stakes: u1,
                early-withdrawals: u0,
                successful-completions: u0,
                last-updated: stacks-block-height
            })
            (map-set reputation-scores staker
                (merge (unwrap-panic (map-get? reputation-scores staker))
                    { total-stakes: (+ (get total-stakes (unwrap-panic (map-get? reputation-scores staker))) u1) }
                )
            )
        )

        ;; Update total staked
        (var-set total-staked (+ (var-get total-staked) amount))

        (ok true)
    )
)

;; Compound existing stake (resets commitment, adds bonus)
(define-public (compound-stake)
    (let
        (
            (staker tx-sender)
            (stake-data (unwrap! (map-get? stakes staker) ERR_NOT_STAKED))
            (time-elapsed (- stacks-block-height (get start-block stake-data)))
        )
        ;; Update stake with compound
        (map-set stakes staker {
            amount: (get amount stake-data),
            start-block: stacks-block-height,
            commitment-blocks: (get commitment-blocks stake-data),
            compound-count: (+ (get compound-count stake-data) u1),
            total-commitment-time: (+ (get total-commitment-time stake-data) time-elapsed)
        })

        ;; Update reputation score with compound bonus
        (try! (update-reputation-score staker false true))

        (ok true)
    )
)

;; Withdraw stake
(define-public (withdraw)
    (let
        (
            (staker tx-sender)
            (stake-data (unwrap! (map-get? stakes staker) ERR_NOT_STAKED))
            (commitment-end (+ (get start-block stake-data) (get commitment-blocks stake-data)))
            (is-early (< stacks-block-height commitment-end))
            (time-staked (- stacks-block-height (get start-block stake-data)))
            (total-time (+ (get total-commitment-time stake-data) time-staked))
        )
        ;; Calculate withdrawal amount (with penalty if early)
        (let
            (
                (withdrawal-amount
                    (if is-early
                        (- (get amount stake-data)
                           (/ (* (get amount stake-data) EARLY_WITHDRAWAL_PENALTY_PERCENT) u100))
                        (get amount stake-data)
                    )
                )
            )
            ;; Transfer STX back to staker
            (try! (as-contract (stx-transfer? withdrawal-amount tx-sender staker)))

            ;; Record stake history
            (try! (record-stake-history staker stake-data is-early total-time))

            ;; Update reputation score
            (try! (update-reputation-score staker is-early false))

            ;; Remove stake
            (map-delete stakes staker)

            ;; Update total staked
            (var-set total-staked (- (var-get total-staked) (get amount stake-data)))

            (ok withdrawal-amount)
        )
    )
)

;; read only functions
;;

;; Get stake information for a user
(define-read-only (get-stake (user principal))
    (map-get? stakes user)
)

;; Get reputation score for a user
(define-read-only (get-reputation (user principal))
    (map-get? reputation-scores user)
)

;; Calculate current reputation score
(define-read-only (calculate-current-score (user principal))
    (let
        (
            (stake-data (map-get? stakes user))
            (rep-data (map-get? reputation-scores user))
        )
        (if (and (is-some stake-data) (is-some rep-data))
            (let
                (
                    (stake-info (unwrap-panic stake-data))
                    (rep (unwrap-panic rep-data))
                    (time-staked (- stacks-block-height (get start-block stake-info)))
                    (total-time (+ (get total-commitment-time stake-info) time-staked))

                    ;; Calculate time-weighted score
                    (time-score (* total-time TIME_WEIGHT_MULTIPLIER))

                    ;; Calculate compound bonus
                    (compound-bonus (* (get compound-count stake-info) COMPOUND_BONUS_PERCENT))

                    ;; Calculate penalty factor from early withdrawals
                    (penalty-factor
                        (if (> (get early-withdrawals rep) u0)
                            (* (get early-withdrawals rep) EARLY_WITHDRAWAL_PENALTY_PERCENT)
                            u0
                        )
                    )

                    ;; Base score from reputation
                    (base (get score rep))
                )
                (ok {
                    total-score: (+ (+ base time-score) compound-bonus),
                    time-contribution: time-score,
                    compound-contribution: compound-bonus,
                    penalty-applied: penalty-factor,
                    base-score: base
                })
            )
            (ok {
                total-score: BASE_SCORE,
                time-contribution: u0,
                compound-contribution: u0,
                penalty-applied: u0,
                base-score: BASE_SCORE
            })
        )
    )
)

;; Get stake history for a user
(define-read-only (get-stake-history (user principal) (stake-id uint))
    (map-get? stake-history { user: user, stake-id: stake-id })
)

;; Get total number of stakes for a user
(define-read-only (get-user-stake-count (user principal))
    (default-to u0 (map-get? user-stake-count user))
)

;; Get total staked in contract
(define-read-only (get-total-staked)
    (ok (var-get total-staked))
)

;; Check if commitment is completed
(define-read-only (is-commitment-complete (user principal))
    (let
        (
            (stake-data (map-get? stakes user))
        )
        (if (is-some stake-data)
            (let
                (
                    (stake-info (unwrap-panic stake-data))
                    (commitment-end (+ (get start-block stake-info) (get commitment-blocks stake-info)))
                )
                (ok (>= stacks-block-height commitment-end))
            )
            (ok false)
        )
    )
)

;; Get blocks until commitment end
(define-read-only (get-blocks-until-commitment-end (user principal))
    (let
        (
            (stake-data (unwrap! (map-get? stakes user) ERR_NOT_STAKED))
            (commitment-end (+ (get start-block stake-data) (get commitment-blocks stake-data)))
        )
        (if (>= stacks-block-height commitment-end)
            (ok u0)
            (ok (- commitment-end stacks-block-height))
        )
    )
)

;; private functions
;;

;; Update reputation score based on stake completion
(define-private (update-reputation-score (user principal) (is-early-withdrawal bool) (is-compound bool))
    (let
        (
            (rep-data (unwrap! (map-get? reputation-scores user) ERR_UNAUTHORIZED))
            (current-score (get score rep-data))
            (new-score
                (if is-early-withdrawal
                    ;; Apply penalty for early withdrawal
                    (if (> current-score EARLY_WITHDRAWAL_PENALTY_PERCENT)
                        (- current-score EARLY_WITHDRAWAL_PENALTY_PERCENT)
                        u0
                    )
                    ;; Add bonus for compound
                    (if is-compound
                        (+ current-score COMPOUND_BONUS_PERCENT)
                        (+ current-score u5) ;; Small bonus for successful completion
                    )
                )
            )
        )
        (map-set reputation-scores user {
            score: new-score,
            total-stakes: (get total-stakes rep-data),
            early-withdrawals: (if is-early-withdrawal
                (+ (get early-withdrawals rep-data) u1)
                (get early-withdrawals rep-data)
            ),
            successful-completions: (if (and (not is-early-withdrawal) (not is-compound))
                (+ (get successful-completions rep-data) u1)
                (get successful-completions rep-data)
            ),
            last-updated: stacks-block-height
        })
        (ok true)
    )
)

;; Record stake history
(define-private (record-stake-history (user principal) (stake-data (tuple (amount uint) (start-block uint) (commitment-blocks uint) (compound-count uint) (total-commitment-time uint))) (early-withdrawal bool) (total-time uint))
    (let
        (
            (stake-count (default-to u0 (map-get? user-stake-count user)))
            (score-response (calculate-current-score user))
            (score-data (unwrap! score-response (err u999)))
        )
        ;; Record history
        (map-set stake-history
            { user: user, stake-id: stake-count }
            {
                amount: (get amount stake-data),
                duration: total-time,
                completed: (not early-withdrawal),
                early-withdrawal: early-withdrawal,
                compound-count: (get compound-count stake-data),
                final-score: (get total-score score-data)
            }
        )

        ;; Increment stake count
        (map-set user-stake-count user (+ stake-count u1))

        (ok true)
    )
)
