;; PixelVault: On-Chain NFT Collection

;; SIP-009 NFT Trait
(define-trait nft-trait
  (
    (get-last-token-id () (response uint uint))
    (get-token-uri (uint) (response (optional (string-ascii 256)) uint))
    (get-owner (uint) (response (optional principal) uint))
    (transfer (uint principal principal) (response bool uint))
  )
)

;; Error Definitions
(define-constant ERR_OWNER_ONLY (err u700))
(define-constant ERR_TOKEN_NOT_FOUND (err u701))
(define-constant ERR_NOT_TOKEN_OWNER (err u702))
(define-constant ERR_TRANSFER_BLOCKED (err u703))
(define-constant ERR_MINTING_CLOSED (err u704))
(define-constant ERR_COLLECTION_FULL (err u705))
(define-constant ERR_ALREADY_MINTED (err u706))
(define-constant ERR_INVALID_PRICE (err u707))
(define-constant ERR_INSUFFICIENT_PAYMENT (err u708))
(define-constant ERR_APPROVAL_MISSING (err u709))
(define-constant ERR_ROYALTY_TOO_HIGH (err u710))
(define-constant ERR_EMPTY_URI (err u711))

;; Collection Settings
(define-constant COLLECTION_NAME "PixelVault")
(define-constant COLLECTION_SYMBOL "PVLT")
(define-constant MAX_SUPPLY u10000)
(define-constant MAX_ROYALTY_BPS u1000)
(define-constant ROYALTY_DENOMINATOR u10000)

;; State
(define-non-fungible-token pixel-vault-nft uint)

(define-data-var collection-owner principal tx-sender)
(define-data-var mint-price uint u10000000)
(define-data-var royalty-bps uint u250)
(define-data-var minting-open bool false)
(define-data-var token-cursor uint u0)
(define-data-var base-uri (string-ascii 200) "https://pixelvault.io/meta/")
(define-data-var collection-locked bool false)

(define-map token-metadata
  { token-id: uint }
  {
    uri: (string-ascii 256),
    minted-at: uint,
    minter: principal,
    edition: uint
  }
)

(define-map token-approvals
  { token-id: uint }
  { approved: principal }
)

(define-map operator-approvals
  { owner: principal, operator: principal }
  { approved: bool }
)

(define-map token-royalty
  { token-id: uint }
  { bps: uint }
)

;; Helpers

(define-private (is-collection-owner)
  (is-eq tx-sender (var-get collection-owner))
)

(define-private (is-approved-for (token-id uint) (caller principal))
  (let (
    (token-owner (unwrap! (nft-get-owner? pixel-vault-nft token-id) false))
  )
    (or
      (is-eq caller token-owner)
      (is-eq (some caller) (get approved (map-get? token-approvals { token-id: token-id })))
      (default-to false (get approved (map-get? operator-approvals { owner: token-owner, operator: caller })))
    )
  )
)

(define-private (compute-royalty (sale-price uint) (token-id uint))
  (let (
    (bps (default-to (var-get royalty-bps) (get bps (map-get? token-royalty { token-id: token-id }))))
  )
    (/ (* sale-price bps) ROYALTY_DENOMINATOR)
  )
)

;; Admin Functions

(define-public (set-mint-price (new-price uint))
  (begin
    (asserts! (is-collection-owner) ERR_OWNER_ONLY)
    (asserts! (> new-price u0) ERR_INVALID_PRICE)
    (var-set mint-price new-price)
    (ok true)
  )
)

(define-public (set-minting-open (open bool))
  (begin
    (asserts! (is-collection-owner) ERR_OWNER_ONLY)
    (var-set minting-open open)
    (ok true)
  )
)

(define-public (set-base-uri (new-uri (string-ascii 200)))
  (begin
    (asserts! (is-collection-owner) ERR_OWNER_ONLY)
    (asserts! (not (var-get collection-locked)) ERR_TRANSFER_BLOCKED)
    (asserts! (> (len new-uri) u0) ERR_EMPTY_URI)
    (var-set base-uri new-uri)
    (ok true)
  )
)

(define-public (set-royalty-bps (new-bps uint))
  (begin
    (asserts! (is-collection-owner) ERR_OWNER_ONLY)
    (asserts! (<= new-bps MAX_ROYALTY_BPS) ERR_ROYALTY_TOO_HIGH)
    (var-set royalty-bps new-bps)
    (ok true)
  )
)

(define-public (set-token-royalty-override (token-id uint) (bps uint))
  (begin
    (asserts! (is-collection-owner) ERR_OWNER_ONLY)
    (asserts! (<= bps MAX_ROYALTY_BPS) ERR_ROYALTY_TOO_HIGH)
    (asserts! (is-some (nft-get-owner? pixel-vault-nft token-id)) ERR_TOKEN_NOT_FOUND)
    (map-set token-royalty { token-id: token-id } { bps: bps })
    (ok true)
  )
)

(define-public (lock-collection)
  (begin
    (asserts! (is-collection-owner) ERR_OWNER_ONLY)
    (var-set collection-locked true)
    (ok true)
  )
)

(define-public (transfer-ownership (new-owner principal))
  (begin
    (asserts! (is-collection-owner) ERR_OWNER_ONLY)
    (var-set collection-owner new-owner)
    (ok true)
  )
)

(define-public (reserve-mint (recipient principal) (uri (string-ascii 256)))
  (let (
    (next-id (+ (var-get token-cursor) u1))
  )
    (asserts! (is-collection-owner) ERR_OWNER_ONLY)
    (asserts! (< (var-get token-cursor) MAX_SUPPLY) ERR_COLLECTION_FULL)
    (asserts! (> (len uri) u0) ERR_EMPTY_URI)
    (try! (nft-mint? pixel-vault-nft next-id recipient))
    (map-set token-metadata
      { token-id: next-id }
      {
        uri: uri,
        minted-at: block-height,
        minter: recipient,
        edition: next-id
      }
    )
    (var-set token-cursor next-id)
    (ok next-id)
  )
)

;; Public Mint

(define-public (public-mint (uri (string-ascii 256)))
  (let (
    (next-id (+ (var-get token-cursor) u1))
    (price (var-get mint-price))
  )
    (asserts! (var-get minting-open) ERR_MINTING_CLOSED)
    (asserts! (< (var-get token-cursor) MAX_SUPPLY) ERR_COLLECTION_FULL)
    (asserts! (> (len uri) u0) ERR_EMPTY_URI)
    (try! (stx-transfer? price tx-sender (var-get collection-owner)))
    (try! (nft-mint? pixel-vault-nft next-id tx-sender))
    (map-set token-metadata
      { token-id: next-id }
      {
        uri: uri,
        minted-at: block-height,
        minter: tx-sender,
        edition: next-id
      }
    )
    (var-set token-cursor next-id)
    (ok next-id)
  )
)

;; SIP-009 Transfer

(define-public (transfer (token-id uint) (sender principal) (recipient principal))
  (begin
    (asserts! (is-eq tx-sender sender) ERR_NOT_TOKEN_OWNER)
    (asserts! (is-some (nft-get-owner? pixel-vault-nft token-id)) ERR_TOKEN_NOT_FOUND)
    (asserts! (is-eq (some sender) (nft-get-owner? pixel-vault-nft token-id)) ERR_NOT_TOKEN_OWNER)
    (map-delete token-approvals { token-id: token-id })
    (nft-transfer? pixel-vault-nft token-id sender recipient)
  )
)

(define-public (transfer-from (token-id uint) (sender principal) (recipient principal))
  (begin
    (asserts! (is-approved-for token-id tx-sender) ERR_APPROVAL_MISSING)
    (asserts! (is-eq (some sender) (nft-get-owner? pixel-vault-nft token-id)) ERR_NOT_TOKEN_OWNER)
    (map-delete token-approvals { token-id: token-id })
    (nft-transfer? pixel-vault-nft token-id sender recipient)
  )
)

(define-public (approve (token-id uint) (approved principal))
  (begin
    (asserts! (is-eq (some tx-sender) (nft-get-owner? pixel-vault-nft token-id)) ERR_NOT_TOKEN_OWNER)
    (map-set token-approvals { token-id: token-id } { approved: approved })
    (ok true)
  )
)

(define-public (set-approval-for-all (operator principal) (approved bool))
  (begin
    (map-set operator-approvals { owner: tx-sender, operator: operator } { approved: approved })
    (ok true)
  )
)

(define-public (buy-now (token-id uint) (max-price uint))
  (let (
    (owner (unwrap! (nft-get-owner? pixel-vault-nft token-id) ERR_TOKEN_NOT_FOUND))
    (price (var-get mint-price))
    (royalty-amount (compute-royalty price token-id))
    (seller-proceeds (- price royalty-amount))
  )
    (asserts! (>= max-price price) ERR_INSUFFICIENT_PAYMENT)
    (asserts! (not (is-eq owner tx-sender)) ERR_NOT_TOKEN_OWNER)
    (try! (stx-transfer? royalty-amount tx-sender (var-get collection-owner)))
    (try! (stx-transfer? seller-proceeds tx-sender owner))
    (map-delete token-approvals { token-id: token-id })
    (try! (nft-transfer? pixel-vault-nft token-id owner tx-sender))
    (ok { price-paid: price, royalty-paid: royalty-amount })
  )
)

;; Read-Only Functions

(define-read-only (get-last-token-id)
  (ok (var-get token-cursor))
)

(define-read-only (get-token-uri (token-id uint))
  (match (map-get? token-metadata { token-id: token-id })
    meta (ok (some (get uri meta)))
    (ok none)
  )
)

(define-read-only (get-owner (token-id uint))
  (ok (nft-get-owner? pixel-vault-nft token-id))
)

(define-read-only (get-token-metadata (token-id uint))
  (map-get? token-metadata { token-id: token-id })
)

(define-read-only (get-collection-info)
  (ok {
    name: COLLECTION_NAME,
    symbol: COLLECTION_SYMBOL,
    max-supply: MAX_SUPPLY,
    total-minted: (var-get token-cursor),
    mint-price: (var-get mint-price),
    minting-open: (var-get minting-open),
    royalty-bps: (var-get royalty-bps),
    collection-locked: (var-get collection-locked)
  })
)

(define-read-only (get-approved (token-id uint))
  (get approved (map-get? token-approvals { token-id: token-id }))
)

(define-read-only (is-approved-for-all (owner principal) (operator principal))
  (default-to false (get approved (map-get? operator-approvals { owner: owner, operator: operator })))
)

(define-read-only (get-royalty-info (token-id uint) (sale-price uint))
  (ok {
    recipient: (var-get collection-owner),
    amount: (compute-royalty sale-price token-id),
    bps: (default-to (var-get royalty-bps) (get bps (map-get? token-royalty { token-id: token-id })))
  })
)