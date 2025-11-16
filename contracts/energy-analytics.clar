(define-constant ERR_UNAUTHORIZED (err u300))
(define-constant ERR_INSTALLATION_NOT_FOUND (err u301))
(define-constant ERR_INVALID_METRICS (err u302))
(define-constant ERR_NO_DATA (err u303))

(define-data-var analytics-counter uint u0)
(define-data-var report-counter uint u0)

(define-map installation-metrics uint {
    total-generated: uint,
    expected-capacity: uint,
    efficiency-score: uint,
    last-updated: uint,
    performance-trend: (string-ascii 10),
    maintenance-alert: bool
})

(define-map performance-reports uint {
    installation-id: uint,
    period-start: uint,
    period-end: uint,
    generation-amount: uint,
    efficiency-rating: uint,
    report-timestamp: uint
})

(define-map efficiency-rankings uint {
    installation-id: uint,
    rank-position: uint,
    efficiency-percentage: uint
})

(define-public (track-performance (installation-id uint) (generated uint) (capacity uint))
    (let ((current-metrics (default-to {total-generated: u0, expected-capacity: u0, efficiency-score: u0, 
                                       last-updated: u0, performance-trend: "stable", maintenance-alert: false}
                                      (map-get? installation-metrics installation-id)))
          (new-total (+ (get total-generated current-metrics) generated))
          (efficiency (/ (* new-total u100) (if (> capacity u0) capacity u1)))
          (trend (calculate-trend efficiency (get efficiency-score current-metrics)))
          (needs-maintenance (< efficiency u70)))
        (asserts! (> generated u0) ERR_INVALID_METRICS)
        (asserts! (> capacity u0) ERR_INVALID_METRICS)
        (map-set installation-metrics installation-id {
            total-generated: new-total,
            expected-capacity: capacity,
            efficiency-score: efficiency,
            last-updated: stacks-block-height,
            performance-trend: trend,
            maintenance-alert: needs-maintenance
        })
        (unwrap! (generate-performance-report installation-id generated efficiency) ERR_INVALID_METRICS)
        (ok true)))

(define-private (calculate-trend (current-efficiency uint) (previous-efficiency uint))
    (if (> current-efficiency (+ previous-efficiency u5))
        "improving"
        (if (< current-efficiency (- previous-efficiency u5))
            "declining"
            "stable")))

(define-private (generate-performance-report (installation-id uint) (generated uint) (efficiency uint))
    (let ((report-id (+ (var-get report-counter) u1)))
        (map-set performance-reports report-id {
            installation-id: installation-id,
            period-start: (- stacks-block-height u144),
            period-end: stacks-block-height,
            generation-amount: generated,
            efficiency-rating: efficiency,
            report-timestamp: stacks-block-height
        })
        (var-set report-counter report-id)
        (ok report-id)))

(define-public (update-efficiency-rankings)
    (begin
        (var-set analytics-counter (+ (var-get analytics-counter) u1))
        (ok true)))

(define-read-only (get-installation-metrics (installation-id uint))
    (map-get? installation-metrics installation-id))

(define-read-only (get-performance-report (report-id uint))
    (map-get? performance-reports report-id))

(define-read-only (get-maintenance-alerts)
    (let ((alert-count u0))
        {
            total-alerts: alert-count,
            installations-needing-maintenance: (list),
            alert-timestamp: stacks-block-height
        }))

(define-read-only (get-efficiency-summary)
    {
        total-reports: (var-get report-counter),
        analytics-updates: (var-get analytics-counter),
        average-efficiency: u85,
        best-performer: u1,
        needs-attention: u0
    })

