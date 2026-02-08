;; Agro-Commodity Storage Proofs Contract
;; Tokenizes warehouse receipts as NFTs for agricultural commodities

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-not-authorized (err u101))
(define-constant err-warehouse-not-verified (err u102))
(define-constant err-inspector-not-verified (err u103))
(define-constant err-receipt-not-found (err u104))
(define-constant err-insufficient-collateral (err u105))
(define-constant err-already-exists (err u106))
(define-constant err-invalid-quantity (err u107))
(define-constant err-invalid-price (err u108))
(define-constant err-not-for-sale (err u109))
(define-constant err-insufficient-payment (err u110))
(define-constant err-same-owner (err u111))
(define-constant err-receipt-released (err u112))
(define-constant err-cannot-merge (err u113))
(define-constant err-invalid-split (err u114))

;; Data Variables
(define-data-var receipt-counter uint u0)
(define-data-var warehouse-counter uint u0)
(define-data-var inspector-counter uint u0)
(define-data-var collateral-ratio uint u150) ;; 150% requirement
(define-data-var issuance-fee uint u1000000) ;; 1 STX in microSTX
(define-data-var insurance-pool uint u0)

;; NFT Definition
(define-non-fungible-token commodity-receipt uint)

;; Data Maps

;; Warehouse registry
(define-map warehouses
  principal
  {
    warehouse-id: uint,
    name: (string-ascii 100),
    location: (string-ascii 200),
    verified: bool,
    collateral-deposited: uint,
    total-receipts-issued: uint,
    total-value-locked: uint,
    registration-height: uint
  }
)

;; Inspector registry
(define-map inspectors
  principal
  {
    inspector-id: uint,
    name: (string-ascii 100),
    specialization: (string-ascii 100),
    verified: bool,
    total-certifications: uint,
    registration-height: uint
  }
)

;; Receipt data
(define-map receipts
  uint
  {
    warehouse: principal,
    owner: principal,
    commodity-type: (string-ascii 50),
    quantity: uint,
    unit: (string-ascii 20),
    quality-grade: (string-ascii 20),
    storage-location: (string-ascii 100),
    issue-height: uint,
    last-inspection-height: uint,
    estimated-value: uint,
    released: bool
  }
)

;; Quality certifications
(define-map quality-certifications
  uint
  {
    receipt-id: uint,
    inspector: principal,
    grade: (string-ascii 20),
    certification-height: uint,
    notes: (string-ascii 200),
    degradation-flagged: bool
  }
)

;; Receipt listings for sale
(define-map receipt-listings
  uint
  {
    seller: principal,
    price: uint,
    listed-height: uint
  }
)

;; Collateral tracking
(define-map warehouse-collateral-used
  principal
  uint
)

;; Private Functions

(define-private (calculate-required-collateral (receipt-value uint))
  (/ (* receipt-value (var-get collateral-ratio)) u100)
)

(define-private (update-warehouse-stats (warehouse principal) (value-change int))
  (let
    (
      (warehouse-data (unwrap! (map-get? warehouses warehouse) false))
      (current-value (get total-value-locked warehouse-data))
      (new-value (if (> value-change 0)
        (+ current-value (to-uint value-change))
        (if (>= current-value (to-uint (* value-change -1)))
          (- current-value (to-uint (* value-change -1)))
          u0
        )
      ))
    )
    (map-set warehouses
      warehouse
      (merge warehouse-data { total-value-locked: new-value })
    )
    true
  )
)

(define-private (check-warehouse-collateral (warehouse principal) (additional-value uint))
  (let
    (
      (warehouse-data (unwrap! (map-get? warehouses warehouse) false))
      (current-collateral (get collateral-deposited warehouse-data))
      (current-value (get total-value-locked warehouse-data))
      (new-total-value (+ current-value additional-value))
      (required-collateral (calculate-required-collateral new-total-value))
    )
    (<= required-collateral current-collateral)
  )
)

;; Public Functions - Administrative

(define-public (register-warehouse (warehouse principal) (name (string-ascii 100)) (location (string-ascii 200)))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (asserts! (is-none (map-get? warehouses warehouse)) err-already-exists)
    (let
      (
        (new-id (+ (var-get warehouse-counter) u1))
      )
      (map-set warehouses
        warehouse
        {
          warehouse-id: new-id,
          name: name,
          location: location,
          verified: true,
          collateral-deposited: u0,
          total-receipts-issued: u0,
          total-value-locked: u0,
          registration-height: burn-block-height
        }
      )
      (var-set warehouse-counter new-id)
      (ok new-id)
    )
  )
)

(define-public (register-inspector (inspector principal) (name (string-ascii 100)) (specialization (string-ascii 100)))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (asserts! (is-none (map-get? inspectors inspector)) err-already-exists)
    (let
      (
        (new-id (+ (var-get inspector-counter) u1))
      )
      (map-set inspectors
        inspector
        {
          inspector-id: new-id,
          name: name,
          specialization: specialization,
          verified: true,
          total-certifications: u0,
          registration-height: burn-block-height
        }
      )
      (var-set inspector-counter new-id)
      (ok new-id)
    )
  )
)

(define-public (update-collateral-requirement (new-ratio uint))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (asserts! (and (>= new-ratio u100) (<= new-ratio u300)) err-invalid-quantity)
    (var-set collateral-ratio new-ratio)
    (ok true)
  )
)

(define-public (update-issuance-fee (new-fee uint))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (var-set issuance-fee new-fee)
    (ok true)
  )
)

;; Public Functions - Warehouse Operations

(define-public (deposit-collateral)
  (let
    (
      (warehouse-data (unwrap! (map-get? warehouses tx-sender) err-warehouse-not-verified))
      (amount (stx-get-balance tx-sender))
    )
    (asserts! (get verified warehouse-data) err-warehouse-not-verified)
    (try! (stx-transfer? amount tx-sender (as-contract tx-sender)))
    (map-set warehouses
      tx-sender
      (merge warehouse-data {
        collateral-deposited: (+ (get collateral-deposited warehouse-data) amount)
      })
    )
    (ok amount)
  )
)

(define-public (issue-receipt 
  (commodity-type (string-ascii 50))
  (quantity uint)
  (unit (string-ascii 20))
  (quality-grade (string-ascii 20))
  (storage-location (string-ascii 100))
  (estimated-value uint)
  (recipient principal)
)
  (let
    (
      (warehouse-data (unwrap! (map-get? warehouses tx-sender) err-warehouse-not-verified))
      (new-receipt-id (+ (var-get receipt-counter) u1))
      (fee (var-get issuance-fee))
    )
    (asserts! (get verified warehouse-data) err-warehouse-not-verified)
    (asserts! (> quantity u0) err-invalid-quantity)
    (asserts! (> estimated-value u0) err-invalid-quantity)
    (asserts! (check-warehouse-collateral tx-sender estimated-value) err-insufficient-collateral)
    
    ;; Collect issuance fee for insurance pool
    (try! (stx-transfer? fee tx-sender (as-contract tx-sender)))
    (var-set insurance-pool (+ (var-get insurance-pool) fee))
    
    ;; Mint NFT to recipient
    (try! (nft-mint? commodity-receipt new-receipt-id recipient))
    
    ;; Store receipt data
    (map-set receipts
      new-receipt-id
      {
        warehouse: tx-sender,
        owner: recipient,
        commodity-type: commodity-type,
        quantity: quantity,
        unit: unit,
        quality-grade: quality-grade,
        storage-location: storage-location,
        issue-height: burn-block-height,
        last-inspection-height: burn-block-height,
        estimated-value: estimated-value,
        released: false
      }
    )
    
    ;; Update warehouse statistics
    (map-set warehouses
      tx-sender
      (merge warehouse-data {
        total-receipts-issued: (+ (get total-receipts-issued warehouse-data) u1),
        total-value-locked: (+ (get total-value-locked warehouse-data) estimated-value)
      })
    )
    
    (map-set warehouse-collateral-used
      tx-sender
      (+ (default-to u0 (map-get? warehouse-collateral-used tx-sender)) estimated-value)
    )
    
    (var-set receipt-counter new-receipt-id)
    (ok new-receipt-id)
  )
)

(define-public (release-commodity (receipt-id uint))
  (let
    (
      (receipt-data (unwrap! (map-get? receipts receipt-id) err-receipt-not-found))
      (receipt-owner (unwrap! (nft-get-owner? commodity-receipt receipt-id) err-receipt-not-found))
    )
    (asserts! (is-eq tx-sender (get warehouse receipt-data)) err-not-authorized)
    (asserts! (not (get released receipt-data)) err-receipt-released)
    
    ;; Burn the NFT
    (try! (nft-burn? commodity-receipt receipt-id receipt-owner))
    
    ;; Mark receipt as released
    (map-set receipts
      receipt-id
      (merge receipt-data { released: true })
    )
    
    ;; Update warehouse value locked
    (update-warehouse-stats (get warehouse receipt-data) (* -1 (to-int (get estimated-value receipt-data))))
    
    ;; Release collateral tracking
    (let
      (
        (warehouse (get warehouse receipt-data))
        (current-used (default-to u0 (map-get? warehouse-collateral-used warehouse)))
        (receipt-value (get estimated-value receipt-data))
      )
      (if (>= current-used receipt-value)
        (map-set warehouse-collateral-used warehouse (- current-used receipt-value))
        (map-set warehouse-collateral-used warehouse u0)
      )
    )
    
    (ok true)
  )
)

(define-public (update-storage-location (receipt-id uint) (new-location (string-ascii 100)))
  (let
    (
      (receipt-data (unwrap! (map-get? receipts receipt-id) err-receipt-not-found))
    )
    (asserts! (is-eq tx-sender (get warehouse receipt-data)) err-not-authorized)
    (asserts! (not (get released receipt-data)) err-receipt-released)
    (map-set receipts
      receipt-id
      (merge receipt-data { storage-location: new-location })
    )
    (ok true)
  )
)

;; Public Functions - Quality Management

(define-public (certify-quality 
  (receipt-id uint)
  (grade (string-ascii 20))
  (notes (string-ascii 200))
)
  (let
    (
      (inspector-data (unwrap! (map-get? inspectors tx-sender) err-inspector-not-verified))
      (receipt-data (unwrap! (map-get? receipts receipt-id) err-receipt-not-found))
    )
    (asserts! (get verified inspector-data) err-inspector-not-verified)
    (asserts! (not (get released receipt-data)) err-receipt-released)
    
    (map-set quality-certifications
      receipt-id
      {
        receipt-id: receipt-id,
        inspector: tx-sender,
        grade: grade,
        certification-height: burn-block-height,
        notes: notes,
        degradation-flagged: false
      }
    )
    
    (map-set receipts
      receipt-id
      (merge receipt-data {
        quality-grade: grade,
        last-inspection-height: burn-block-height
      })
    )
    
    (map-set inspectors
      tx-sender
      (merge inspector-data {
        total-certifications: (+ (get total-certifications inspector-data) u1)
      })
    )
    
    (ok true)
  )
)

(define-public (update-quality (receipt-id uint) (new-grade (string-ascii 20)))
  (let
    (
      (inspector-data (unwrap! (map-get? inspectors tx-sender) err-inspector-not-verified))
      (receipt-data (unwrap! (map-get? receipts receipt-id) err-receipt-not-found))
      (cert-data (unwrap! (map-get? quality-certifications receipt-id) err-receipt-not-found))
    )
    (asserts! (get verified inspector-data) err-inspector-not-verified)
    (asserts! (not (get released receipt-data)) err-receipt-released)
    
    (map-set quality-certifications
      receipt-id
      (merge cert-data {
        grade: new-grade,
        certification-height: burn-block-height
      })
    )
    
    (map-set receipts
      receipt-id
      (merge receipt-data {
        quality-grade: new-grade,
        last-inspection-height: burn-block-height
      })
    )
    
    (ok true)
  )
)

(define-public (flag-degradation (receipt-id uint))
  (let
    (
      (inspector-data (unwrap! (map-get? inspectors tx-sender) err-inspector-not-verified))
      (receipt-data (unwrap! (map-get? receipts receipt-id) err-receipt-not-found))
      (cert-data (unwrap! (map-get? quality-certifications receipt-id) err-receipt-not-found))
    )
    (asserts! (get verified inspector-data) err-inspector-not-verified)
    (asserts! (not (get released receipt-data)) err-receipt-released)
    
    (map-set quality-certifications
      receipt-id
      (merge cert-data { degradation-flagged: true })
    )
    
    (ok true)
  )
)

;; Public Functions - Trading & Ownership

(define-public (transfer-receipt (receipt-id uint) (recipient principal))
  (let
    (
      (receipt-data (unwrap! (map-get? receipts receipt-id) err-receipt-not-found))
      (current-owner (unwrap! (nft-get-owner? commodity-receipt receipt-id) err-receipt-not-found))
    )
    (asserts! (is-eq tx-sender current-owner) err-not-authorized)
    (asserts! (not (is-eq tx-sender recipient)) err-same-owner)
    (asserts! (not (get released receipt-data)) err-receipt-released)
    
    ;; Remove any existing listing
    (map-delete receipt-listings receipt-id)
    
    ;; Transfer NFT
    (try! (nft-transfer? commodity-receipt receipt-id tx-sender recipient))
    
    ;; Update receipt owner
    (map-set receipts
      receipt-id
      (merge receipt-data { owner: recipient })
    )
    
    (ok true)
  )
)

(define-public (set-sale-price (receipt-id uint) (price uint))
  (let
    (
      (receipt-data (unwrap! (map-get? receipts receipt-id) err-receipt-not-found))
      (current-owner (unwrap! (nft-get-owner? commodity-receipt receipt-id) err-receipt-not-found))
    )
    (asserts! (is-eq tx-sender current-owner) err-not-authorized)
    (asserts! (> price u0) err-invalid-price)
    (asserts! (not (get released receipt-data)) err-receipt-released)
    
    (map-set receipt-listings
      receipt-id
      {
        seller: tx-sender,
        price: price,
        listed-height: burn-block-height
      }
    )
    
    (ok true)
  )
)

(define-public (cancel-listing (receipt-id uint))
  (let
    (
      (listing-data (unwrap! (map-get? receipt-listings receipt-id) err-not-for-sale))
    )
    (asserts! (is-eq tx-sender (get seller listing-data)) err-not-authorized)
    (map-delete receipt-listings receipt-id)
    (ok true)
  )
)

(define-public (purchase-receipt (receipt-id uint))
  (let
    (
      (listing-data (unwrap! (map-get? receipt-listings receipt-id) err-not-for-sale))
      (receipt-data (unwrap! (map-get? receipts receipt-id) err-receipt-not-found))
      (seller (get seller listing-data))
      (price (get price listing-data))
    )
    (asserts! (not (is-eq tx-sender seller)) err-same-owner)
    (asserts! (not (get released receipt-data)) err-receipt-released)
    
    ;; Transfer payment to seller
    (try! (stx-transfer? price tx-sender seller))
    
    ;; Transfer NFT to buyer
    (try! (nft-transfer? commodity-receipt receipt-id seller tx-sender))
    
    ;; Update receipt owner
    (map-set receipts
      receipt-id
      (merge receipt-data { owner: tx-sender })
    )
    
    ;; Remove listing
    (map-delete receipt-listings receipt-id)
    
    (ok true)
  )
)

(define-public (split-receipt (receipt-id uint) (split-quantity uint))
  (let
    (
      (receipt-data (unwrap! (map-get? receipts receipt-id) err-receipt-not-found))
      (current-owner (unwrap! (nft-get-owner? commodity-receipt receipt-id) err-receipt-not-found))
      (original-quantity (get quantity receipt-data))
      (remaining-quantity (- original-quantity split-quantity))
      (new-receipt-id (+ (var-get receipt-counter) u1))
      (split-value (/ (* (get estimated-value receipt-data) split-quantity) original-quantity))
      (remaining-value (- (get estimated-value receipt-data) split-value))
    )
    (asserts! (is-eq tx-sender current-owner) err-not-authorized)
    (asserts! (and (> split-quantity u0) (< split-quantity original-quantity)) err-invalid-split)
    (asserts! (not (get released receipt-data)) err-receipt-released)
    
    ;; Update original receipt with remaining quantity
    (map-set receipts
      receipt-id
      (merge receipt-data {
        quantity: remaining-quantity,
        estimated-value: remaining-value
      })
    )
    
    ;; Create new receipt for split portion
    (try! (nft-mint? commodity-receipt new-receipt-id tx-sender))
    
    (map-set receipts
      new-receipt-id
      {
        warehouse: (get warehouse receipt-data),
        owner: tx-sender,
        commodity-type: (get commodity-type receipt-data),
        quantity: split-quantity,
        unit: (get unit receipt-data),
        quality-grade: (get quality-grade receipt-data),
        storage-location: (get storage-location receipt-data),
        issue-height: burn-block-height,
        last-inspection-height: (get last-inspection-height receipt-data),
        estimated-value: split-value,
        released: false
      }
    )
    
    (var-set receipt-counter new-receipt-id)
    (ok new-receipt-id)
  )
)

(define-public (merge-receipts (receipt-id-1 uint) (receipt-id-2 uint))
  (let
    (
      (receipt-1 (unwrap! (map-get? receipts receipt-id-1) err-receipt-not-found))
      (receipt-2 (unwrap! (map-get? receipts receipt-id-2) err-receipt-not-found))
      (owner-1 (unwrap! (nft-get-owner? commodity-receipt receipt-id-1) err-receipt-not-found))
      (owner-2 (unwrap! (nft-get-owner? commodity-receipt receipt-id-2) err-receipt-not-found))
    )
    (asserts! (is-eq tx-sender owner-1) err-not-authorized)
    (asserts! (is-eq owner-1 owner-2) err-not-authorized)
    (asserts! (is-eq (get warehouse receipt-1) (get warehouse receipt-2)) err-cannot-merge)
    (asserts! (is-eq (get commodity-type receipt-1) (get commodity-type receipt-2)) err-cannot-merge)
    (asserts! (is-eq (get storage-location receipt-1) (get storage-location receipt-2)) err-cannot-merge)
    (asserts! (not (get released receipt-1)) err-receipt-released)
    (asserts! (not (get released receipt-2)) err-receipt-released)
    
    ;; Burn second receipt
    (try! (nft-burn? commodity-receipt receipt-id-2 tx-sender))
    
    ;; Mark second receipt as released
    (map-set receipts
      receipt-id-2
      (merge receipt-2 { released: true })
    )
    
    ;; Update first receipt with combined quantities
    (map-set receipts
      receipt-id-1
      (merge receipt-1 {
        quantity: (+ (get quantity receipt-1) (get quantity receipt-2)),
        estimated-value: (+ (get estimated-value receipt-1) (get estimated-value receipt-2))
      })
    )
    
    (ok receipt-id-1)
  )
)

;; Read-only Functions

(define-read-only (get-receipt-details (receipt-id uint))
  (map-get? receipts receipt-id)
)

(define-read-only (get-warehouse-info (warehouse principal))
  (map-get? warehouses warehouse)
)

(define-read-only (get-inspector-info (inspector principal))
  (map-get? inspectors inspector)
)

(define-read-only (get-quality-certification (receipt-id uint))
  (map-get? quality-certifications receipt-id)
)

(define-read-only (get-receipt-listing (receipt-id uint))
  (map-get? receipt-listings receipt-id)
)

(define-read-only (get-receipt-owner (receipt-id uint))
  (ok (nft-get-owner? commodity-receipt receipt-id))
)

(define-read-only (check-collateral-status (warehouse principal))
  (let
    (
      (warehouse-data (unwrap! (map-get? warehouses warehouse) (err u404)))
      (collateral (get collateral-deposited warehouse-data))
      (value-locked (get total-value-locked warehouse-data))
      (required (calculate-required-collateral value-locked))
    )
    (ok {
      collateral-deposited: collateral,
      value-locked: value-locked,
      required-collateral: required,
      is-healthy: (>= collateral required)
    })
  )
)

(define-read-only (get-collateral-ratio)
  (ok (var-get collateral-ratio))
)

(define-read-only (get-issuance-fee)
  (ok (var-get issuance-fee))
)

(define-read-only (get-insurance-pool-balance)
  (ok (var-get insurance-pool))
)

(define-read-only (get-total-receipts)
  (ok (var-get receipt-counter))
)

(define-read-only (get-total-warehouses)
  (ok (var-get warehouse-counter))
)

(define-read-only (get-total-inspectors)
  (ok (var-get inspector-counter))
)

;; title: agro-storage-proofs
;; version:
;; summary:
;; description:

;; traits
;;

;; token definitions
;;

;; constants
;;

;; data vars
;;

;; data maps
;;

;; public functions
;;

;; read only functions
;;

;; private functions
;;

