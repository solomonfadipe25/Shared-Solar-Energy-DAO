(define-constant ERR_ORDER_NOT_FOUND (err u200))
(define-constant ERR_INSUFFICIENT_CREDITS (err u201))
(define-constant ERR_INVALID_PRICE (err u202))
(define-constant ERR_INVALID_QUANTITY (err u203))
(define-constant ERR_ORDER_ALREADY_FILLED (err u204))
(define-constant ERR_UNAUTHORIZED_CANCEL (err u205))

(define-data-var order-counter uint u0)
(define-data-var total-volume uint u0)
(define-data-var last-trade-price uint u0)

(define-map sell-orders uint {
    seller: principal,
    credits: uint,
    price-per-credit: uint,
    filled: uint,
    active: bool,
    created-at: uint
})

(define-map buy-orders uint {
    buyer: principal,
    credits-wanted: uint,
    max-price: uint,
    filled: uint,
    active: bool,
    created-at: uint
})

(define-map user-orders principal (list 20 uint))

(define-public (create-sell-order (credits uint) (price-per-credit uint))
    (let ((order-id (+ (var-get order-counter) u1))
          (current-orders (default-to (list) (map-get? user-orders tx-sender))))
        (asserts! (> credits u0) ERR_INVALID_QUANTITY)
        (asserts! (> price-per-credit u0) ERR_INVALID_PRICE)
        (map-set sell-orders order-id {
            seller: tx-sender,
            credits: credits,
            price-per-credit: price-per-credit,
            filled: u0,
            active: true,
            created-at: stacks-block-height
        })
        (map-set user-orders tx-sender (unwrap! (as-max-len? (append current-orders order-id) u20) ERR_INVALID_QUANTITY))
        (var-set order-counter order-id)
        (try! (match-buy-orders order-id))
        (ok order-id)))

(define-public (create-buy-order (credits-wanted uint) (max-price uint))
    (let ((order-id (+ (var-get order-counter) u1))
          (current-orders (default-to (list) (map-get? user-orders tx-sender))))
        (asserts! (> credits-wanted u0) ERR_INVALID_QUANTITY)
        (asserts! (> max-price u0) ERR_INVALID_PRICE)
        (map-set buy-orders order-id {
            buyer: tx-sender,
            credits-wanted: credits-wanted,
            max-price: max-price,
            filled: u0,
            active: true,
            created-at: stacks-block-height
        })
        (map-set user-orders tx-sender (unwrap! (as-max-len? (append current-orders order-id) u20) ERR_INVALID_QUANTITY))
        (var-set order-counter order-id)
        (try! (match-sell-orders order-id))
        (ok order-id)))

(define-private (match-buy-orders (sell-order-id uint))
    (let ((sell-order (unwrap! (map-get? sell-orders sell-order-id) ERR_ORDER_NOT_FOUND)))
        (if (and (get active sell-order) (< (get filled sell-order) (get credits sell-order)))
            (ok true)
            (ok false))))

(define-private (match-sell-orders (buy-order-id uint))
    (let ((buy-order (unwrap! (map-get? buy-orders buy-order-id) ERR_ORDER_NOT_FOUND)))
        (if (and (get active buy-order) (< (get filled buy-order) (get credits-wanted buy-order)))
            (ok true)
            (ok false))))

(define-public (cancel-order (order-id uint))
    (let ((sell-order (map-get? sell-orders order-id))
          (buy-order (map-get? buy-orders order-id)))
        (match sell-order
            order (begin
                (asserts! (is-eq tx-sender (get seller order)) ERR_UNAUTHORIZED_CANCEL)
                (map-set sell-orders order-id (merge order {active: false}))
                (ok true))
            (match buy-order
                order (begin
                    (asserts! (is-eq tx-sender (get buyer order)) ERR_UNAUTHORIZED_CANCEL)
                    (map-set buy-orders order-id (merge order {active: false}))
                    (ok true))
                ERR_ORDER_NOT_FOUND))))

(define-read-only (get-sell-order (order-id uint))
    (map-get? sell-orders order-id))

(define-read-only (get-buy-order (order-id uint))
    (map-get? buy-orders order-id))

(define-read-only (get-user-orders (user principal))
    (map-get? user-orders user))

(define-read-only (get-market-stats)
    {
        total-orders: (var-get order-counter),
        total-volume: (var-get total-volume),
        last-price: (var-get last-trade-price)
    })