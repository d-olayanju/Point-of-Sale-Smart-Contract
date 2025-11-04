;; Simple Point of Sale Smart Contract
;; A comprehensive POS system with inventory, sales, and customer management

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-not-found (err u101))
(define-constant err-insufficient-stock (err u102))
(define-constant err-invalid-amount (err u103))
(define-constant err-already-exists (err u104))
(define-constant err-unauthorized (err u105))
(define-constant err-invalid-quantity (err u106))
(define-constant err-invalid-input (err u107))

;; Data Variables
(define-data-var next-product-id uint u1)
(define-data-var next-sale-id uint u1)
(define-data-var next-customer-id uint u1)
(define-data-var total-revenue uint u0)

;; Data Maps
(define-map products
    uint
    {
        name: (string-ascii 50),
        price: uint,
        stock: uint,
        category: (string-ascii 30),
        active: bool
    }
)

(define-map sales
    uint
    {
        product-id: uint,
        customer-id: (optional uint),
        quantity: uint,
        total-price: uint,
        timestamp: uint,
        cashier: principal
    }
)

(define-map customers
    uint
    {
        name: (string-ascii 50),
        email: (string-ascii 50),
        total-purchases: uint,
        loyalty-points: uint
    }
)

(define-map authorized-cashiers principal bool)

;; Authorization Functions
(define-private (is-owner)
    (is-eq tx-sender contract-owner)
)

(define-private (is-authorized-cashier)
    (or (is-owner) (default-to false (map-get? authorized-cashiers tx-sender)))
)

;; Input Validation Functions
(define-private (is-valid-string (input (string-ascii 50)))
    (> (len input) u0)
)

(define-private (is-valid-category (input (string-ascii 30)))
    (> (len input) u0)
)

(define-private (is-valid-email (input (string-ascii 50)))
    (> (len input) u0)
)

;; Read-Only Functions
(define-read-only (get-product (product-id uint))
    (ok (map-get? products product-id))
)

(define-read-only (get-sale (sale-id uint))
    (ok (map-get? sales sale-id))
)

(define-read-only (get-customer (customer-id uint))
    (ok (map-get? customers customer-id))
)

(define-read-only (get-total-revenue)
    (ok (var-get total-revenue))
)

(define-read-only (get-next-product-id)
    (ok (var-get next-product-id))
)

(define-read-only (get-next-sale-id)
    (ok (var-get next-sale-id))
)

(define-read-only (get-next-customer-id)
    (ok (var-get next-customer-id))
)

(define-read-only (is-cashier-authorized (cashier principal))
    (ok (default-to false (map-get? authorized-cashiers cashier)))
)

;; Product Management Functions
(define-public (add-product (name (string-ascii 50)) (price uint) (stock uint) (category (string-ascii 30)))
    (let
        (
            (product-id (var-get next-product-id))
        )
        (asserts! (is-owner) err-owner-only)
        (asserts! (is-valid-string name) err-invalid-input)
        (asserts! (is-valid-category category) err-invalid-input)
        (asserts! (> price u0) err-invalid-amount)
        (asserts! (is-some (map-get? products product-id)) err-not-found)
        (map-set products product-id
            {
                name: name,
                price: price,
                stock: stock,
                category: category,
                active: true
            }
        )
        (var-set next-product-id (+ product-id u1))
        (ok product-id)
    )
)

(define-public (update-product-price (product-id uint) (new-price uint))
    (let
        (
            (product (unwrap! (map-get? products product-id) err-not-found))
        )
        (asserts! (is-owner) err-owner-only)
        (asserts! (> new-price u0) err-invalid-amount)
        (asserts! (is-some (map-get? products product-id)) err-not-found)
        (ok (map-set products product-id (merge product { price: new-price })))
    )
)

(define-public (update-product-stock (product-id uint) (new-stock uint))
    (let
        (
            (product (unwrap! (map-get? products product-id) err-not-found))
        )
        (asserts! (is-owner) err-owner-only)
        (asserts! (is-some (map-get? products product-id)) err-not-found)
        (ok (map-set products product-id (merge product { stock: new-stock })))
    )
)

(define-public (add-stock (product-id uint) (quantity uint))
    (let
        (
            (product (unwrap! (map-get? products product-id) err-not-found))
            (current-stock (get stock product))
            (new-stock (+ current-stock quantity))
        )
        (asserts! (is-owner) err-owner-only)
        (asserts! (> quantity u0) err-invalid-quantity)
        (asserts! (is-some (map-get? products product-id)) err-not-found)
        (ok (map-set products product-id (merge product { stock: new-stock })))
    )
)

(define-public (deactivate-product (product-id uint))
    (let
        (
            (product (unwrap! (map-get? products product-id) err-not-found))
        )
        (asserts! (is-owner) err-owner-only)
        (asserts! (is-some (map-get? products product-id)) err-not-found)
        (ok (map-set products product-id (merge product { active: false })))
    )
)

(define-public (activate-product (product-id uint))
    (let
        (
            (product (unwrap! (map-get? products product-id) err-not-found))
        )
        (asserts! (is-owner) err-owner-only)
        (asserts! (is-some (map-get? products product-id)) err-not-found)
        (ok (map-set products product-id (merge product { active: true })))
    )
)

;; Customer Management Functions
(define-public (register-customer (name (string-ascii 50)) (email (string-ascii 50)))
    (let
        (
            (customer-id (var-get next-customer-id))
        )
        (asserts! (is-authorized-cashier) err-unauthorized)
        (asserts! (is-valid-string name) err-invalid-input)
        (asserts! (is-valid-email email) err-invalid-input)
        (map-set customers customer-id
            {
                name: name,
                email: email,
                total-purchases: u0,
                loyalty-points: u0
            }
        )
        (var-set next-customer-id (+ customer-id u1))
        (ok customer-id)
    )
)

(define-public (update-customer-info (customer-id uint) (name (string-ascii 50)) (email (string-ascii 50)))
    (let
        (
            (customer (unwrap! (map-get? customers customer-id) err-not-found))
        )
        (asserts! (is-authorized-cashier) err-unauthorized)
        (asserts! (is-valid-string name) err-invalid-input)
        (asserts! (is-valid-email email) err-invalid-input)
        (asserts! (is-some (map-get? customers customer-id)) err-not-found)
        (ok (map-set customers customer-id (merge customer { name: name, email: email })))
    )
)

;; Sales Functions
(define-public (process-sale (product-id uint) (quantity uint) (customer-id (optional uint)))
    (let
        (
            (product (unwrap! (map-get? products product-id) err-not-found))
            (sale-id (var-get next-sale-id))
            (current-stock (get stock product))
            (price (get price product))
            (total-price (* price quantity))
            (loyalty-points (/ total-price u10))
            (validated-customer-id 
                (match customer-id
                    cid (if (is-some (map-get? customers cid))
                            (some cid)
                            none)
                    none
                )
            )
        )
        (asserts! (is-authorized-cashier) err-unauthorized)
        (asserts! (get active product) err-not-found)
        (asserts! (> quantity u0) err-invalid-quantity)
        (asserts! (>= current-stock quantity) err-insufficient-stock)
        
        (map-set products product-id (merge product { stock: (- current-stock quantity) }))
        
        (map-set sales sale-id
            {
                product-id: product-id,
                customer-id: validated-customer-id,
                quantity: quantity,
                total-price: total-price,
                timestamp: block-height,
                cashier: tx-sender
            }
        )
        
        (match validated-customer-id
            cid
            (match (map-get? customers cid)
                customer
                (map-set customers cid
                    {
                        name: (get name customer),
                        email: (get email customer),
                        total-purchases: (+ (get total-purchases customer) total-price),
                        loyalty-points: (+ (get loyalty-points customer) loyalty-points)
                    }
                )
                false
            )
            true
        )
        
        (var-set total-revenue (+ (var-get total-revenue) total-price))
        (var-set next-sale-id (+ sale-id u1))
        
        (ok { sale-id: sale-id, total-price: total-price })
    )
)

;; Cashier Management
(define-public (authorize-cashier (cashier principal))
    (begin
        (asserts! (is-owner) err-owner-only)
        (asserts! (not (is-eq cashier contract-owner)) err-invalid-input)
        (ok (map-set authorized-cashiers cashier true))
    )
)

(define-public (revoke-cashier (cashier principal))
    (begin
        (asserts! (is-owner) err-owner-only)
        (asserts! (is-some (map-get? authorized-cashiers cashier)) err-not-found)
        (ok (map-delete authorized-cashiers cashier))
    )
)

;; Loyalty Points Management
(define-public (redeem-loyalty-points (customer-id uint) (points uint))
    (let
        (
            (customer (unwrap! (map-get? customers customer-id) err-not-found))
            (current-points (get loyalty-points customer))
        )
        (asserts! (is-authorized-cashier) err-unauthorized)
        (asserts! (>= current-points points) err-invalid-amount)
        (ok (map-set customers customer-id (merge customer { loyalty-points: (- current-points points) })))
    )
)

(map-set authorized-cashiers contract-owner true)