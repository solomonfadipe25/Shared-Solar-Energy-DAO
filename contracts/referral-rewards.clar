(define-constant ERR_SELF_REFERRAL (err u601))
(define-constant ERR_INVALID_CODE (err u602))
(define-constant ERR_CODE_EXISTS (err u603))
(define-constant ERR_UNAUTHORIZED (err u604))
(define-constant ERR_ALREADY_REFERRED (err u605))

(define-constant REFERRER_BONUS u100)
(define-constant REFEREE_BONUS u50)
(define-constant CONTRACT_OWNER tx-sender)

(define-data-var total-referrals uint u0)
(define-data-var total-rewards-distributed uint u0)

(define-map referral-codes (string-ascii 20) principal)

(define-map member-referrals principal {
    referral-code: (string-ascii 20),
    referred-by: (optional principal),
    total-referrals: uint,
    total-earned: uint,
    joined-at: uint
})

(define-map referral-chains uint {
    referrer: principal,
    referee: principal,
    reward-amount: uint,
    timestamp: uint
})

(define-map leaderboard-rankings uint {
    member: principal,
    referral-count: uint,
    rank-position: uint
})

(define-public (register-referral-code (code (string-ascii 20)))
    (let ((existing-code (map-get? referral-codes code))
          (member-data (default-to {referral-code: "", referred-by: none, total-referrals: u0, 
                                   total-earned: u0, joined-at: u0}
                                  (map-get? member-referrals tx-sender))))
        (asserts! (is-none existing-code) ERR_CODE_EXISTS)
        (map-set referral-codes code tx-sender)
        (map-set member-referrals tx-sender {
            referral-code: code,
            referred-by: (get referred-by member-data),
            total-referrals: (get total-referrals member-data),
            total-earned: (get total-earned member-data),
            joined-at: stacks-block-height
        })
        (ok true)))

(define-public (join-with-referral (code (string-ascii 20)))
    (let ((referrer (unwrap! (map-get? referral-codes code) ERR_INVALID_CODE))
          (referee-data (map-get? member-referrals tx-sender))
          (referrer-data (unwrap! (map-get? member-referrals referrer) ERR_INVALID_CODE))
          (new-chain-id (+ (var-get total-referrals) u1)))
        (asserts! (not (is-eq tx-sender referrer)) ERR_SELF_REFERRAL)
        (asserts! (is-none referee-data) ERR_ALREADY_REFERRED)
        (map-set member-referrals tx-sender {
            referral-code: "",
            referred-by: (some referrer),
            total-referrals: u0,
            total-earned: REFEREE_BONUS,
            joined-at: stacks-block-height
        })
        (map-set member-referrals referrer {
            referral-code: (get referral-code referrer-data),
            referred-by: (get referred-by referrer-data),
            total-referrals: (+ (get total-referrals referrer-data) u1),
            total-earned: (+ (get total-earned referrer-data) REFERRER_BONUS),
            joined-at: (get joined-at referrer-data)
        })
        (map-set referral-chains new-chain-id {
            referrer: referrer,
            referee: tx-sender,
            reward-amount: (+ REFERRER_BONUS REFEREE_BONUS),
            timestamp: stacks-block-height
        })
        (var-set total-referrals new-chain-id)
        (var-set total-rewards-distributed 
                (+ (var-get total-rewards-distributed) (+ REFERRER_BONUS REFEREE_BONUS)))
        (ok {referrer-bonus: REFERRER_BONUS, referee-bonus: REFEREE_BONUS})))

(define-read-only (get-member-referral-stats (member principal))
    (map-get? member-referrals member))

(define-read-only (get-referrer-by-code (code (string-ascii 20)))
    (map-get? referral-codes code))

(define-read-only (get-referral-chain (ref-id uint))
    (map-get? referral-chains ref-id))

(define-read-only (get-global-referral-stats)
    {
        total-referrals: (var-get total-referrals),
        total-rewards: (var-get total-rewards-distributed),
        referrer-bonus: REFERRER_BONUS,
        referee-bonus: REFEREE_BONUS
    })

(define-read-only (get-leaderboard-entry (rank uint))
    (map-get? leaderboard-rankings rank))
