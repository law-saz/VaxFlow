;; title: VaxFlow
;; version: 1.0.0
;; summary: Verifiable supply chain protocol for vaccine units with cold chain monitoring
;; description: Tokenizes vaccine units and monitors cold chain data via decentralized oracles

;; traits
;;

;; token definitions
;; Each vaccine unit is represented as a unique NFT
(define-non-fungible-token vaccine-unit uint)

;; constants
(define-constant CONTRACT-OWNER tx-sender)
(define-constant ERR-NOT-AUTHORIZED (err u100))
(define-constant ERR-VACCINE-NOT-FOUND (err u101))
(define-constant ERR-VACCINE-ALREADY-EXISTS (err u102))
(define-constant ERR-INVALID-TEMPERATURE (err u103))
(define-constant ERR-ORACLE-NOT-REGISTERED (err u104))
(define-constant ERR-VACCINE-COMPROMISED (err u105))
(define-constant ERR-INVALID-STATUS (err u106))
(define-constant ERR-TRANSFER-NOT-ALLOWED (err u107))
(define-constant ERR-ALREADY-REGISTERED (err u108))

;; Temperature thresholds (in tenths of degrees Celsius for precision)
;; Valid range: -80C to 8C (-800 to 80 in tenths)
(define-constant MIN-SAFE-TEMP -800)
(define-constant MAX-SAFE-TEMP 80)

;; Vaccine status constants
(define-constant STATUS-MANUFACTURED u1)
(define-constant STATUS-IN-TRANSIT u2)
(define-constant STATUS-IN-STORAGE u3)
(define-constant STATUS-DELIVERED u4)
(define-constant STATUS-ADMINISTERED u5)
(define-constant STATUS-COMPROMISED u6)

;; data vars
(define-data-var vaccine-counter uint u0)
(define-data-var oracle-count uint u0)

;; data maps

;; Vaccine unit metadata
(define-map vaccine-metadata uint {
    batch-id: (string-ascii 32),
    manufacturer: principal,
    manufacture-date: uint,
    expiry-date: uint,
    vaccine-type: (string-ascii 64),
    current-holder: principal,
    status: uint,
    is-compromised: bool
})

;; Cold chain temperature readings
(define-map temperature-readings { vaccine-id: uint, reading-index: uint } {
    temperature: int,
    timestamp: uint,
    location: (string-ascii 64),
    oracle: principal
})

;; Track number of readings per vaccine
(define-map reading-count uint uint)

;; Registered oracles that can submit temperature data
(define-map registered-oracles principal {
    name: (string-ascii 64),
    registered-at: uint,
    is-active: bool,
    readings-submitted: uint
})

;; Supply chain custody log
(define-map custody-log { vaccine-id: uint, transfer-index: uint } {
    from: principal,
    to: principal,
    timestamp: uint,
    location: (string-ascii 64),
    notes: (string-ascii 128)
})

;; Track number of transfers per vaccine
(define-map transfer-count uint uint)

;; Authorized handlers (manufacturers, distributors, healthcare facilities)
(define-map authorized-handlers principal {
    handler-type: (string-ascii 32),
    name: (string-ascii 64),
    is-active: bool,
    registered-at: uint
})

;; public functions

;; Register a new authorized handler
(define-public (register-handler (handler principal) (handler-type (string-ascii 32)) (name (string-ascii 64)))
    (begin
        (asserts! (is-eq tx-sender CONTRACT-OWNER) ERR-NOT-AUTHORIZED)
        (asserts! (is-none (map-get? authorized-handlers handler)) ERR-ALREADY-REGISTERED)
        (ok (map-set authorized-handlers handler {
            handler-type: handler-type,
            name: name,
            is-active: true,
            registered-at: stacks-block-height
        }))
    )
)

;; Register a new oracle
(define-public (register-oracle (oracle principal) (name (string-ascii 64)))
    (begin
        (asserts! (is-eq tx-sender CONTRACT-OWNER) ERR-NOT-AUTHORIZED)
        (asserts! (is-none (map-get? registered-oracles oracle)) ERR-ALREADY-REGISTERED)
        (var-set oracle-count (+ (var-get oracle-count) u1))
        (ok (map-set registered-oracles oracle {
            name: name,
            registered-at: stacks-block-height,
            is-active: true,
            readings-submitted: u0
        }))
    )
)

;; Deactivate an oracle
(define-public (deactivate-oracle (oracle principal))
    (let ((oracle-data (unwrap! (map-get? registered-oracles oracle) ERR-ORACLE-NOT-REGISTERED)))
        (asserts! (is-eq tx-sender CONTRACT-OWNER) ERR-NOT-AUTHORIZED)
        (ok (map-set registered-oracles oracle (merge oracle-data { is-active: false })))
    )
)

;; Mint a new vaccine unit (only by authorized manufacturers)
(define-public (mint-vaccine
    (batch-id (string-ascii 32))
    (expiry-date uint)
    (vaccine-type (string-ascii 64)))
    (let (
        (handler-data (unwrap! (map-get? authorized-handlers tx-sender) ERR-NOT-AUTHORIZED))
        (new-id (+ (var-get vaccine-counter) u1))
    )
        (asserts! (get is-active handler-data) ERR-NOT-AUTHORIZED)
        (asserts! (is-eq (get handler-type handler-data) "manufacturer") ERR-NOT-AUTHORIZED)

        ;; Mint the NFT
        (try! (nft-mint? vaccine-unit new-id tx-sender))

        ;; Store metadata
        (map-set vaccine-metadata new-id {
            batch-id: batch-id,
            manufacturer: tx-sender,
            manufacture-date: stacks-block-height,
            expiry-date: expiry-date,
            vaccine-type: vaccine-type,
            current-holder: tx-sender,
            status: STATUS-MANUFACTURED,
            is-compromised: false
        })

        ;; Initialize reading and transfer counts
        (map-set reading-count new-id u0)
        (map-set transfer-count new-id u0)

        ;; Update counter
        (var-set vaccine-counter new-id)

        (ok new-id)
    )
)

;; Submit temperature reading (only by registered oracles)
(define-public (submit-temperature-reading
    (vaccine-id uint)
    (temperature int)
    (location (string-ascii 64)))
    (let (
        (oracle-data (unwrap! (map-get? registered-oracles tx-sender) ERR-ORACLE-NOT-REGISTERED))
        (vaccine-data (unwrap! (map-get? vaccine-metadata vaccine-id) ERR-VACCINE-NOT-FOUND))
        (current-reading-count (default-to u0 (map-get? reading-count vaccine-id)))
    )
        (asserts! (get is-active oracle-data) ERR-ORACLE-NOT-REGISTERED)
        (asserts! (not (get is-compromised vaccine-data)) ERR-VACCINE-COMPROMISED)

        ;; Store the temperature reading
        (map-set temperature-readings
            { vaccine-id: vaccine-id, reading-index: current-reading-count }
            {
                temperature: temperature,
                timestamp: stacks-block-height,
                location: location,
                oracle: tx-sender
            }
        )

        ;; Update reading count
        (map-set reading-count vaccine-id (+ current-reading-count u1))

        ;; Update oracle stats
        (map-set registered-oracles tx-sender
            (merge oracle-data { readings-submitted: (+ (get readings-submitted oracle-data) u1) }))

        ;; Check if temperature is out of safe range
        (if (or (< temperature MIN-SAFE-TEMP) (> temperature MAX-SAFE-TEMP))
            (begin
                ;; Mark vaccine as compromised
                (map-set vaccine-metadata vaccine-id (merge vaccine-data {
                    is-compromised: true,
                    status: STATUS-COMPROMISED
                }))
                (ok { recorded: true, compromised: true })
            )
            (ok { recorded: true, compromised: false })
        )
    )
)

;; Transfer vaccine custody (supply chain movement)
(define-public (transfer-custody
    (vaccine-id uint)
    (recipient principal)
    (location (string-ascii 64))
    (notes (string-ascii 128)))
    (let (
        (vaccine-data (unwrap! (map-get? vaccine-metadata vaccine-id) ERR-VACCINE-NOT-FOUND))
        (recipient-data (unwrap! (map-get? authorized-handlers recipient) ERR-NOT-AUTHORIZED))
        (current-transfer-count (default-to u0 (map-get? transfer-count vaccine-id)))
    )
        ;; Verify sender is current holder
        (asserts! (is-eq tx-sender (get current-holder vaccine-data)) ERR-NOT-AUTHORIZED)
        ;; Verify vaccine is not compromised
        (asserts! (not (get is-compromised vaccine-data)) ERR-VACCINE-COMPROMISED)
        ;; Verify recipient is active
        (asserts! (get is-active recipient-data) ERR-NOT-AUTHORIZED)
        ;; Verify vaccine hasn't been administered
        (asserts! (not (is-eq (get status vaccine-data) STATUS-ADMINISTERED)) ERR-TRANSFER-NOT-ALLOWED)

        ;; Transfer the NFT
        (try! (nft-transfer? vaccine-unit vaccine-id tx-sender recipient))

        ;; Log the transfer
        (map-set custody-log
            { vaccine-id: vaccine-id, transfer-index: current-transfer-count }
            {
                from: tx-sender,
                to: recipient,
                timestamp: stacks-block-height,
                location: location,
                notes: notes
            }
        )

        ;; Update transfer count
        (map-set transfer-count vaccine-id (+ current-transfer-count u1))

        ;; Update vaccine metadata
        (map-set vaccine-metadata vaccine-id (merge vaccine-data {
            current-holder: recipient,
            status: STATUS-IN-TRANSIT
        }))

        (ok true)
    )
)

;; Update vaccine status
(define-public (update-status (vaccine-id uint) (new-status uint))
    (let (
        (vaccine-data (unwrap! (map-get? vaccine-metadata vaccine-id) ERR-VACCINE-NOT-FOUND))
    )
        ;; Verify sender is current holder
        (asserts! (is-eq tx-sender (get current-holder vaccine-data)) ERR-NOT-AUTHORIZED)
        ;; Verify valid status
        (asserts! (and (>= new-status STATUS-MANUFACTURED) (<= new-status STATUS-ADMINISTERED)) ERR-INVALID-STATUS)
        ;; Cannot change status if compromised
        (asserts! (not (get is-compromised vaccine-data)) ERR-VACCINE-COMPROMISED)

        (ok (map-set vaccine-metadata vaccine-id (merge vaccine-data { status: new-status })))
    )
)

;; Mark vaccine as administered (final state)
(define-public (administer-vaccine (vaccine-id uint))
    (let (
        (vaccine-data (unwrap! (map-get? vaccine-metadata vaccine-id) ERR-VACCINE-NOT-FOUND))
        (handler-data (unwrap! (map-get? authorized-handlers tx-sender) ERR-NOT-AUTHORIZED))
    )
        ;; Verify sender is current holder
        (asserts! (is-eq tx-sender (get current-holder vaccine-data)) ERR-NOT-AUTHORIZED)
        ;; Verify handler is healthcare facility
        (asserts! (is-eq (get handler-type handler-data) "healthcare") ERR-NOT-AUTHORIZED)
        ;; Cannot administer if compromised
        (asserts! (not (get is-compromised vaccine-data)) ERR-VACCINE-COMPROMISED)

        (ok (map-set vaccine-metadata vaccine-id (merge vaccine-data { status: STATUS-ADMINISTERED })))
    )
)

;; read only functions

;; Get vaccine metadata
(define-read-only (get-vaccine (vaccine-id uint))
    (map-get? vaccine-metadata vaccine-id)
)

;; Get temperature reading
(define-read-only (get-temperature-reading (vaccine-id uint) (reading-index uint))
    (map-get? temperature-readings { vaccine-id: vaccine-id, reading-index: reading-index })
)

;; Get number of temperature readings for a vaccine
(define-read-only (get-reading-count (vaccine-id uint))
    (default-to u0 (map-get? reading-count vaccine-id))
)

;; Get custody transfer record
(define-read-only (get-custody-record (vaccine-id uint) (transfer-index uint))
    (map-get? custody-log { vaccine-id: vaccine-id, transfer-index: transfer-index })
)

;; Get number of transfers for a vaccine
(define-read-only (get-transfer-count (vaccine-id uint))
    (default-to u0 (map-get? transfer-count vaccine-id))
)

;; Get oracle information
(define-read-only (get-oracle (oracle principal))
    (map-get? registered-oracles oracle)
)

;; Get handler information
(define-read-only (get-handler (handler principal))
    (map-get? authorized-handlers handler)
)

;; Check if vaccine is safe (not compromised and not expired)
(define-read-only (is-vaccine-safe (vaccine-id uint))
    (match (map-get? vaccine-metadata vaccine-id)
        vaccine-data (and
            (not (get is-compromised vaccine-data))
            (< stacks-block-height (get expiry-date vaccine-data))
        )
        false
    )
)

;; Get total vaccines minted
(define-read-only (get-total-vaccines)
    (var-get vaccine-counter)
)

;; Get total registered oracles
(define-read-only (get-total-oracles)
    (var-get oracle-count)
)

;; Get vaccine owner (NFT owner)
(define-read-only (get-vaccine-owner (vaccine-id uint))
    (nft-get-owner? vaccine-unit vaccine-id)
)

;; Verify complete cold chain integrity for a vaccine
(define-read-only (verify-cold-chain (vaccine-id uint))
    (match (map-get? vaccine-metadata vaccine-id)
        vaccine-data {
            exists: true,
            is-compromised: (get is-compromised vaccine-data),
            status: (get status vaccine-data),
            readings-count: (default-to u0 (map-get? reading-count vaccine-id)),
            transfers-count: (default-to u0 (map-get? transfer-count vaccine-id))
        }
        { exists: false, is-compromised: false, status: u0, readings-count: u0, transfers-count: u0 }
    )
)

;; private functions
;;
