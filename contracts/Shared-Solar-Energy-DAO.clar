(define-constant CONTRACT_OWNER tx-sender)
(define-constant ERR_UNAUTHORIZED (err u100))
(define-constant ERR_INSUFFICIENT_FUNDS (err u101))
(define-constant ERR_INSUFFICIENT_CREDITS (err u102))
(define-constant ERR_INVALID_AMOUNT (err u103))
(define-constant ERR_PROPOSAL_NOT_FOUND (err u104))
(define-constant ERR_VOTING_ENDED (err u105))
(define-constant ERR_ALREADY_VOTED (err u106))
(define-constant ERR_NOT_MEMBER (err u107))
(define-constant ERR_PROPOSAL_ACTIVE (err u108))

(define-data-var total-investment uint u0)
(define-data-var total-energy-generated uint u0)
(define-data-var energy-price-per-credit uint u10)
(define-data-var proposal-counter uint u0)
(define-data-var installation-counter uint u0)

(define-constant ERR_INSUFFICIENT_STAKE (err u109))
(define-constant ERR_STAKE_LOCKED (err u110))
(define-constant ERR_NO_STAKE (err u111))

(define-data-var total-staked-credits uint u0)
(define-data-var reward-rate uint u5)

(define-map members principal {
    investment: uint,
    energy-credits: uint,
    voting-power: uint,
    joined-at: uint
})

(define-map solar-installations uint {
    location: (string-ascii 100),
    capacity: uint,
    cost: uint,
    energy-generated: uint,
    active: bool,
    installed-at: uint
})

(define-map proposals uint {
    proposer: principal,
    title: (string-ascii 100),
    description: (string-ascii 500),
    amount-requested: uint,
    votes-for: uint,
    votes-against: uint,
    voting-ends: uint,
    executed: bool,
    proposal-type: (string-ascii 20)
})

(define-map member-votes {proposal-id: uint, voter: principal} bool)

(define-map energy-transactions uint {
    from: principal,
    to: principal,
    credits: uint,
    price: uint,
    timestamp: uint
})

(define-data-var transaction-counter uint u0)

(define-public (join-dao (investment-amount uint))
    (let ((current-member (map-get? members tx-sender)))
        (asserts! (> investment-amount u0) ERR_INVALID_AMOUNT)
        (match current-member
            existing-member 
                (begin
                    (map-set members tx-sender {
                        investment: (+ (get investment existing-member) investment-amount),
                        energy-credits: (get energy-credits existing-member),
                        voting-power: (+ (get voting-power existing-member) investment-amount),
                        joined-at: (get joined-at existing-member)
                    })
                    (var-set total-investment (+ (var-get total-investment) investment-amount))
                    (ok true))
            (begin
                (map-set members tx-sender {
                    investment: investment-amount,
                    energy-credits: u0,
                    voting-power: investment-amount,
                    joined-at: stacks-block-height
                })
                (var-set total-investment (+ (var-get total-investment) investment-amount))
                (ok true)))))

(define-public (create-proposal (title (string-ascii 100)) (description (string-ascii 500)) (amount uint) (prop-type (string-ascii 20)))
    (let ((member-data (unwrap! (map-get? members tx-sender) ERR_NOT_MEMBER))
          (proposal-id (+ (var-get proposal-counter) u1)))
        (asserts! (> (get voting-power member-data) u0) ERR_UNAUTHORIZED)
        (map-set proposals proposal-id {
            proposer: tx-sender,
            title: title,
            description: description,
            amount-requested: amount,
            votes-for: u0,
            votes-against: u0,
            voting-ends: (+ stacks-block-height u144),
            executed: false,
            proposal-type: prop-type
        })
        (var-set proposal-counter proposal-id)
        (ok proposal-id)))

(define-public (vote-on-proposal (proposal-id uint) (vote-for bool))
    (let ((proposal (unwrap! (map-get? proposals proposal-id) ERR_PROPOSAL_NOT_FOUND))
          (member-data (unwrap! (map-get? members tx-sender) ERR_NOT_MEMBER))
          (vote-key {proposal-id: proposal-id, voter: tx-sender}))
        (asserts! (< stacks-block-height (get voting-ends proposal)) ERR_VOTING_ENDED)
        (asserts! (is-none (map-get? member-votes vote-key)) ERR_ALREADY_VOTED)
        (asserts! (> (get voting-power member-data) u0) ERR_UNAUTHORIZED)
        (map-set member-votes vote-key true)
        (if vote-for
            (map-set proposals proposal-id (merge proposal {votes-for: (+ (get votes-for proposal) (get voting-power member-data))}))
            (map-set proposals proposal-id (merge proposal {votes-against: (+ (get votes-against proposal) (get voting-power member-data))})))
        (ok true)))

(define-public (execute-proposal (proposal-id uint))
    (let ((proposal (unwrap! (map-get? proposals proposal-id) ERR_PROPOSAL_NOT_FOUND)))
        (asserts! (>= stacks-block-height (get voting-ends proposal)) ERR_PROPOSAL_ACTIVE)
        (asserts! (not (get executed proposal)) ERR_UNAUTHORIZED)
        (asserts! (> (get votes-for proposal) (get votes-against proposal)) ERR_UNAUTHORIZED)
        (map-set proposals proposal-id (merge proposal {executed: true}))
        (ok true)))

(define-public (add-solar-installation (location (string-ascii 100)) (capacity uint) (cost uint))
    (let ((installation-id (+ (var-get installation-counter) u1)))
        (asserts! (is-eq tx-sender CONTRACT_OWNER) ERR_UNAUTHORIZED)
        (map-set solar-installations installation-id {
            location: location,
            capacity: capacity,
            cost: cost,
            energy-generated: u0,
            active: true,
            installed-at: stacks-block-height
        })
        (var-set installation-counter installation-id)
        (ok installation-id)))

(define-public (record-energy-generation (installation-id uint) (energy-amount uint))
    (let ((installation (unwrap! (map-get? solar-installations installation-id) (err u404))))
        (asserts! (is-eq tx-sender CONTRACT_OWNER) ERR_UNAUTHORIZED)
        (asserts! (get active installation) ERR_UNAUTHORIZED)
        (map-set solar-installations installation-id 
            (merge installation {energy-generated: (+ (get energy-generated installation) energy-amount)}))
        (var-set total-energy-generated (+ (var-get total-energy-generated) energy-amount))
        (unwrap! (distribute-energy-credits energy-amount) (err u500))
        (ok true)))
(define-private (distribute-energy-credits (total-energy uint))
    (let ((total-inv (var-get total-investment)))
        (if (> total-inv u0)
            (ok true)
            (ok false))))

(define-public (distribute-credits-to-member (member principal) (credits uint))
    (let ((member-data (unwrap! (map-get? members member) ERR_NOT_MEMBER)))
        (asserts! (is-eq tx-sender CONTRACT_OWNER) ERR_UNAUTHORIZED)
        (map-set members member 
            (merge member-data {energy-credits: (+ (get energy-credits member-data) credits)}))
        (ok true)))

(define-public (transfer-energy-credits (recipient principal) (credits uint))
    (let ((sender-data (unwrap! (map-get? members tx-sender) ERR_NOT_MEMBER))
          (recipient-data (unwrap! (map-get? members recipient) ERR_NOT_MEMBER))
          (transaction-id (+ (var-get transaction-counter) u1)))
        (asserts! (>= (get energy-credits sender-data) credits) ERR_INSUFFICIENT_CREDITS)
        (asserts! (> credits u0) ERR_INVALID_AMOUNT)
        (map-set members tx-sender 
            (merge sender-data {energy-credits: (- (get energy-credits sender-data) credits)}))
        (map-set members recipient 
            (merge recipient-data {energy-credits: (+ (get energy-credits recipient-data) credits)}))
        (map-set energy-transactions transaction-id {
            from: tx-sender,
            to: recipient,
            credits: credits,
            price: u0,
            timestamp: stacks-block-height
        })
        (var-set transaction-counter transaction-id)
        (ok transaction-id)))

(define-public (sell-energy-credits (credits uint) (price-per-credit uint))
    (let ((seller-data (unwrap! (map-get? members tx-sender) ERR_NOT_MEMBER)))
        (asserts! (>= (get energy-credits seller-data) credits) ERR_INSUFFICIENT_CREDITS)
        (asserts! (> credits u0) ERR_INVALID_AMOUNT)
        (asserts! (> price-per-credit u0) ERR_INVALID_AMOUNT)
        (ok true)))

(define-public (buy-energy-credits (seller principal) (credits uint))
    (let ((seller-data (unwrap! (map-get? members seller) ERR_NOT_MEMBER))
          (buyer-data (unwrap! (map-get? members tx-sender) ERR_NOT_MEMBER))
          (total-cost (* credits (var-get energy-price-per-credit)))
          (transaction-id (+ (var-get transaction-counter) u1)))
        (asserts! (>= (get energy-credits seller-data) credits) ERR_INSUFFICIENT_CREDITS)
        (asserts! (> credits u0) ERR_INVALID_AMOUNT)
        (map-set members seller 
            (merge seller-data {energy-credits: (- (get energy-credits seller-data) credits)}))
        (map-set members tx-sender 
            (merge buyer-data {energy-credits: (+ (get energy-credits buyer-data) credits)}))
        (map-set energy-transactions transaction-id {
            from: seller,
            to: tx-sender,
            credits: credits,
            price: total-cost,
            timestamp: stacks-block-height
        })
        (var-set transaction-counter transaction-id)
        (ok transaction-id)))

(define-public (redeem-energy-credits (credits uint))
    (let ((member-data (unwrap! (map-get? members tx-sender) ERR_NOT_MEMBER)))
        (asserts! (>= (get energy-credits member-data) credits) ERR_INSUFFICIENT_CREDITS)
        (asserts! (> credits u0) ERR_INVALID_AMOUNT)
        (map-set members tx-sender 
            (merge member-data {energy-credits: (- (get energy-credits member-data) credits)}))
        (ok true)))

(define-public (update-energy-price (new-price uint))
    (begin
        (asserts! (is-eq tx-sender CONTRACT_OWNER) ERR_UNAUTHORIZED)
        (asserts! (> new-price u0) ERR_INVALID_AMOUNT)
        (var-set energy-price-per-credit new-price)
        (ok true)))

(define-read-only (get-member-info (member principal))
    (map-get? members member))

(define-read-only (get-proposal (proposal-id uint))
    (map-get? proposals proposal-id))

(define-read-only (get-installation (installation-id uint))
    (map-get? solar-installations installation-id))

(define-read-only (get-transaction (transaction-id uint))
    (map-get? energy-transactions transaction-id))

(define-read-only (get-dao-stats)
    {
        total-investment: (var-get total-investment),
        total-energy-generated: (var-get total-energy-generated),
        energy-price: (var-get energy-price-per-credit),
        total-proposals: (var-get proposal-counter),
        total-transactions: (var-get transaction-counter),
        total-installations: (var-get installation-counter)
    })

(define-read-only (get-member-vote (proposal-id uint) (voter principal))
    (map-get? member-votes {proposal-id: proposal-id, voter: voter}))


(define-map credit-stakes principal {
    staked-amount: uint,
    staked-at: uint,
    last-reward-claim: uint,
    bonus-voting-power: uint
})

(define-public (stake-credits (amount uint))
    (let ((member-data (unwrap! (map-get? members tx-sender) ERR_NOT_MEMBER))
          (current-stake (default-to {staked-amount: u0, staked-at: u0, last-reward-claim: u0, bonus-voting-power: u0} 
                                   (map-get? credit-stakes tx-sender))))
        (asserts! (>= (get energy-credits member-data) amount) ERR_INSUFFICIENT_CREDITS)
        (asserts! (> amount u0) ERR_INVALID_AMOUNT)
        (map-set members tx-sender 
            (merge member-data {energy-credits: (- (get energy-credits member-data) amount)}))
        (map-set credit-stakes tx-sender {
            staked-amount: (+ (get staked-amount current-stake) amount),
            staked-at: stacks-block-height,
            last-reward-claim: stacks-block-height,
            bonus-voting-power: (/ (+ (get staked-amount current-stake) amount) u10)
        })
        (var-set total-staked-credits (+ (var-get total-staked-credits) amount))
        (ok true)))

(define-public (unstake-credits (amount uint))
    (let ((stake-data (unwrap! (map-get? credit-stakes tx-sender) ERR_NO_STAKE))
          (member-data (unwrap! (map-get? members tx-sender) ERR_NOT_MEMBER))
          (lock-period u144))
        (asserts! (>= (get staked-amount stake-data) amount) ERR_INSUFFICIENT_STAKE)
        (asserts! (>= stacks-block-height (+ (get staked-at stake-data) lock-period)) ERR_STAKE_LOCKED)
        (asserts! (> amount u0) ERR_INVALID_AMOUNT)
        (map-set members tx-sender 
            (merge member-data {energy-credits: (+ (get energy-credits member-data) amount)}))
        (map-set credit-stakes tx-sender 
            (merge stake-data {
                staked-amount: (- (get staked-amount stake-data) amount),
                bonus-voting-power: (/ (- (get staked-amount stake-data) amount) u10)
            }))
        (var-set total-staked-credits (- (var-get total-staked-credits) amount))
        (ok true)))

(define-public (claim-staking-rewards)
    (let ((stake-data (unwrap! (map-get? credit-stakes tx-sender) ERR_NO_STAKE))
          (member-data (unwrap! (map-get? members tx-sender) ERR_NOT_MEMBER))
          (blocks-since-claim (- stacks-block-height (get last-reward-claim stake-data)))
          (reward-amount (/ (* (get staked-amount stake-data) blocks-since-claim (var-get reward-rate)) u100000)))
        (asserts! (> blocks-since-claim u0) ERR_INVALID_AMOUNT)
        (asserts! (> (get staked-amount stake-data) u0) ERR_NO_STAKE)
        (map-set members tx-sender 
            (merge member-data {energy-credits: (+ (get energy-credits member-data) reward-amount)}))
        (map-set credit-stakes tx-sender 
            (merge stake-data {last-reward-claim: stacks-block-height}))
        (ok reward-amount)))

(define-read-only (get-stake-info (member principal))
    (map-get? credit-stakes member))

(define-read-only (calculate-total-voting-power (member principal))
    (let ((member-data (default-to {investment: u0, energy-credits: u0, voting-power: u0, joined-at: u0} 
                                  (map-get? members member)))
          (stake-data (default-to {staked-amount: u0, staked-at: u0, last-reward-claim: u0, bonus-voting-power: u0} 
                                 (map-get? credit-stakes member))))
        (+ (get voting-power member-data) (get bonus-voting-power stake-data))))
