;; inspection-oracle
;; Inspector certification and inspection reporting system for Bridgesafe platform
;; Handles inspector verification, inspection submission, and safety assessments

;; =============================================================================
;; CONSTANTS
;; =============================================================================

(define-constant CONTRACT_OWNER tx-sender)
(define-constant ERR_UNAUTHORIZED (err u401))
(define-constant ERR_INSPECTOR_NOT_CERTIFIED (err u402))
(define-constant ERR_INVALID_INSPECTION (err u403))
(define-constant ERR_BRIDGE_NOT_FOUND (err u404))
(define-constant ERR_INVALID_PARAMS (err u400))
(define-constant ERR_INSPECTION_EXISTS (err u409))
(define-constant ERR_INSPECTION_NOT_FOUND (err u410))

;; Inspection severity levels
(define-constant SEVERITY_EXCELLENT u95)
(define-constant SEVERITY_GOOD u80)
(define-constant SEVERITY_FAIR u65)
(define-constant SEVERITY_POOR u45)
(define-constant SEVERITY_CRITICAL u25)

;; Maximum field lengths
(define-constant MAX_NOTES_LENGTH u500)
(define-constant MAX_RECOMMENDATIONS_LENGTH u300)
(define-constant MAX_CERTIFICATIONS u10)
(define-constant MAX_INSPECTOR_NAME u50)

;; Inspection frequency (in seconds)
(define-constant STANDARD_INSPECTION_INTERVAL u15768000) ;; ~6 months
(define-constant EMERGENCY_INSPECTION_INTERVAL u2592000) ;; ~1 month

;; =============================================================================
;; DATA VARIABLES
;; =============================================================================

(define-data-var inspection-count uint u0)
(define-data-var certified-inspector-count uint u0)
(define-data-var contract-initialized bool false)

;; =============================================================================
;; DATA MAPS
;; =============================================================================

;; Inspector certification registry
(define-map certified-inspectors
    principal
    {
        inspector-id: uint,
        name: (string-ascii 50),
        certifications: (list 10 (string-ascii 30)),
        certified-at: uint,
        certification-expiry: uint,
        total-inspections: uint,
        average-rating: uint,
        is-active: bool
    }
)

;; Inspection reports registry
(define-map inspections
    uint
    {
        inspection-id: uint,
        bridge-id: uint,
        inspector: principal,
        inspection-date: uint,
        severity-score: uint,
        condition-notes: (string-utf8 500),
        recommendations: (string-utf8 300),
        next-inspection: uint,
        verified: bool,
        emergency-flag: bool,
        weather-conditions: (string-ascii 50),
        inspection-duration: uint
    }
)

;; Bridge inspection history tracking
(define-map bridge-inspections uint (list 50 uint))

;; Inspector activity tracking
(define-map inspector-inspections principal (list 200 uint))

;; Emergency inspection alerts
(define-map emergency-alerts
    uint
    {
        bridge-id: uint,
        alert-level: uint,
        reported-at: uint,
        reporter: principal,
        resolved: bool,
        resolution-notes: (optional (string-utf8 200))
    }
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
;; PUBLIC FUNCTIONS - INSPECTOR MANAGEMENT
;; =============================================================================

;; Certify a new inspector (admin only)
(define-public (certify-inspector 
    (inspector principal) 
    (name (string-ascii 50))
    (certifications (list 10 (string-ascii 30)))
    (certification-expiry uint)
)
    (let 
        (
            (inspector-id (+ (var-get certified-inspector-count) u1))
            (current-time (unwrap! (get-stacks-block-info? time u0) ERR_INVALID_PARAMS))
        )
        ;; Admin authorization check
        (asserts! (default-to false (map-get? admin-permissions tx-sender)) ERR_UNAUTHORIZED)
        
        ;; Input validation
        (asserts! (> (len name) u0) ERR_INVALID_PARAMS)
        (asserts! (> certification-expiry current-time) ERR_INVALID_PARAMS)
        (asserts! (<= (len certifications) MAX_CERTIFICATIONS) ERR_INVALID_PARAMS)
        
        ;; Create inspector record
        (map-set certified-inspectors inspector {
            inspector-id: inspector-id,
            name: name,
            certifications: certifications,
            certified-at: current-time,
            certification-expiry: certification-expiry,
            total-inspections: u0,
            average-rating: u100, ;; Start with perfect rating
            is-active: true
        })
        
        ;; Update counter
        (var-set certified-inspector-count inspector-id)
        
        (ok inspector-id)
    )
)

;; =============================================================================
;; PUBLIC FUNCTIONS - INSPECTION MANAGEMENT
;; =============================================================================

;; Submit an inspection report (certified inspectors only)
(define-public (submit-inspection
    (bridge-id uint)
    (severity-score uint)
    (condition-notes (string-utf8 500))
    (recommendations (string-utf8 300))
    (next-inspection uint)
    (weather-conditions (string-ascii 50))
    (inspection-duration uint)
)
    (let 
        (
            (inspection-id (+ (var-get inspection-count) u1))
            (current-time (unwrap! (get-stacks-block-info? time u0) ERR_INVALID_PARAMS))
            (inspector-data (unwrap! (get-certified-inspector tx-sender) ERR_INSPECTOR_NOT_CERTIFIED))
        )
        ;; Validate inspector certification
        (asserts! (get is-active inspector-data) ERR_INSPECTOR_NOT_CERTIFIED)
        (asserts! (> (get certification-expiry inspector-data) current-time) ERR_INSPECTOR_NOT_CERTIFIED)
        
        ;; Input validation
        (asserts! (> bridge-id u0) ERR_INVALID_PARAMS)
        (asserts! (<= severity-score u100) ERR_INVALID_PARAMS)
        (asserts! (<= (len condition-notes) MAX_NOTES_LENGTH) ERR_INVALID_PARAMS)
        (asserts! (<= (len recommendations) MAX_RECOMMENDATIONS_LENGTH) ERR_INVALID_PARAMS)
        (asserts! (> next-inspection current-time) ERR_INVALID_PARAMS)
        
        ;; Determine if this is an emergency inspection
        (let 
            (
                (emergency-flag (< severity-score SEVERITY_POOR))
            )
            
            ;; Create inspection record
            (map-set inspections inspection-id {
                inspection-id: inspection-id,
                bridge-id: bridge-id,
                inspector: tx-sender,
                inspection-date: current-time,
                severity-score: severity-score,
                condition-notes: condition-notes,
                recommendations: recommendations,
                next-inspection: next-inspection,
                verified: true, ;; Auto-verify for certified inspectors
                emergency-flag: emergency-flag,
                weather-conditions: weather-conditions,
                inspection-duration: inspection-duration
            })
            
            ;; Update bridge inspection history
            (update-bridge-inspections bridge-id inspection-id)
            
            ;; Update inspector activity
            (update-inspector-inspections tx-sender inspection-id)
            
            ;; Update inspector statistics
            (update-inspector-stats tx-sender severity-score)
            
            ;; Create emergency alert if needed (simplified for demo)
            (if emergency-flag
                (map-set emergency-alerts bridge-id {
                    bridge-id: bridge-id,
                    alert-level: severity-score,
                    reported-at: current-time,
                    reporter: tx-sender,
                    resolved: false,
                    resolution-notes: none
                })
                true
            )
            
            ;; Increment counter
            (var-set inspection-count inspection-id)
            
            (ok {
                inspection-id: inspection-id,
                emergency-created: emergency-flag,
                severity-score: severity-score,
                bridge-id: bridge-id
            })
        )
    )
)

;; Create emergency alert for critical inspections
(define-public (create-emergency-alert (bridge-id uint) (alert-level uint) (reporter principal))
    (let 
        (
            (current-time (unwrap! (get-stacks-block-info? time u0) ERR_INVALID_PARAMS))
        )
        ;; Create emergency alert
        (map-set emergency-alerts bridge-id {
            bridge-id: bridge-id,
            alert-level: alert-level,
            reported-at: current-time,
            reporter: reporter,
            resolved: false,
            resolution-notes: none
        })
        
        (ok true)
    )
)

;; Resolve emergency alert (admin or authority only)
(define-public (resolve-emergency-alert 
    (bridge-id uint) 
    (resolution-notes (string-utf8 200))
)
    (let 
        (
            (alert (unwrap! (map-get? emergency-alerts bridge-id) ERR_INVALID_PARAMS))
        )
        ;; Authorization check (simplified for demo)
        (asserts! (default-to false (map-get? admin-permissions tx-sender)) ERR_UNAUTHORIZED)
        
        ;; Update alert status
        (map-set emergency-alerts bridge-id (merge alert {
            resolved: true,
            resolution-notes: (some resolution-notes)
        }))
        
        (ok true)
    )
)

;; =============================================================================
;; READ-ONLY FUNCTIONS - DATA RETRIEVAL
;; =============================================================================

;; Get certified inspector details
(define-read-only (get-certified-inspector (inspector principal))
    (map-get? certified-inspectors inspector)
)

;; Get inspection details by ID
(define-read-only (get-inspection (inspection-id uint))
    (map-get? inspections inspection-id)
)

;; Get total inspection count
(define-read-only (get-inspection-count)
    (var-get inspection-count)
)

;; Get inspections for a specific bridge
(define-read-only (get-bridge-inspections (bridge-id uint))
    (default-to (list) (map-get? bridge-inspections bridge-id))
)

;; Get inspections performed by an inspector
(define-read-only (get-inspector-inspections (inspector principal))
    (default-to (list) (map-get? inspector-inspections inspector))
)

;; Get emergency alert for a bridge
(define-read-only (get-emergency-alert (bridge-id uint))
    (map-get? emergency-alerts bridge-id)
)

;; Check if inspector is certified and active
(define-read-only (is-inspector-certified (inspector principal))
    (match (get-certified-inspector inspector)
        inspector-data (let 
            (
                (current-time (unwrap! (get-stacks-block-info? time u0) false))
            )
            (and 
                (get is-active inspector-data)
                (> (get certification-expiry inspector-data) current-time)
            )
        )
        false
    )
)

;; Calculate bridge safety rating based on recent inspections
(define-read-only (calculate-bridge-safety-rating (bridge-id uint))
    (let 
        (
            (recent-inspections (get-bridge-inspections bridge-id))
        )
        (if (> (len recent-inspections) u0)
            (calculate-average-severity recent-inspections)
            u100 ;; Default to perfect if no inspections
        )
    )
)

;; Get comprehensive inspection statistics for a bridge
(define-read-only (get-bridge-inspection-stats (bridge-id uint))
    (let 
        (
            (inspection-list (get-bridge-inspections bridge-id))
            (inspection-total (len inspection-list))
            (safety-rating (calculate-bridge-safety-rating bridge-id))
            (has-emergency (is-some (get-emergency-alert bridge-id)))
        )
        {
            bridge-id: bridge-id,
            total-inspections: inspection-total,
            safety-rating: safety-rating,
            has-active-emergency: has-emergency,
            recent-inspections: inspection-list
        }
    )
)

;; =============================================================================
;; PRIVATE HELPER FUNCTIONS
;; =============================================================================

;; Update bridge inspection history
(define-private (update-bridge-inspections (bridge-id uint) (inspection-id uint))
    (let 
        (
            (current-list (default-to (list) (map-get? bridge-inspections bridge-id)))
        )
        (map-set bridge-inspections bridge-id 
            (unwrap! (as-max-len? (append current-list inspection-id) u50) false)
        )
    )
)

;; Update inspector activity tracking
(define-private (update-inspector-inspections (inspector principal) (inspection-id uint))
    (let 
        (
            (current-list (default-to (list) (map-get? inspector-inspections inspector)))
        )
        (map-set inspector-inspections inspector 
            (unwrap! (as-max-len? (append current-list inspection-id) u200) false)
        )
    )
)

;; Update inspector statistics
(define-private (update-inspector-stats (inspector principal) (severity-score uint))
    (let 
        (
            (inspector-data (unwrap! (get-certified-inspector inspector) false))
            (total-inspections (+ (get total-inspections inspector-data) u1))
            (current-avg (get average-rating inspector-data))
            (new-avg (/ (+ (* current-avg (get total-inspections inspector-data)) severity-score) total-inspections))
        )
        (map-set certified-inspectors inspector (merge inspector-data {
            total-inspections: total-inspections,
            average-rating: new-avg
        }))
    )
)

;; Calculate average severity from inspection list
(define-private (calculate-average-severity (inspection-ids (list 50 uint)))
    ;; Simplified calculation - in real implementation would iterate through inspections
    ;; For demo purposes, return a reasonable default
    u75
)
