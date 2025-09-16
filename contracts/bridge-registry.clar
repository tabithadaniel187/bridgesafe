;; bridge-registry
;; Bridge registration and management system for Bridgesafe platform
;; Handles bridge metadata, ownership, and safety status tracking

;; =============================================================================
;; CONSTANTS
;; =============================================================================

(define-constant CONTRACT_OWNER tx-sender)
(define-constant ERR_UNAUTHORIZED (err u401))
(define-constant ERR_BRIDGE_NOT_FOUND (err u404))
(define-constant ERR_INVALID_BRIDGE (err u402))
(define-constant ERR_INVALID_PARAMS (err u400))
(define-constant ERR_BRIDGE_EXISTS (err u409))
(define-constant ERR_PERMISSION_DENIED (err u403))

;; Bridge status constants
(define-constant STATUS_OPERATIONAL "operational")
(define-constant STATUS_UNDER_MAINTENANCE "maintenance")
(define-constant STATUS_CLOSED "closed")
(define-constant STATUS_EMERGENCY "emergency")

;; Maximum field lengths
(define-constant MAX_NAME_LENGTH u100)
(define-constant MAX_LOCATION_LENGTH u200)
(define-constant MAX_TYPE_LENGTH u50)
(define-constant MIN_CONSTRUCTION_YEAR u1800)
(define-constant MAX_SAFETY_RATING u100)

;; =============================================================================
;; DATA VARIABLES
;; =============================================================================

(define-data-var bridge-count uint u0)
(define-data-var contract-initialized bool false)

;; =============================================================================
;; DATA MAPS
;; =============================================================================

;; Main bridge registry
(define-map bridges 
    uint
    {
        id: uint,
        name: (string-ascii 100),
        location: (string-ascii 200),
        bridge-type: (string-ascii 50),
        construction-year: uint,
        owner: principal,
        authority: principal,
        current-status: (string-ascii 20),
        last-inspection: uint,
        safety-rating: uint,
        created-at: uint,
        total-inspections: uint
    }
)

;; Bridge ownership tracking
(define-map bridge-owners principal (list 50 uint))

;; Authority management for bridges
(define-map bridge-authorities principal (list 100 uint))

;; Emergency contacts for bridges
(define-map emergency-contacts 
    uint 
    {
        primary-contact: principal,
        secondary-contact: (optional principal),
        emergency-phone: (string-ascii 20)
    }
)

;; Bridge maintenance history
(define-map maintenance-records
    uint
    (list 20 {
        date: uint,
        type: (string-ascii 30),
        duration: uint,
        cost: uint
    })
)

;; Admin permissions
(define-map admin-permissions principal bool)

;; =============================================================================
;; INITIALIZATION FUNCTIONS
;; =============================================================================

;; Initialize contract with default settings
(define-public (initialize-contract)
    (begin
        (asserts! (not (var-get contract-initialized)) ERR_UNAUTHORIZED)
        (asserts! (is-eq tx-sender CONTRACT_OWNER) ERR_UNAUTHORIZED)
        (map-set admin-permissions CONTRACT_OWNER true)
        (var-set contract-initialized true)
        (ok true)
    )
)

;; =============================================================================
;; PUBLIC FUNCTIONS - BRIDGE MANAGEMENT
;; =============================================================================

;; Register a new bridge with comprehensive validation
(define-public (register-bridge
    (name (string-ascii 100))
    (location (string-ascii 200))
    (bridge-type (string-ascii 50))
    (construction-year uint)
    (owner principal)
    (authority principal)
    (emergency-contact principal)
    (emergency-phone (string-ascii 20))
)
    (let 
        (
            (bridge-id (+ (var-get bridge-count) u1))
            (current-time (unwrap! (get-stacks-block-info? time u0) ERR_INVALID_PARAMS))
        )
        ;; Comprehensive input validation
        (asserts! (and 
            (> (len name) u0) 
            (<= (len name) MAX_NAME_LENGTH)
        ) ERR_INVALID_PARAMS)
        (asserts! (and 
            (> (len location) u0) 
            (<= (len location) MAX_LOCATION_LENGTH)
        ) ERR_INVALID_PARAMS)
        (asserts! (and 
            (> (len bridge-type) u0) 
            (<= (len bridge-type) MAX_TYPE_LENGTH)
        ) ERR_INVALID_PARAMS)
        (asserts! (and 
            (>= construction-year MIN_CONSTRUCTION_YEAR)
            (<= construction-year (+ current-time u31536000)) ;; Not more than 1 year in future
        ) ERR_INVALID_PARAMS)
        
        ;; Create bridge record
        (map-set bridges bridge-id {
            id: bridge-id,
            name: name,
            location: location,
            bridge-type: bridge-type,
            construction-year: construction-year,
            owner: owner,
            authority: authority,
            current-status: STATUS_OPERATIONAL,
            last-inspection: u0,
            safety-rating: u100, ;; Default to perfect rating
            created-at: current-time,
            total-inspections: u0
        })
        
        ;; Set emergency contact
        (map-set emergency-contacts bridge-id {
            primary-contact: emergency-contact,
            secondary-contact: none,
            emergency-phone: emergency-phone
        })
        
        ;; Update owner tracking
        (update-bridge-owners owner bridge-id)
        
        ;; Update authority tracking
        (update-bridge-authorities authority bridge-id)
        
        ;; Increment counter
        (var-set bridge-count bridge-id)
        
        (ok bridge-id)
    )
)

;; Update bridge status (owner, authority, or admin only)
(define-public (update-bridge-status (bridge-id uint) (new-status (string-ascii 20)))
    (let 
        (
            (bridge (unwrap! (get-bridge-data bridge-id) ERR_BRIDGE_NOT_FOUND))
        )
        ;; Authorization check
        (asserts! (or 
            (is-eq tx-sender (get owner bridge))
            (is-eq tx-sender (get authority bridge))
            (default-to false (map-get? admin-permissions tx-sender))
        ) ERR_UNAUTHORIZED)
        
        ;; Validate status
        (asserts! (is-valid-status new-status) ERR_INVALID_PARAMS)
        
        ;; Update bridge status
        (map-set bridges bridge-id (merge bridge {
            current-status: new-status
        }))
        
        (ok true)
    )
)

;; Update safety rating (authority or admin only)
(define-public (update-safety-rating (bridge-id uint) (new-rating uint))
    (let 
        (
            (bridge (unwrap! (get-bridge-data bridge-id) ERR_BRIDGE_NOT_FOUND))
        )
        ;; Authorization check
        (asserts! (or 
            (is-eq tx-sender (get authority bridge))
            (default-to false (map-get? admin-permissions tx-sender))
        ) ERR_UNAUTHORIZED)
        
        ;; Validate rating
        (asserts! (<= new-rating MAX_SAFETY_RATING) ERR_INVALID_PARAMS)
        
        ;; Update safety rating
        (map-set bridges bridge-id (merge bridge {
            safety-rating: new-rating
        }))
        
        (ok true)
    )
)

;; Record inspection completion (called by inspection oracle)
(define-public (record-inspection-completion (bridge-id uint) (inspection-timestamp uint))
    (let 
        (
            (bridge (unwrap! (get-bridge-data bridge-id) ERR_BRIDGE_NOT_FOUND))
        )
        ;; Update inspection data
        (map-set bridges bridge-id (merge bridge {
            last-inspection: inspection-timestamp,
            total-inspections: (+ (get total-inspections bridge) u1)
        }))
        
        (ok true)
    )
)

;; Update emergency contact information
(define-public (update-emergency-contact 
    (bridge-id uint) 
    (primary-contact principal)
    (secondary-contact (optional principal))
    (emergency-phone (string-ascii 20))
)
    (let 
        (
            (bridge (unwrap! (get-bridge-data bridge-id) ERR_BRIDGE_NOT_FOUND))
        )
        ;; Authorization check (owner or authority)
        (asserts! (or 
            (is-eq tx-sender (get owner bridge))
            (is-eq tx-sender (get authority bridge))
        ) ERR_UNAUTHORIZED)
        
        ;; Update emergency contact
        (map-set emergency-contacts bridge-id {
            primary-contact: primary-contact,
            secondary-contact: secondary-contact,
            emergency-phone: emergency-phone
        })
        
        (ok true)
    )
)

;; =============================================================================
;; READ-ONLY FUNCTIONS - DATA RETRIEVAL
;; =============================================================================

;; Get bridge details by ID
(define-read-only (get-bridge (bridge-id uint))
    (map-get? bridges bridge-id)
)

;; Get total bridge count
(define-read-only (get-bridge-count)
    (var-get bridge-count)
)

;; Get bridges owned by a principal
(define-read-only (get-bridges-by-owner (owner principal))
    (default-to (list) (map-get? bridge-owners owner))
)

;; Get bridges managed by an authority
(define-read-only (get-bridges-by-authority (authority principal))
    (default-to (list) (map-get? bridge-authorities authority))
)

;; Get emergency contact for a bridge
(define-read-only (get-emergency-contact (bridge-id uint))
    (map-get? emergency-contacts bridge-id)
)

;; Get maintenance records for a bridge
(define-read-only (get-maintenance-records (bridge-id uint))
    (default-to (list) (map-get? maintenance-records bridge-id))
)

;; Check if bridge needs inspection (based on time since last inspection)
(define-read-only (needs-inspection (bridge-id uint) (inspection-interval uint))
    (match (get-bridge bridge-id)
        bridge (let 
            (
                (current-time (unwrap! (get-stacks-block-info? time u0) false))
                (time-since-inspection (- current-time (get last-inspection bridge)))
            )
            (> time-since-inspection inspection-interval)
        )
        false
    )
)

;; Get bridge safety statistics
(define-read-only (get-bridge-statistics (bridge-id uint))
    (match (get-bridge bridge-id)
        bridge (let 
            (
                (current-time (unwrap! (get-stacks-block-info? time u0) none))
                (age-years (/ (- current-time (* (get construction-year bridge) u31536000)) u31536000))
                (days-since-inspection (if (> (get last-inspection bridge) u0)
                    (some (/ (- current-time (get last-inspection bridge)) u86400))
                    none
                ))
            )
            (some {
                bridge-id: bridge-id,
                safety-rating: (get safety-rating bridge),
                total-inspections: (get total-inspections bridge),
                age-years: age-years,
                current-status: (get current-status bridge),
                days-since-inspection: days-since-inspection,
                needs-emergency-inspection: (and 
                    (< (get safety-rating bridge) u50)
                    (is-eq (get current-status bridge) STATUS_OPERATIONAL)
                )
            })
        )
        none
    )
)

;; =============================================================================
;; PRIVATE HELPER FUNCTIONS
;; =============================================================================

;; Internal function to get bridge data safely
(define-private (get-bridge-data (bridge-id uint))
    (map-get? bridges bridge-id)
)

;; Update bridge owner tracking
(define-private (update-bridge-owners (owner principal) (bridge-id uint))
    (let 
        (
            (current-list (default-to (list) (map-get? bridge-owners owner)))
        )
        (map-set bridge-owners owner 
            (unwrap! (as-max-len? (append current-list bridge-id) u50) false)
        )
    )
)

;; Update bridge authority tracking
(define-private (update-bridge-authorities (authority principal) (bridge-id uint))
    (let 
        (
            (current-list (default-to (list) (map-get? bridge-authorities authority)))
        )
        (map-set bridge-authorities authority 
            (unwrap! (as-max-len? (append current-list bridge-id) u100) false)
        )
    )
)

;; Validate bridge status
(define-private (is-valid-status (status (string-ascii 20)))
    (or 
        (is-eq status STATUS_OPERATIONAL)
        (is-eq status STATUS_UNDER_MAINTENANCE)
        (is-eq status STATUS_CLOSED)
        (is-eq status STATUS_EMERGENCY)
    )
)
