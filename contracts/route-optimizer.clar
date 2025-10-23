;; Transportation Route Optimization Platform
;; Route calculation, traffic integration, fuel efficiency, schedule coordination

(define-map routes
  { route-id: uint }
  {
    planner: principal,
    origin: (string-ascii 100),
    destination: (string-ascii 100),
    distance-km: uint,
    estimated-duration: uint,
    fuel-cost: uint,
    status: (string-ascii 20),
    created-at: uint
  }
)

(define-map waypoints
  { route-id: uint, waypoint-id: uint }
  {
    location: (string-ascii 100),
    sequence-order: uint,
    stop-duration: uint
  }
)

(define-map traffic-data
  { route-id: uint, update-id: uint }
  {
    congestion-level: (string-ascii 20),
    delay-minutes: uint,
    alternate-suggested: bool,
    updated-at: uint
  }
)

(define-map schedules
  { route-id: uint }
  {
    departure-time: uint,
    arrival-time: uint,
    driver-assigned: (optional principal),
    vehicle-id: (string-ascii 50)
  }
)

(define-map route-counters
  { route-id: uint }
  { waypoint-count: uint, traffic-update-count: uint }
)

(define-data-var route-nonce uint u0)

(define-constant err-not-authorized (err u100))
(define-constant err-not-found (err u101))

(define-public (create-route
  (origin (string-ascii 100))
  (destination (string-ascii 100))
  (distance-km uint)
  (estimated-duration uint)
  (fuel-cost uint))
  (let
    (
      (new-route-id (+ (var-get route-nonce) u1))
    )
    (map-set routes
      { route-id: new-route-id }
      {
        planner: tx-sender,
        origin: origin,
        destination: destination,
        distance-km: distance-km,
        estimated-duration: estimated-duration,
        fuel-cost: fuel-cost,
        status: "planned",
        created-at: stacks-block-height
      }
    )
    (map-set route-counters
      { route-id: new-route-id }
      { waypoint-count: u0, traffic-update-count: u0 }
    )
    (var-set route-nonce new-route-id)
    (ok new-route-id)
  )
)

(define-public (add-waypoint
  (route-id uint)
  (location (string-ascii 100))
  (sequence-order uint)
  (stop-duration uint))
  (let
    (
      (route (unwrap! (map-get? routes { route-id: route-id }) err-not-found))
      (counters (unwrap! (map-get? route-counters { route-id: route-id }) err-not-found))
      (new-waypoint-id (+ (get waypoint-count counters) u1))
    )
    (asserts! (is-eq tx-sender (get planner route)) err-not-authorized)
    (map-set waypoints
      { route-id: route-id, waypoint-id: new-waypoint-id }
      {
        location: location,
        sequence-order: sequence-order,
        stop-duration: stop-duration
      }
    )
    (map-set route-counters
      { route-id: route-id }
      (merge counters { waypoint-count: new-waypoint-id })
    )
    (ok new-waypoint-id)
  )
)

(define-public (update-traffic-data
  (route-id uint)
  (congestion-level (string-ascii 20))
  (delay-minutes uint)
  (alternate-suggested bool))
  (let
    (
      (route (unwrap! (map-get? routes { route-id: route-id }) err-not-found))
      (counters (unwrap! (map-get? route-counters { route-id: route-id }) err-not-found))
      (new-update-id (+ (get traffic-update-count counters) u1))
    )
    (map-set traffic-data
      { route-id: route-id, update-id: new-update-id }
      {
        congestion-level: congestion-level,
        delay-minutes: delay-minutes,
        alternate-suggested: alternate-suggested,
        updated-at: stacks-block-height
      }
    )
    (map-set route-counters
      { route-id: route-id }
      (merge counters { traffic-update-count: new-update-id })
    )
    (ok new-update-id)
  )
)

(define-public (schedule-route
  (route-id uint)
  (departure-time uint)
  (arrival-time uint)
  (driver (optional principal))
  (vehicle-id (string-ascii 50)))
  (let
    (
      (route (unwrap! (map-get? routes { route-id: route-id }) err-not-found))
    )
    (asserts! (is-eq tx-sender (get planner route)) err-not-authorized)
    (map-set schedules
      { route-id: route-id }
      {
        departure-time: departure-time,
        arrival-time: arrival-time,
        driver-assigned: driver,
        vehicle-id: vehicle-id
      }
    )
    (map-set routes
      { route-id: route-id }
      (merge route { status: "scheduled" })
    )
    (ok true)
  )
)

(define-public (update-route-status
  (route-id uint)
  (new-status (string-ascii 20)))
  (let
    (
      (route (unwrap! (map-get? routes { route-id: route-id }) err-not-found))
    )
    (asserts! (is-eq tx-sender (get planner route)) err-not-authorized)
    (map-set routes
      { route-id: route-id }
      (merge route { status: new-status })
    )
    (ok true)
  )
)

(define-read-only (get-route (route-id uint))
  (map-get? routes { route-id: route-id })
)

(define-read-only (get-waypoint (route-id uint) (waypoint-id uint))
  (map-get? waypoints { route-id: route-id, waypoint-id: waypoint-id })
)

(define-read-only (get-traffic-data (route-id uint) (update-id uint))
  (map-get? traffic-data { route-id: route-id, update-id: update-id })
)

(define-read-only (get-schedule (route-id uint))
  (map-get? schedules { route-id: route-id })
)

(define-read-only (get-route-counters (route-id uint))
  (map-get? route-counters { route-id: route-id })
)

(define-read-only (get-total-routes)
  (ok (var-get route-nonce))
)

