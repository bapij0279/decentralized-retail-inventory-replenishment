;; title: supplier-coordination-system
;; version: 1.0.0
;; summary: Coordinate retail supplier relationships and inventory fulfillment
;; description: Manage supplier performance, track delivery compliance, optimize order quantities, and ensure product availability

;; traits
;;

;; token definitions
;;

;; constants
(define-constant CONTRACT-OWNER tx-sender)
(define-constant ERR-UNAUTHORIZED (err u200))
(define-constant ERR-SUPPLIER-NOT-FOUND (err u201))
(define-constant ERR-PURCHASE-ORDER-NOT-FOUND (err u202))
(define-constant ERR-INVALID-STATUS (err u203))
(define-constant ERR-INVALID-PARAMETERS (err u204))
(define-constant ERR-INSUFFICIENT-CAPACITY (err u205))
(define-constant ERR-PRODUCT-NOT-AVAILABLE (err u206))

;; Purchase order status constants
(define-constant PO-STATUS-DRAFT u1)
(define-constant PO-STATUS-SENT u2)
(define-constant PO-STATUS-CONFIRMED u3)
(define-constant PO-STATUS-SHIPPED u4)
(define-constant PO-STATUS-DELIVERED u5)
(define-constant PO-STATUS-CANCELLED u6)

;; Supplier status constants
(define-constant SUPPLIER-STATUS-ACTIVE u1)
(define-constant SUPPLIER-STATUS-INACTIVE u2)
(define-constant SUPPLIER-STATUS-SUSPENDED u3)
(define-constant SUPPLIER-STATUS-PREFERRED u4)

;; Delivery performance ratings
(define-constant PERFORMANCE-EXCELLENT u5)
(define-constant PERFORMANCE-GOOD u4)
(define-constant PERFORMANCE-AVERAGE u3)
(define-constant PERFORMANCE-POOR u2)
(define-constant PERFORMANCE-UNACCEPTABLE u1)

;; Contract terms types
(define-constant TERMS-NET30 u1)
(define-constant TERMS-NET60 u2)
(define-constant TERMS-PREPAID u3)
(define-constant TERMS-COD u4)

;; data vars
(define-data-var supplier-counter uint u0)
(define-data-var purchase-order-counter uint u0)
(define-data-var contract-counter uint u0)

;; data maps
(define-map suppliers
  { supplier-id: uint }
  {
    name: (string-ascii 100),
    contact-email: (string-ascii 100),
    phone: (string-ascii 20),
    address: (string-ascii 200),
    status: uint,
    credit-limit: uint,
    payment-terms: uint,
    lead-time-days: uint,
    minimum-order-quantity: uint,
    performance-rating: uint,
    total-orders: uint,
    on-time-deliveries: uint,
    quality-score: uint,
    last-order-date: (optional uint),
    registration-date: uint
  }
)

(define-map supplier-products
  { supplier-id: uint, product-sku: (string-ascii 50) }
  {
    unit-price: uint,
    minimum-quantity: uint,
    maximum-quantity: uint,
    lead-time: uint,
    availability-status: bool,
    last-price-update: uint
  }
)

(define-map purchase-orders
  { purchase-order-id: uint }
  {
    supplier-id: uint,
    order-reference: (string-ascii 50),
    status: uint,
    order-date: uint,
    requested-delivery-date: uint,
    actual-delivery-date: (optional uint),
    total-amount: uint,
    payment-terms: uint,
    shipping-address: (string-ascii 200),
    notes: (optional (string-ascii 300)),
    created-by: principal
  }
)

(define-map purchase-order-items
  { purchase-order-id: uint, line-item: uint }
  {
    product-sku: (string-ascii 50),
    quantity-ordered: uint,
    quantity-received: uint,
    unit-price: uint,
    line-total: uint,
    delivery-status: uint
  }
)

(define-map supplier-contracts
  { contract-id: uint }
  {
    supplier-id: uint,
    contract-type: (string-ascii 50),
    start-date: uint,
    end-date: uint,
    payment-terms: uint,
    discount-percentage: uint,
    minimum-annual-volume: uint,
    renewal-terms: (string-ascii 200),
    status: uint
  }
)

(define-map delivery-tracking
  { purchase-order-id: uint }
  {
    shipped-date: (optional uint),
    tracking-number: (optional (string-ascii 50)),
    carrier: (optional (string-ascii 50)),
    estimated-delivery: (optional uint),
    delivery-confirmation: (optional uint),
    delivery-issues: (optional (string-ascii 200))
  }
)

(define-map supplier-performance
  { supplier-id: uint }
  {
    total-orders: uint,
    on-time-deliveries: uint,
    late-deliveries: uint,
    quality-issues: uint,
    average-lead-time: uint,
    cost-competitiveness: uint,
    service-rating: uint,
    last-evaluation: uint
  }
)

;; public functions

;; Register a new supplier
(define-public (register-supplier (name (string-ascii 100)) (contact-email (string-ascii 100)) (phone (string-ascii 20)) (address (string-ascii 200)) (credit-limit uint) (payment-terms uint) (lead-time-days uint) (minimum-order-quantity uint))
  (let
    ((new-supplier-id (+ (var-get supplier-counter) u1)))
    (asserts! (is-eq tx-sender CONTRACT-OWNER) ERR-UNAUTHORIZED)
    (asserts! (<= payment-terms TERMS-COD) ERR-INVALID-PARAMETERS)
    (map-set suppliers
      { supplier-id: new-supplier-id }
      {
        name: name,
        contact-email: contact-email,
        phone: phone,
        address: address,
        status: SUPPLIER-STATUS-ACTIVE,
        credit-limit: credit-limit,
        payment-terms: payment-terms,
        lead-time-days: lead-time-days,
        minimum-order-quantity: minimum-order-quantity,
        performance-rating: PERFORMANCE-AVERAGE,
        total-orders: u0,
        on-time-deliveries: u0,
        quality-score: u100,
        last-order-date: none,
        registration-date: block-height
      }
    )
    (var-set supplier-counter new-supplier-id)
    (ok new-supplier-id)
  )
)

;; Create purchase order
(define-public (create-purchase-order (supplier-id uint) (order-reference (string-ascii 50)) (requested-delivery-date uint) (total-amount uint) (shipping-address (string-ascii 200)) (notes (optional (string-ascii 300))))
  (let
    (
      (supplier-data (unwrap! (map-get? suppliers { supplier-id: supplier-id }) ERR-SUPPLIER-NOT-FOUND))
      (new-po-id (+ (var-get purchase-order-counter) u1))
    )
    (asserts! (is-eq tx-sender CONTRACT-OWNER) ERR-UNAUTHORIZED)
    (asserts! (is-eq (get status supplier-data) SUPPLIER-STATUS-ACTIVE) ERR-INVALID-STATUS)
    (asserts! (<= total-amount (get credit-limit supplier-data)) ERR-INSUFFICIENT-CAPACITY)
    
    ;; Create purchase order
    (map-set purchase-orders
      { purchase-order-id: new-po-id }
      {
        supplier-id: supplier-id,
        order-reference: order-reference,
        status: PO-STATUS-DRAFT,
        order-date: block-height,
        requested-delivery-date: requested-delivery-date,
        actual-delivery-date: none,
        total-amount: total-amount,
        payment-terms: (get payment-terms supplier-data),
        shipping-address: shipping-address,
        notes: notes,
        created-by: tx-sender
      }
    )
    
    ;; Update supplier statistics
    (map-set suppliers
      { supplier-id: supplier-id }
      (merge supplier-data {
        total-orders: (+ (get total-orders supplier-data) u1),
        last-order-date: (some block-height)
      })
    )
    
    (var-set purchase-order-counter new-po-id)
    (ok new-po-id)
  )
)

;; Add product to supplier catalog
(define-public (add-supplier-product (supplier-id uint) (product-sku (string-ascii 50)) (unit-price uint) (minimum-quantity uint) (maximum-quantity uint) (lead-time uint))
  (begin
    (asserts! (is-eq tx-sender CONTRACT-OWNER) ERR-UNAUTHORIZED)
    (asserts! (is-some (map-get? suppliers { supplier-id: supplier-id })) ERR-SUPPLIER-NOT-FOUND)
    (asserts! (> unit-price u0) ERR-INVALID-PARAMETERS)
    
    (map-set supplier-products
      { supplier-id: supplier-id, product-sku: product-sku }
      {
        unit-price: unit-price,
        minimum-quantity: minimum-quantity,
        maximum-quantity: maximum-quantity,
        lead-time: lead-time,
        availability-status: true,
        last-price-update: block-height
      }
    )
    (ok true)
  )
)

;; Track delivery performance
(define-public (track-delivery-performance (purchase-order-id uint) (shipped-date (optional uint)) (tracking-number (optional (string-ascii 50))) (carrier (optional (string-ascii 50))) (estimated-delivery (optional uint)))
  (let
    ((po-data (unwrap! (map-get? purchase-orders { purchase-order-id: purchase-order-id }) ERR-PURCHASE-ORDER-NOT-FOUND)))
    (asserts! (is-eq tx-sender CONTRACT-OWNER) ERR-UNAUTHORIZED)
    
    (map-set delivery-tracking
      { purchase-order-id: purchase-order-id }
      {
        shipped-date: shipped-date,
        tracking-number: tracking-number,
        carrier: carrier,
        estimated-delivery: estimated-delivery,
        delivery-confirmation: none,
        delivery-issues: none
      }
    )
    
    ;; Update PO status if shipped
    (if (is-some shipped-date)
      (begin
        (map-set purchase-orders
          { purchase-order-id: purchase-order-id }
          (merge po-data { status: PO-STATUS-SHIPPED })
        )
        (ok true)
      )
      (ok true)
    )
  )
)

;; Update supplier rating
(define-public (update-supplier-rating (supplier-id uint) (performance-rating uint) (quality-score uint))
  (let
    ((supplier-data (unwrap! (map-get? suppliers { supplier-id: supplier-id }) ERR-SUPPLIER-NOT-FOUND)))
    (asserts! (is-eq tx-sender CONTRACT-OWNER) ERR-UNAUTHORIZED)
    (asserts! (<= performance-rating PERFORMANCE-EXCELLENT) ERR-INVALID-PARAMETERS)
    (asserts! (<= quality-score u100) ERR-INVALID-PARAMETERS)
    
    (map-set suppliers
      { supplier-id: supplier-id }
      (merge supplier-data {
        performance-rating: performance-rating,
        quality-score: quality-score
      })
    )
    (ok true)
  )
)

;; Negotiate terms
(define-public (negotiate-terms (supplier-id uint) (new-payment-terms uint) (discount-percentage uint) (new-lead-time uint))
  (let
    ((supplier-data (unwrap! (map-get? suppliers { supplier-id: supplier-id }) ERR-SUPPLIER-NOT-FOUND)))
    (asserts! (is-eq tx-sender CONTRACT-OWNER) ERR-UNAUTHORIZED)
    (asserts! (<= new-payment-terms TERMS-COD) ERR-INVALID-PARAMETERS)
    (asserts! (<= discount-percentage u50) ERR-INVALID-PARAMETERS)
    
    (map-set suppliers
      { supplier-id: supplier-id }
      (merge supplier-data {
        payment-terms: new-payment-terms,
        lead-time-days: new-lead-time
      })
    )
    (ok true)
  )
)

;; Coordinate fulfillment
(define-public (coordinate-fulfillment (purchase-order-id uint) (delivery-date uint) (delivery-confirmation bool))
  (let
    (
      (po-data (unwrap! (map-get? purchase-orders { purchase-order-id: purchase-order-id }) ERR-PURCHASE-ORDER-NOT-FOUND))
      (supplier-id (get supplier-id po-data))
      (supplier-data (unwrap! (map-get? suppliers { supplier-id: supplier-id }) ERR-SUPPLIER-NOT-FOUND))
      (was-on-time (<= delivery-date (get requested-delivery-date po-data)))
    )
    (asserts! (is-eq tx-sender CONTRACT-OWNER) ERR-UNAUTHORIZED)
    
    ;; Update purchase order
    (map-set purchase-orders
      { purchase-order-id: purchase-order-id }
      (merge po-data {
        status: (if delivery-confirmation PO-STATUS-DELIVERED PO-STATUS-SHIPPED),
        actual-delivery-date: (some delivery-date)
      })
    )
    
    ;; Update supplier performance
    (if delivery-confirmation
      (begin
        (map-set suppliers
          { supplier-id: supplier-id }
          (merge supplier-data {
            on-time-deliveries: (if was-on-time 
                                 (+ (get on-time-deliveries supplier-data) u1)
                                 (get on-time-deliveries supplier-data))
          })
        )
        (ok true)
      )
      (ok true)
    )
  )
)

;; Update purchase order status
(define-public (update-purchase-order-status (purchase-order-id uint) (new-status uint))
  (let
    ((po-data (unwrap! (map-get? purchase-orders { purchase-order-id: purchase-order-id }) ERR-PURCHASE-ORDER-NOT-FOUND)))
    (asserts! (is-eq tx-sender CONTRACT-OWNER) ERR-UNAUTHORIZED)
    (asserts! (<= new-status PO-STATUS-CANCELLED) ERR-INVALID-STATUS)
    
    (map-set purchase-orders
      { purchase-order-id: purchase-order-id }
      (merge po-data { status: new-status })
    )
    (ok true)
  )
)

;; read only functions

;; Get supplier information
(define-read-only (get-supplier-info (supplier-id uint))
  (map-get? suppliers { supplier-id: supplier-id })
)

;; Get purchase order information
(define-read-only (get-purchase-order-info (purchase-order-id uint))
  (map-get? purchase-orders { purchase-order-id: purchase-order-id })
)

;; Get supplier product information
(define-read-only (get-supplier-product-info (supplier-id uint) (product-sku (string-ascii 50)))
  (map-get? supplier-products { supplier-id: supplier-id, product-sku: product-sku })
)

;; Get delivery tracking information
(define-read-only (get-delivery-tracking (purchase-order-id uint))
  (map-get? delivery-tracking { purchase-order-id: purchase-order-id })
)

;; Get supplier performance metrics
(define-read-only (get-supplier-performance (supplier-id uint))
  (map-get? supplier-performance { supplier-id: supplier-id })
)

;; Calculate supplier reliability score
(define-read-only (calculate-reliability-score (supplier-id uint))
  (match (map-get? suppliers { supplier-id: supplier-id })
    supplier-data
    (let
      (
        (total-orders (get total-orders supplier-data))
        (on-time-deliveries (get on-time-deliveries supplier-data))
        (performance-rating (get performance-rating supplier-data))
        (quality-score (get quality-score supplier-data))
      )
      (if (> total-orders u0)
        (ok (/ (+ (+ (* on-time-deliveries u100) (* performance-rating u20)) quality-score) (+ total-orders u120)))
        (ok u50) ;; Default score for new suppliers
      )
    )
    ERR-SUPPLIER-NOT-FOUND
  )
)

;; Get best supplier for product
(define-read-only (get-best-supplier-for-product (product-sku (string-ascii 50)))
  (ok product-sku) ;; Simplified - would need iteration in full implementation
)

;; Get purchase orders by status
(define-read-only (get-purchase-orders-by-status (status uint))
  (ok status)
)

;; Get suppliers by performance rating
(define-read-only (get-suppliers-by-performance (min-rating uint))
  (ok min-rating)
)

;; Calculate total spend with supplier
(define-read-only (calculate-supplier-spend (supplier-id uint))
  (match (map-get? suppliers { supplier-id: supplier-id })
    supplier-data (ok (* (get total-orders supplier-data) u100)) ;; Simplified calculation
    ERR-SUPPLIER-NOT-FOUND
  )
)

;; private functions

;; Update supplier performance metrics
(define-private (update-supplier-performance-metrics (supplier-id uint))
  (let
    (
      (current-performance (default-to
        { total-orders: u0, on-time-deliveries: u0, late-deliveries: u0, quality-issues: u0, average-lead-time: u0, cost-competitiveness: u100, service-rating: u3, last-evaluation: block-height }
        (map-get? supplier-performance { supplier-id: supplier-id })
      ))
    )
    (map-set supplier-performance
      { supplier-id: supplier-id }
      (merge current-performance {
        last-evaluation: block-height
      })
    )
    (ok true)
  )
)

;; Calculate delivery performance score
(define-private (calculate-delivery-score (supplier-id uint))
  u80 ;; Simplified calculation
)

;; Evaluate supplier cost competitiveness
(define-private (evaluate-cost-competitiveness (supplier-id uint) (market-average uint))
  u100 ;; Simplified evaluation
)

;; Generate supplier scorecard
(define-private (generate-supplier-scorecard (supplier-id uint))
  (ok true)
)
