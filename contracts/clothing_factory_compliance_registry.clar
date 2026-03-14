;; title: clothing_factory_compliance_registry
;; version: 1.0.0
;; summary: Smart contract for Clothing Factory Compliance Registry

(define-constant ERR-NOT-FOUND u404)
(define-constant ERR-UNAUTHORIZED u401)
(define-constant ERR-INVALID-STATUS u400)
(define-constant ERR-ALREADY-EXISTS u409)
(define-constant CONTRACT-OWNER tx-sender)

(define-map factories
  { factory-id: uint }
  {
    name: (string-ascii 100),
    location: (string-ascii 100),
    owner: principal,
    compliance-score: uint,
    last-audit: uint,
    status: (string-ascii 20)
  }
)

(define-map inspections
  { inspection-id: uint }
  {
    factory-id: uint,
    inspector: principal,
    findings: (string-ascii 256),
    passed: bool,
    timestamp: uint
  }
)

(define-map certifications
  { factory-id: uint }
  {
    cert-type: (string-ascii 50),
    issued-date: uint,
    expiry-date: uint,
    issuer: principal
  }
)

(define-data-var next-factory-id uint u1)
(define-data-var next-inspection-id uint u1)

(define-public (register-factory (name (string-ascii 100)) (location (string-ascii 100)))
  (let ((factory-id (var-get next-factory-id)))
    (if (> factory-id u0)
      (begin
        (map-set factories
          { factory-id: factory-id }
          {
            name: name,
            location: location,
            owner: tx-sender,
            compliance-score: u0,
            last-audit: burn-block-height,
            status: "pending"
          }
        )
        (var-set next-factory-id (+ factory-id u1))
        (ok factory-id)
      )
      (err ERR-UNAUTHORIZED)
    )
  )
)

(define-public (record-inspection (factory-id uint) (findings (string-ascii 256)) (passed bool))
  (let ((inspection-id (var-get next-inspection-id)))
    (match (map-get? factories { factory-id: factory-id })
      factory
      (begin
        (map-set inspections
          { inspection-id: inspection-id }
          {
            factory-id: factory-id,
            inspector: tx-sender,
            findings: findings,
            passed: passed,
            timestamp: burn-block-height
          }
        )
        (let ((new-score (if passed u100 u50)))
          (map-set factories
            { factory-id: factory-id }
            (merge factory { compliance-score: new-score, last-audit: burn-block-height })
          )
        )
        (var-set next-inspection-id (+ inspection-id u1))
        (ok inspection-id)
      )
      (err ERR-NOT-FOUND)
    )
  )
)

(define-public (issue-certification (factory-id uint) (cert-type (string-ascii 50)) (expiry-days uint))
  (match (map-get? factories { factory-id: factory-id })
    factory
    (if (>= (get compliance-score factory) u75)
      (begin
        (map-set certifications
          { factory-id: factory-id }
          {
            cert-type: cert-type,
            issued-date: burn-block-height,
            expiry-date: (+ burn-block-height (* expiry-days u144)),
            issuer: tx-sender
          }
        )
        (ok true)
      )
      (err ERR-INVALID-STATUS)
    )
    (err ERR-NOT-FOUND)
  )
)

(define-public (update-factory-status (factory-id uint) (new-status (string-ascii 20)))
  (match (map-get? factories { factory-id: factory-id })
    factory
    (if (is-eq (get owner factory) tx-sender)
      (begin
        (map-set factories
          { factory-id: factory-id }
          (merge factory { status: new-status })
        )
        (ok true)
      )
      (err ERR-UNAUTHORIZED)
    )
    (err ERR-NOT-FOUND)
  )
)

(define-read-only (get-factory (factory-id uint))
  (map-get? factories { factory-id: factory-id })
)

(define-read-only (get-inspection (inspection-id uint))
  (map-get? inspections { inspection-id: inspection-id })
)

(define-read-only (get-certification (factory-id uint))
  (map-get? certifications { factory-id: factory-id })
)
