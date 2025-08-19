(define-non-fungible-token fantasy-player uint)

(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-not-token-owner (err u101))
(define-constant err-token-not-found (err u102))
(define-constant err-invalid-stats (err u103))
(define-constant err-insufficient-funds (err u104))
(define-constant err-already-in-league (err u105))
(define-constant err-league-full (err u106))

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
