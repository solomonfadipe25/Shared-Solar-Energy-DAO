(define-constant ERR_UNAUTHORIZED (err u400))
(define-constant ERR_INVALID_AMOUNT (err u401))
(define-constant ERR_INSTALLATION_NOT_FOUND (err u402))
(define-constant ERR_CERTIFICATE_NOT_FOUND (err u403))
(define-constant ERR_ALREADY_RETIRED (err u404))

(define-constant CO2_OFFSET_PER_KWH u500)
(define-constant CONTRACT_OWNER tx-sender)

(define-data-var certificate-counter uint u0)
(define-data-var total-carbon-offset uint u0)
(define-data-var total-certificates-retired uint u0)

(define-map installation-carbon uint {
    total-offset: uint,
    certificates-issued: uint,
    last-calculated: uint
})

(define-map carbon-certificates uint {
    holder: principal,
    installation-id: uint,
    co2-offset-grams: uint,
    issued-at: uint,
    retired: bool,
    retired-at: (optional uint)
})

(define-map member-carbon-totals principal {
    total-offset: uint,
    active-certificates: uint,
    retired-certificates: uint
})

(define-public (record-carbon-offset (installation-id uint) (energy-kwh uint))
    (let ((carbon-offset (* energy-kwh CO2_OFFSET_PER_KWH))
          (current-data (default-to {total-offset: u0, certificates-issued: u0, last-calculated: u0}
                                   (map-get? installation-carbon installation-id))))
        (asserts! (is-eq tx-sender CONTRACT_OWNER) ERR_UNAUTHORIZED)
        (asserts! (> energy-kwh u0) ERR_INVALID_AMOUNT)
        (map-set installation-carbon installation-id {
            total-offset: (+ (get total-offset current-data) carbon-offset),
            certificates-issued: (get certificates-issued current-data),
            last-calculated: stacks-block-height
        })
        (var-set total-carbon-offset (+ (var-get total-carbon-offset) carbon-offset))
        (ok carbon-offset)))

(define-public (issue-certificate (member principal) (installation-id uint) (offset-amount uint))
    (let ((cert-id (+ (var-get certificate-counter) u1))
          (member-totals (default-to {total-offset: u0, active-certificates: u0, retired-certificates: u0}
                                    (map-get? member-carbon-totals member)))
          (install-data (unwrap! (map-get? installation-carbon installation-id) ERR_INSTALLATION_NOT_FOUND)))
        (asserts! (is-eq tx-sender CONTRACT_OWNER) ERR_UNAUTHORIZED)
        (asserts! (> offset-amount u0) ERR_INVALID_AMOUNT)
        (map-set carbon-certificates cert-id {
            holder: member,
            installation-id: installation-id,
            co2-offset-grams: offset-amount,
            issued-at: stacks-block-height,
            retired: false,
            retired-at: none
        })
        (map-set member-carbon-totals member {
            total-offset: (+ (get total-offset member-totals) offset-amount),
            active-certificates: (+ (get active-certificates member-totals) u1),
            retired-certificates: (get retired-certificates member-totals)
        })
        (map-set installation-carbon installation-id 
            (merge install-data {certificates-issued: (+ (get certificates-issued install-data) u1)}))
        (var-set certificate-counter cert-id)
        (ok cert-id)))

(define-public (retire-certificate (certificate-id uint))
    (let ((cert (unwrap! (map-get? carbon-certificates certificate-id) ERR_CERTIFICATE_NOT_FOUND))
          (member-totals (unwrap! (map-get? member-carbon-totals tx-sender) ERR_UNAUTHORIZED)))
        (asserts! (is-eq tx-sender (get holder cert)) ERR_UNAUTHORIZED)
        (asserts! (not (get retired cert)) ERR_ALREADY_RETIRED)
        (map-set carbon-certificates certificate-id 
            (merge cert {retired: true, retired-at: (some stacks-block-height)}))
        (map-set member-carbon-totals tx-sender {
            total-offset: (get total-offset member-totals),
            active-certificates: (- (get active-certificates member-totals) u1),
            retired-certificates: (+ (get retired-certificates member-totals) u1)
        })
        (var-set total-certificates-retired (+ (var-get total-certificates-retired) u1))
        (ok true)))

(define-read-only (get-certificate (cert-id uint))
    (map-get? carbon-certificates cert-id))

(define-read-only (get-member-carbon-stats (member principal))
    (map-get? member-carbon-totals member))

(define-read-only (get-installation-carbon (installation-id uint))
    (map-get? installation-carbon installation-id))

(define-read-only (get-global-carbon-stats)
    {
        total-offset-grams: (var-get total-carbon-offset),
        certificates-issued: (var-get certificate-counter),
        certificates-retired: (var-get total-certificates-retired),
        offset-rate-per-kwh: CO2_OFFSET_PER_KWH
    })
