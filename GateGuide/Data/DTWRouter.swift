// DTWRouter.swift
// Routing for concourse A, on one floor, built on the models in DTWModels.swift
// (ConcourseMap, IndoorPoint, Walkway, Route, RouteStep).
//
// How it works:
//   1. Every walkway is cut into short pieces (about 10 feet) so that a place in
//      the middle of a long corridor can still be reached.
//   2. Pieces that share an OSM node id are joined. That is how two walkways connect.
//   3. A start and an end place snap to the nearest piece, and Dijkstra finds
//      the shortest way along the walkways.
//   4. The path becomes steps: walk, turn, arrive, with landmarks you pass.
//
// Use:
//   let router = Router(map: concourseMap)
//   let route = try router.route(from: "node/123", to: "node/456")
//   // route.steps[i].text is the sentence to display or speak.
//
// By default the steps mention no places along the way. To mention some, name the kinds:
//   Router(map: concourseMap, options: RoutingOptions(landmarkKinds: [.gate, .restroom]))
//


import Foundation

// MARK: - Settings and errors

struct RoutingOptions {
    var stepFeet = 10.0              // walkways are cut into pieces about this long
    var snapFeet = 40.0              // how far a place may be from a walkway
    var gateSnapFeet = 60.0          // gates are allowed to be farther away
    var turnDegrees = 30.0           // bends smaller than this are not turns
    var windowFeet = 30.0            // how far back and ahead a turn is measured
    var jogFeet = 120.0              // two opposite turns closer than this may be a jog
    var jogDegrees = 45.0            // ...if they cancel out to less than this
    var passFeet = 40.0              // places this close to the path are "passed"
    var landmarkKinds: Set<PointKind> = []   // kinds of place to mention along the way; empty = none
    var movingWalkwayPenalty = 1.0   // 1 = no penalty; 3 = counts as three times as long
    var directionFeet = 250.0        // how far along the route its overall direction is measured
    var gateDirectionFeet = 300.0    // farthest gate the first step may name
    var gateDirectionDegrees = 60.0  // ...and how far off the route's direction it may be
    var gateMinAheadFeet = 40.0      // ...and how far ahead it must be (not the gate beside you)
}

enum RoutingError: Error, LocalizedError {
    case unknownPoint(FeatureID)
    case sameStartAndEnd
    case noWalkways
    case notOnWalkway(title: String, nearestFeet: Double)
    case notConnected(from: String, to: String)

    var errorDescription: String? {
        switch self {
        case .unknownPoint(let id):
            return "No place with id \(id) in the map."
        case .sameStartAndEnd:
            return "The start and the end are the same place."
        case .noWalkways:
            return "The map has no usable walkways."
        case .notOnWalkway(let title, let feet):
            return "\(title) is \(Int(feet)) feet from the nearest walkway."
        case .notConnected(let from, let to):
            return "No walkable path from \(from) to \(to)."
        }
    }
}

// MARK: - Small helpers

private struct Edge {
    let to: Int64
    let feet: Double     // real length
    let cost: Double     // length used for choosing the route (penalties included)
}

/// A flat x/y vector in feet (x east, y north).
private struct Vec {
    var x: Double
    var y: Double
    var length: Double { (x * x + y * y).squareRoot() }
    func dot(_ o: Vec) -> Double { x * o.x + y * o.y }
    /// Positive when `o` points to the left of `self`.
    func cross(_ o: Vec) -> Double { x * o.y - y * o.x }
}

private func vector(from a: Coordinate, to b: Coordinate) -> Vec {
    let feetPerDegree = 364_000.0
    return Vec(x: (b.longitude - a.longitude) * cos(a.latitude * .pi / 180) * feetPerDegree,
               y: (b.latitude - a.latitude) * feetPerDegree)
}

private struct Turn {
    let index: Int       // position along the path
    let degrees: Double  // positive = left, negative = right
    let atFeet: Double
}

private struct Landmark {
    let feet: Double     // distance along the path
    let poi: IndoorPoint
    let side: String     // "left" or "right"
}

/// Smallest-first queue for Dijkstra.
private struct MinHeap {
    private var items: [(cost: Double, id: Int64)] = []

    mutating func push(_ cost: Double, _ id: Int64) {
        items.append((cost, id))
        var i = items.count - 1
        while i > 0 {
            let parent = (i - 1) / 2
            if items[parent].cost <= items[i].cost { break }
            items.swapAt(parent, i)
            i = parent
        }
    }

    mutating func pop() -> (cost: Double, id: Int64)? {
        guard !items.isEmpty else { return nil }
        items.swapAt(0, items.count - 1)
        let top = items.removeLast()
        var i = 0
        while true {
            let l = 2 * i + 1
            let r = l + 1
            var smallest = i
            if l < items.count && items[l].cost < items[smallest].cost { smallest = l }
            if r < items.count && items[r].cost < items[smallest].cost { smallest = r }
            if smallest == i { break }
            items.swapAt(i, smallest)
            i = smallest
        }
        return top
    }
}

// MARK: - Router

struct Router {
    let map: ConcourseMap
    let options: RoutingOptions

    private var coordinates: [Int64: Coordinate] = [:]
    private var edges: [Int64: [Edge]] = [:]
    private var pointsByID: [FeatureID: IndoorPoint] = [:]

    init(map: ConcourseMap, options: RoutingOptions = RoutingOptions()) {
        self.map = map
        self.options = options

        for p in map.points { pointsByID[p.id] = p }

        // Cut each walkway into short pieces. OSM nodes keep their own id, so two
        // walkways that share a node are joined there. Extra points get negative ids.
        var nextExtraID: Int64 = -1
        for way in map.walkways where way.coordinates.count == way.nodeIDs.count
                                      && way.coordinates.count >= 2 {
            let penalty = way.kind == .moving ? max(options.movingWalkwayPenalty, 1.0) : 1.0
            for i in 0..<(way.coordinates.count - 1) {
                let a = way.coordinates[i]
                let b = way.coordinates[i + 1]
                let total = a.distanceFeet(to: b)
                let pieces = max(1, Int((total / options.stepFeet).rounded(.up)))
                let pieceFeet = total / Double(pieces)

                var previousID = way.nodeIDs[i]
                coordinates[previousID] = a
                for k in 1...pieces {
                    let id: Int64
                    let c: Coordinate
                    if k == pieces {
                        id = way.nodeIDs[i + 1]
                        c = b
                    } else {
                        let t = Double(k) / Double(pieces)
                        id = nextExtraID
                        nextExtraID -= 1
                        c = Coordinate(latitude: a.latitude + (b.latitude - a.latitude) * t,
                                       longitude: a.longitude + (b.longitude - a.longitude) * t)
                    }
                    coordinates[id] = c
                    edges[previousID, default: []].append(
                        Edge(to: id, feet: pieceFeet, cost: pieceFeet * penalty))
                    edges[id, default: []].append(
                        Edge(to: previousID, feet: pieceFeet, cost: pieceFeet * penalty))
                    previousID = id
                }
            }
        }
    }

    // MARK: Public

    func route(from startID: FeatureID, to endID: FeatureID) throws -> Route {
        guard let start = pointsByID[startID] else { throw RoutingError.unknownPoint(startID) }
        return try route(from: start, to: endID)
    }

    /// Routes from a place that does not have to be in the map, such as the
    /// person's current location.
    /// `heading` is the way the person faces, in degrees clockwise from north. When it
    /// is given, the first step says which way to turn; otherwise it names a gate
    /// to walk toward.
    func route(from start: IndoorPoint, to endID: FeatureID, heading: Double? = nil) throws -> Route {
        guard let end = pointsByID[endID] else { throw RoutingError.unknownPoint(endID) }
        guard start.id != endID else { throw RoutingError.sameStartAndEnd }
        guard !edges.isEmpty else { throw RoutingError.noWalkways }

        let startNode = try snap(start)
        let endNode = try snap(end)
        guard let ids = shortestPath(from: startNode, to: endNode) else {
            throw RoutingError.notConnected(from: start.title, to: end.title)
        }
        let points = ids.compactMap { coordinates[$0] }
        return makeRoute(points: points, start: start, end: end, heading: heading)
    }

    // MARK: Snapping and search

    private func snap(_ p: IndoorPoint) throws -> Int64 {
        var bestID: Int64?
        var bestFeet = Double.infinity
        for (id, c) in coordinates {
            let d = p.coordinate.distanceFeet(to: c)
            if d < bestFeet { bestFeet = d; bestID = id }
        }
        guard let id = bestID else { throw RoutingError.noWalkways }
        let limit = p.kind == .gate ? options.gateSnapFeet : options.snapFeet
        guard bestFeet <= limit else {
            throw RoutingError.notOnWalkway(title: p.title, nearestFeet: bestFeet)
        }
        return id
    }

    private func shortestPath(from start: Int64, to goal: Int64) -> [Int64]? {
        var best: [Int64: Double] = [start: 0]
        var previous: [Int64: Int64] = [:]
        var heap = MinHeap()
        heap.push(0, start)

        while let (cost, id) = heap.pop() {
            if id == goal { break }
            if cost > (best[id] ?? .infinity) { continue }
            for e in edges[id] ?? [] {
                let newCost = cost + e.cost
                if newCost < (best[e.to] ?? .infinity) {
                    best[e.to] = newCost
                    previous[e.to] = id
                    heap.push(newCost, e.to)
                }
            }
        }

        guard best[goal] != nil else { return nil }
        var path = [goal]
        while let p = previous[path[path.count - 1]] { path.append(p) }
        return Array(path.reversed())
    }

    // MARK: Turning a path into steps

    private func makeRoute(points: [Coordinate], start: IndoorPoint, end: IndoorPoint,
                           heading: Double?) -> Route {
        // Distance along the path at every point.
        var cum = [0.0]
        if points.count > 1 {
            for i in 1..<points.count {
                cum.append(cum[i - 1] + points[i - 1].distanceFeet(to: points[i]))
            }
        }
        let total = cum.last ?? 0

        let turns = dropJogs(findTurns(points: points, cum: cum))
        let landmarks = findLandmarks(points: points, cum: cum, excluding: [start.id, end.id])
        let boundaries = [0] + turns.map { $0.index } + [max(points.count - 1, 0)]

        var steps: [RouteStep] = []
        for s in 0..<(boundaries.count - 1) {
            let from = boundaries[s]
            let to = boundaries[s + 1]
            let length = cum[to] - cum[from]
            let isLast = s == boundaries.count - 2

            if length > 1 {
                let here = landmarks.filter {
                    $0.feet >= cum[from] && (isLast ? $0.feet <= cum[to] : $0.feet < cum[to])
                }
                var text = s == 0
                    ? startText(points: points, cum: cum, upTo: to, length: length,
                                heading: heading, excluding: start.id)
                    : "Walk about \(roundedFeet(length)) feet"
                let passed = phrases(for: here)
                if !passed.isEmpty { text += ", passing " + passed.joined(separator: ", ") }
                text += "."
                steps.append(RouteStep(kind: .walk, text: text, distanceFeet: length,
                                       coordinate: points[from]))
            }
            if s < turns.count {
                steps.append(RouteStep(kind: .turn, text: turnText(turns[s].degrees),
                                       distanceFeet: 0, coordinate: points[turns[s].index]))
            }
        }

        steps.append(RouteStep(kind: .arrive, text: arrivalText(points: points, cum: cum, end: end),
                               distanceFeet: 0, coordinate: points[points.count - 1]))

        return Route(from: start.id, to: end.id, totalFeet: total, steps: steps, path: points)
    }

    /// Finds the bends in the path: compares the direction over the last
    /// `windowFeet` with the direction over the next `windowFeet`.
    private func findTurns(points: [Coordinate], cum: [Double]) -> [Turn] {
        let n = points.count
        guard n >= 3 else { return [] }

        var delta = [Double](repeating: 0, count: n)
        for i in 1..<(n - 1) {
            var j = i - 1
            while j > 0 && cum[i] - cum[j] < options.windowFeet { j -= 1 }
            var k = i + 1
            while k < n - 1 && cum[k] - cum[i] < options.windowFeet { k += 1 }
            let before = vector(from: points[j], to: points[i])
            let after = vector(from: points[i], to: points[k])
            guard before.length > 0.5, after.length > 0.5 else { continue }
            delta[i] = atan2(before.cross(after), before.dot(after)) * 180 / .pi
        }

        // A bend shows up on several neighbouring points; keep the sharpest one.
        var turns: [Turn] = []
        var i = 1
        while i < n - 1 {
            if abs(delta[i]) > options.turnDegrees {
                var best = i
                var j = i
                while j < n - 1 && abs(delta[j]) > options.turnDegrees {
                    if abs(delta[j]) > abs(delta[best]) { best = j }
                    j += 1
                }
                turns.append(Turn(index: best, degrees: delta[best], atFeet: cum[best]))
                i = j
            } else {
                i += 1
            }
        }
        return turns
    }

    /// Removes a left and a right turn that come close together and cancel out
    /// (a small sidestep, not a real turn).
    private func dropJogs(_ turns: [Turn]) -> [Turn] {
        var result: [Turn] = []
        var i = 0
        while i < turns.count {
            if i + 1 < turns.count {
                let a = turns[i]
                let b = turns[i + 1]
                if b.atFeet - a.atFeet <= options.jogFeet
                    && a.degrees * b.degrees < 0
                    && abs(a.degrees + b.degrees) < options.jogDegrees {
                    i += 2
                    continue
                }
            }
            result.append(turns[i])
            i += 1
        }
        return result
    }

    // MARK: Landmarks

    private func findLandmarks(points: [Coordinate], cum: [Double],
                               excluding ids: Set<FeatureID>) -> [Landmark] {
        guard points.count >= 2, !options.landmarkKinds.isEmpty else { return [] }
        var found: [Landmark] = []

        for poi in map.points where !ids.contains(poi.id) && options.landmarkKinds.contains(poi.kind) {
            var nearest = 0
            var nearestFeet = Double.infinity
            for (i, p) in points.enumerated() {
                let d = p.distanceFeet(to: poi.coordinate)
                if d < nearestFeet { nearestFeet = d; nearest = i }
            }
            guard nearestFeet <= options.passFeet else { continue }

            let heading = vector(from: points[max(nearest - 1, 0)],
                                 to: points[min(nearest + 1, points.count - 1)])
            guard heading.length > 0.5 else { continue }
            let offset = vector(from: points[nearest], to: poi.coordinate)
            found.append(Landmark(feet: cum[nearest], poi: poi,
                                  side: heading.cross(offset) > 0 ? "left" : "right"))
        }
        return found.sorted { $0.feet < $1.feet }
    }

    private func nouns(for p: IndoorPoint) -> (one: String, many: String, named: Bool) {
        switch p.kind {
        case .gate:
            let label = p.name.isEmpty ? "gate" : "gate \(p.name)"
            return (label, label, true)
        case .restroom:  return ("restroom", "restrooms", false)
        case .water:     return ("drinking fountain", "drinking fountains", false)
        case .atm:       return ("ATM", "ATMs", false)
        case .lactation: return ("lactation room", "lactation rooms", false)
        case .security:  return ("security checkpoint", "security checkpoint", true)
        case .food, .shop, .service:
            if p.name.isEmpty { return (p.kind.rawValue, p.kind.rawValue + "s", false) }
            return (p.name, p.name, true)
        case .other:     return ("place", "places", false)
        }
    }

    /// "gate A40 on your right", "2 restrooms on your left", ...
    private func phrases(for items: [Landmark]) -> [String] {
        struct Key: Hashable {
            let one: String
            let many: String
            let named: Bool
            let side: String
        }
        var order: [Key] = []
        var counts: [Key: Int] = [:]
        for item in items {
            let n = nouns(for: item.poi)
            let key = Key(one: n.one, many: n.many, named: n.named, side: item.side)
            if counts[key] == nil { order.append(key) }
            counts[key, default: 0] += 1
        }
        return order.map { key in
            let count = counts[key] ?? 1
            if key.named { return "\(key.one) on your \(key.side)" }
            if count == 1 {
                let article = "aeiou".contains(key.one.lowercased().first ?? "x") ? "an" : "a"
                return "\(article) \(key.one) on your \(key.side)"
            }
            return "\(count) \(key.many) on your \(key.side)"
        }
    }

    // MARK: Wording

    private func roundedFeet(_ feet: Double) -> Int {
        max(10, Int((feet / 10).rounded()) * 10)
    }

    /// The first step, which has to say which way to go before there is any path behind.
    /// With a heading:    "Turn left and walk about 120 feet toward gate A38".
    /// Without a heading: "Walk about 120 feet toward gate A38".
    /// The gate is the nearest one in the direction the route heads overall, so a start
    /// between A38 and A40 says A38 for routes one way and A40 for routes the other way.
    private func startText(points: [Coordinate], cum: [Double], upTo end: Int, length: Double,
                           heading: Double?, excluding startID: FeatureID) -> String {
        let feet = roundedFeet(length)

        // Overall direction of the route, measured over about `directionFeet`. A short
        // first stretch (such as a connector across the concourse) does not decide it.
        var k = 1
        while k < points.count - 1 && cum[k] < options.directionFeet { k += 1 }
        let routeDirection = vector(from: points[0], to: points[k])

        let gate = nearestGate(from: points[0], along: routeDirection, excluding: startID)
        let toward = gate.map { " toward \(nouns(for: $0).one)" } ?? ""

        if let heading {
            // Turn to face the gate when there is one, otherwise the first stretch.
            var j = 1
            while j < end && cum[j] < options.windowFeet { j += 1 }
            let face = gate.map { vector(from: points[0], to: $0.coordinate) }
                ?? vector(from: points[0], to: points[j])
            if face.length > 0.5 {
                // Positive = clockwise (to the right) of where the person faces.
                let relative = signedDegrees(bearing(of: face) - heading)
                return "\(orientationText(relative)) and walk about \(feet) feet\(toward)"
            }
        }
        return "Walk about \(feet) feet\(toward)"
    }

    /// The next numbered gate ahead in `direction`: within `gateDirectionFeet`, within
    /// `gateDirectionDegrees` of the direction, and at least `gateMinAheadFeet` ahead
    /// (so the gate you are standing beside is not named). Nil if there is none.
    private func nearestGate(from origin: Coordinate, along direction: Vec,
                             excluding startID: FeatureID) -> IndoorPoint? {
        guard direction.length > 0.5 else { return nil }
        let routeBearing = bearing(of: direction)
        var best: (gate: IndoorPoint, ahead: Double)?
        for gate in map.points where gate.kind == .gate && !gate.name.isEmpty && gate.id != startID {
            let offset = vector(from: origin, to: gate.coordinate)
            let ahead = offset.dot(direction) / direction.length
            guard ahead >= options.gateMinAheadFeet, offset.length <= options.gateDirectionFeet,
                  abs(signedDegrees(bearing(of: offset) - routeBearing)) <= options.gateDirectionDegrees
            else { continue }
            if ahead < (best?.ahead ?? .infinity) { best = (gate, ahead) }
        }
        return best?.gate
    }

    /// Degrees clockwise from north, 0..<360.
    private func bearing(of v: Vec) -> Double {
        let degrees = atan2(v.x, v.y) * 180 / .pi
        return degrees < 0 ? degrees + 360 : degrees
    }

    /// An angle folded into -180...180.
    private func signedDegrees(_ degrees: Double) -> Double {
        var d = degrees.truncatingRemainder(dividingBy: 360)
        if d > 180 { d -= 360 }
        if d < -180 { d += 360 }
        return d
    }

    /// How to turn to face the path, from where the person faces now.
    /// `degrees` is positive to the right.
    private func orientationText(_ degrees: Double) -> String {
        let side = degrees > 0 ? "right" : "left"
        let size = abs(degrees)
        if size < options.turnDegrees { return "Go straight ahead" }
        if size < 60 { return "Bear \(side)" }
        if size <= 135 { return "Turn \(side)" }
        return "Turn around"
    }

    private func turnText(_ degrees: Double) -> String {
        let side = degrees > 0 ? "left" : "right"
        let size = abs(degrees)
        if size < 60 { return "Bear \(side)." }
        if size > 135 { return "Make a sharp \(side)." }
        return "Turn \(side)."
    }

    private func arrivalText(points: [Coordinate], cum: [Double], end: IndoorPoint) -> String {
        let base = "You have arrived at \(end.title)."
        guard let last = points.last, points.count > 1 else { return base }

        // Direction of the last stretch of the path.
        var j = points.count - 1
        while j > 0 && cum[cum.count - 1] - cum[j] < 15 { j -= 1 }
        let heading = vector(from: points[j], to: last)
        guard heading.length > 0.5 else { return base }

        let toPlace = vector(from: last, to: end.coordinate)
        let sideways = heading.cross(toPlace) / heading.length   // positive = left
        let ahead = heading.dot(toPlace) / heading.length

        if abs(sideways) < 8 && ahead > 8 { return base + " It is straight ahead." }
        return base + " It is on your \(sideways > 0 ? "left" : "right")."
    }
}
