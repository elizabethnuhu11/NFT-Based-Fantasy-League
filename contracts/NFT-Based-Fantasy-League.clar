(define-non-fungible-token fantasy-player uint)

(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-not-token-owner (err u101))
(define-constant err-token-not-found (err u102))
(define-constant err-invalid-stats (err u103))
(define-constant err-insufficient-funds (err u104))
(define-constant err-already-in-league (err u105))
(define-constant err-league-full (err u106))

(define-constant err-listing-not-found (err u107))
(define-constant err-cannot-buy-own-listing (err u108))
(define-constant err-player-in-league (err u109))
(define-constant err-invalid-price (err u110))

(define-constant err-rental-not-found (err u111))
(define-constant err-rental-expired (err u112))
(define-constant err-rental-active (err u113))
(define-constant err-invalid-duration (err u114))
(define-constant err-cannot-rent-own-player (err u115))

(define-constant err-invalid-boost (err u116))
(define-constant err-boost-too-high (err u117))
(define-constant err-training-active (err u118))

(define-data-var training-price uint u500000)

(define-data-var trading-fee-percent uint u5)

(define-data-var token-id-nonce uint u1)
(define-data-var league-id-nonce uint u1)
(define-data-var mint-price uint u1000000)

(define-map player-stats uint {
  attack: uint,
  defense: uint,
  speed: uint,
  stamina: uint,
  experience: uint,
  position: (string-ascii 10)
})

(define-map token-uris uint (string-ascii 256))

(define-map leagues uint {
  name: (string-ascii 50),
  owner: principal,
  max-players: uint,
  current-players: uint,
  entry-fee: uint,
  prize-pool: uint,
  season-start: uint,
  is-active: bool
})

(define-map league-players uint (list 20 uint))
(define-map player-leagues uint uint)
(define-map weekly-scores { league-id: uint, player-id: uint, week: uint } uint)

(define-read-only (get-last-token-id)
  (ok (- (var-get token-id-nonce) u1))
)

(define-read-only (get-token-uri (token-id uint))
  (ok (map-get? token-uris token-id))
)

(define-read-only (get-owner (token-id uint))
  (ok (nft-get-owner? fantasy-player token-id))
)

(define-read-only (get-player-stats (token-id uint))
  (map-get? player-stats token-id)
)

(define-read-only (get-league-info (league-id uint))
  (map-get? leagues league-id)
)

(define-read-only (get-league-players (league-id uint))
  (default-to (list) (map-get? league-players league-id))
)

(define-read-only (get-player-score (league-id uint) (player-id uint) (week uint))
  (map-get? weekly-scores { league-id: league-id, player-id: player-id, week: week })
)

(define-read-only (calculate-player-performance (token-id uint))
  (let ((stats (unwrap! (get-player-stats token-id) u0)))
    (+ 
      (* (get attack stats) u2)
      (* (get defense stats) u1)
      (* (get speed stats) u3)
      (* (get stamina stats) u1)
      (* (get experience stats) u2)
    )
  )
)

(define-public (mint-player (recipient principal) (position (string-ascii 10)) (uri (string-ascii 256)))
  (let ((token-id (var-get token-id-nonce)))
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (try! (stx-transfer? (var-get mint-price) tx-sender contract-owner))
    (try! (nft-mint? fantasy-player token-id recipient))
    (map-set player-stats token-id {
      attack: (+ u50 (mod (+ stacks-block-height token-id) u31)),
      defense: (+ u50 (mod (+ stacks-block-height token-id u1) u31)),
      speed: (+ u50 (mod (+ stacks-block-height token-id u2) u31)),
      stamina: (+ u50 (mod (+ stacks-block-height token-id u3) u31)),
      experience: u0,
      position: position
    })
    (map-set token-uris token-id uri)
    (var-set token-id-nonce (+ token-id u1))
    (ok token-id)
  )
)


(define-public (transfer (token-id uint) (sender principal) (recipient principal))
  (begin
    (asserts! (is-eq tx-sender sender) err-not-token-owner)
    (nft-transfer? fantasy-player token-id sender recipient)
  )
)

(define-public (update-player-stats (token-id uint) (attack uint) (defense uint) (speed uint) (stamina uint))
  (let ((current-stats (unwrap! (get-player-stats token-id) err-token-not-found)))
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (asserts! (and (>= attack u1) (<= attack u100)) err-invalid-stats)
    (asserts! (and (>= defense u1) (<= defense u100)) err-invalid-stats)
    (asserts! (and (>= speed u1) (<= speed u100)) err-invalid-stats)
    (asserts! (and (>= stamina u1) (<= stamina u100)) err-invalid-stats)
    (map-set player-stats token-id (merge current-stats {
      attack: attack,
      defense: defense,
      speed: speed,
      stamina: stamina
    }))
    (ok true)
  )
)

(define-public (gain-experience (token-id uint) (exp-gained uint))
  (let ((current-stats (unwrap! (get-player-stats token-id) err-token-not-found)))
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (map-set player-stats token-id (merge current-stats {
      experience: (+ (get experience current-stats) exp-gained)
    }))
    (ok true)
  )
)

(define-public (create-league (name (string-ascii 50)) (max-players uint) (entry-fee uint))
  (let ((league-id (var-get league-id-nonce)))
    (map-set leagues league-id {
      name: name,
      owner: tx-sender,
      max-players: max-players,
      current-players: u0,
      entry-fee: entry-fee,
      prize-pool: u0,
      season-start: stacks-block-height,
      is-active: true
    })
    (var-set league-id-nonce (+ league-id u1))
    (ok league-id)
  )
)

(define-public (join-league (league-id uint) (player-id uint))
  (let (
    (league (unwrap! (get-league-info league-id) err-token-not-found))
    (current-players-list (get-league-players league-id))
  )
    (asserts! (is-eq tx-sender (unwrap! (nft-get-owner? fantasy-player player-id) err-not-token-owner)) err-not-token-owner)
    (asserts! (get is-active league) err-token-not-found)
    (asserts! (< (len current-players-list) (get max-players league)) err-league-full)
    (asserts! (is-none (map-get? player-leagues player-id)) err-already-in-league)
    (try! (stx-transfer? (get entry-fee league) tx-sender (get owner league)))
    (map-set league-players league-id (unwrap! (as-max-len? (append current-players-list player-id) u20) err-league-full))
    (map-set player-leagues player-id league-id)
    (map-set leagues league-id (merge league {
      current-players: (+ (get current-players league) u1),
      prize-pool: (+ (get prize-pool league) (get entry-fee league))
    }))
    (ok true)
  )
)

(define-public (set-weekly-score (league-id uint) (player-id uint) (week uint))
  (let (
    (league (unwrap! (get-league-info league-id) err-token-not-found))
    (performance (calculate-player-performance player-id))
    (randomness (mod (+ stacks-block-height player-id week) u100))
    (final-score (+ performance randomness))
  )
    (asserts! (is-eq tx-sender (get owner league)) err-owner-only)
    (asserts! (get is-active league) err-token-not-found)
    (map-set weekly-scores { league-id: league-id, player-id: player-id, week: week } final-score)
    (try! (gain-experience player-id u5))
    (ok final-score)
  )
)

(define-public (end-season (league-id uint))
  (let ((league (unwrap! (get-league-info league-id) err-token-not-found)))
    (asserts! (is-eq tx-sender (get owner league)) err-owner-only)
    (asserts! (get is-active league) err-token-not-found)
    (map-set leagues league-id (merge league { is-active: false }))
    (ok true)
  )
)

(define-public (set-mint-price (new-price uint))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (var-set mint-price new-price)
    (ok true)
  )
)

(define-public (withdraw-fees)
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (try! (as-contract (stx-transfer? (stx-get-balance tx-sender) tx-sender contract-owner)))
    (ok true)
  )
)



(define-map player-listings uint {
  seller: principal,
  price: uint,
  listed-at: uint
})

(define-map marketplace-stats principal {
  total-sales: uint,
  total-purchases: uint
})

(define-read-only (get-player-listing (token-id uint))
  (map-get? player-listings token-id)
)

(define-read-only (get-user-marketplace-stats (user principal))
  (default-to { total-sales: u0, total-purchases: u0 } 
    (map-get? marketplace-stats user))
)

(define-read-only (calculate-trading-fee (price uint))
  (/ (* price (var-get trading-fee-percent)) u100)
)

(define-public (list-player-for-sale (token-id uint) (price uint))
  (let ((token-owner (unwrap! (nft-get-owner? fantasy-player token-id) err-token-not-found)))
    (asserts! (is-eq tx-sender token-owner) err-not-token-owner)
    (asserts! (> price u0) err-invalid-price)
    (asserts! (is-none (map-get? player-leagues token-id)) err-player-in-league)
    (map-set player-listings token-id {
      seller: tx-sender,
      price: price,
      listed-at: stacks-block-height
    })
    (ok true)
  )
)

(define-public (remove-listing (token-id uint))
  (let ((listing (unwrap! (get-player-listing token-id) err-listing-not-found)))
    (asserts! (is-eq tx-sender (get seller listing)) err-not-token-owner)
    (map-delete player-listings token-id)
    (ok true)
  )
)

(define-public (purchase-player (token-id uint))
  (let (
    (listing (unwrap! (get-player-listing token-id) err-listing-not-found))
    (seller (get seller listing))
    (price (get price listing))
    (trading-fee (calculate-trading-fee price))
    (seller-amount (- price trading-fee))
    (buyer-stats (get-user-marketplace-stats tx-sender))
    (seller-stats (get-user-marketplace-stats seller))
  )
    (asserts! (not (is-eq tx-sender seller)) err-cannot-buy-own-listing)
    (try! (stx-transfer? price tx-sender seller))
    (try! (stx-transfer? trading-fee tx-sender contract-owner))
    (try! (nft-transfer? fantasy-player token-id seller tx-sender))
    (map-delete player-listings token-id)
    (map-set marketplace-stats tx-sender (merge buyer-stats {
      total-purchases: (+ (get total-purchases buyer-stats) u1)
    }))
    (map-set marketplace-stats seller (merge seller-stats {
      total-sales: (+ (get total-sales seller-stats) u1)
    }))
    (ok true)
  )
)

(define-public (set-trading-fee (new-fee uint))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (asserts! (<= new-fee u10) err-invalid-stats)
    (var-set trading-fee-percent new-fee)
    (ok true)
  )
)

(define-map player-rentals uint {
  renter: principal,
  rental-price: uint,
  rental-start: uint,
  rental-end: uint,
  is-active: bool
})

(define-map rental-offers uint {
  owner: principal,
  price-per-block: uint,
  min-duration: uint,
  max-duration: uint,
  available: bool
})

(define-read-only (get-rental-offer (token-id uint))
  (map-get? rental-offers token-id)
)

(define-read-only (get-active-rental (token-id uint))
  (map-get? player-rentals token-id)
)

(define-read-only (is-rental-active (token-id uint))
  (match (get-active-rental token-id)
    rental (and (get is-active rental) (< stacks-block-height (get rental-end rental)))
    false
  )
)

(define-public (create-rental-offer (token-id uint) (price-per-block uint) (min-duration uint) (max-duration uint))
  (let ((token-owner (unwrap! (nft-get-owner? fantasy-player token-id) err-token-not-found)))
    (asserts! (is-eq tx-sender token-owner) err-not-token-owner)
    (asserts! (not (is-rental-active token-id)) err-rental-active)
    (asserts! (is-none (map-get? player-leagues token-id)) err-player-in-league)
    (asserts! (> max-duration min-duration) err-invalid-duration)
    (asserts! (> price-per-block u0) err-invalid-price)
    (map-set rental-offers token-id {
      owner: tx-sender,
      price-per-block: price-per-block,
      min-duration: min-duration,
      max-duration: max-duration,
      available: true
    })
    (ok true)
  )
)

(define-public (rent-player (token-id uint) (duration uint))
  (let (
    (offer (unwrap! (get-rental-offer token-id) err-rental-not-found))
    (owner (get owner offer))
    (total-cost (* (get price-per-block offer) duration))
    (rental-end-block (+ stacks-block-height duration))
  )
    (asserts! (get available offer) err-rental-not-found)
    (asserts! (not (is-eq tx-sender owner)) err-cannot-rent-own-player)
    (asserts! (>= duration (get min-duration offer)) err-invalid-duration)
    (asserts! (<= duration (get max-duration offer)) err-invalid-duration)
    (try! (stx-transfer? total-cost tx-sender (as-contract tx-sender)))
    (map-set player-rentals token-id {
      renter: tx-sender,
      rental-price: total-cost,
      rental-start: stacks-block-height,
      rental-end: rental-end-block,
      is-active: true
    })
    (map-set rental-offers token-id (merge offer { available: false }))
    (ok rental-end-block)
  )
)

(define-public (claim-rental-payment (token-id uint))
  (let (
    (rental (unwrap! (get-active-rental token-id) err-rental-not-found))
    (offer (unwrap! (get-rental-offer token-id) err-rental-not-found))
  )
    (asserts! (is-eq tx-sender (get owner offer)) err-not-token-owner)
    (asserts! (get is-active rental) err-rental-not-found)
    (asserts! (>= stacks-block-height (get rental-end rental)) err-rental-active)
    (try! (as-contract (stx-transfer? (get rental-price rental) tx-sender (get owner offer))))
    (map-set player-rentals token-id (merge rental { is-active: false }))
    (map-set rental-offers token-id (merge offer { available: true }))
    (ok (get rental-price rental))
  )
)

(define-map training-boosts uint {
  attack-boost: uint,
  defense-boost: uint,
  speed-boost: uint,
  stamina-boost: uint,
  boost-end-block: uint
})

(define-read-only (get-training-boost (token-id uint))
  (match (map-get? training-boosts token-id)
    boost (if (> (get boost-end-block boost) stacks-block-height)
      (some boost)
      none)
    none
  )
)

(define-read-only (get-boosted-stats (token-id uint))
  (let (
    (base-stats (unwrap! (get-player-stats token-id) none))
    (boost (get-training-boost token-id))
  )
    (match boost
      active-boost (some {
        attack: (+ (get attack base-stats) (get attack-boost active-boost)),
        defense: (+ (get defense base-stats) (get defense-boost active-boost)),
        speed: (+ (get speed base-stats) (get speed-boost active-boost)),
        stamina: (+ (get stamina base-stats) (get stamina-boost active-boost)),
        experience: (get experience base-stats),
        position: (get position base-stats)
      })
      (some base-stats)
    )
  )
)

(define-public (train-player (token-id uint) (attack-boost uint) (defense-boost uint) (speed-boost uint) (stamina-boost uint) (duration uint))
  (let (
    (token-owner (unwrap! (nft-get-owner? fantasy-player token-id) err-token-not-found))
    (total-boost (+ attack-boost defense-boost speed-boost stamina-boost))
    (boost-end (+ stacks-block-height duration))
  )
    (asserts! (is-eq tx-sender token-owner) err-not-token-owner)
    (asserts! (is-none (get-training-boost token-id)) err-training-active)
    (asserts! (and (<= attack-boost u20) (<= defense-boost u20) (<= speed-boost u20) (<= stamina-boost u20)) err-boost-too-high)
    (asserts! (> total-boost u0) err-invalid-boost)
    (asserts! (and (> duration u0) (<= duration u1000)) err-invalid-duration)
    (try! (stx-transfer? (var-get training-price) tx-sender (as-contract tx-sender)))
    (map-set training-boosts token-id {
      attack-boost: attack-boost,
      defense-boost: defense-boost,
      speed-boost: speed-boost,
      stamina-boost: stamina-boost,
      boost-end-block: boost-end
    })
    (ok boost-end)
  )
)