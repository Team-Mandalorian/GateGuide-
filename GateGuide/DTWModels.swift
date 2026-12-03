// DTWModels.swift
// Pared-down data model: routes between points of interest and gates in
// concourse A, all on one floor. No elevators, escalators, stairs or floor
// changes.
//
// The raw values of PointKind match what dtw_export_geojson.py writes into
// dtw_indoor.geojson ("kind").
//
// I could not compile this here (no Swift on my side), so expect to fix a small
// error or two on the first build.

import Foundation
import CoreLocation

// MARK: - Basics

/// "node/123" or "way/456" for OSM objects.
typealias FeatureID = String

/// CLLocationCoordinate2D is not Codable, so we keep our own.
struct Coordinate: Codable, Hashable {
    var latitude: Double
    var longitude: Double

    var clCoordinate: CLLocationCoordinate2D {
        CLLocationCoordinate2D(latitude: latitude, longitude: longitude)
    }

    /// Straight-line distance in feet.
    func distanceFeet(to other: Coordinate) -> Double {
        let a = CLLocation(latitude: latitude, longitude: longitude)
        let b = CLLocation(latitude: other.latitude, longitude: other.longitude)
        return a.distance(from: b) * 3.28084
    }
}

// MARK: - Kinds

/// Places a person can start from or go to.
enum PointKind: String, Codable {
    case gate, restroom, water, food, shop, atm, service, lactation, security, other

    // Unknown strings in the data become .other instead of failing to load.
    init(from decoder: Decoder) throws {
        let raw = try decoder.singleValueContainer().decode(String.self)
        self = PointKind(rawValue: raw) ?? .other
    }
}

/// Walkable lines on the floor.
enum WalkKind: String, Codable {
    case walk       // highway=corridor / footway / pedestrian / path
    case moving     // a moving walkway on this floor (conveying=*)
    case other

    init(from decoder: Decoder) throws {
        let raw = try decoder.singleValueContainer().decode(String.self)
        self = WalkKind(rawValue: raw) ?? .other
    }
}

// MARK: - OSM features (one floor)

/// A place: gate, restroom, water fountain, shop, security checkpoint...
struct IndoorPoint: Identifiable, Codable, Hashable {
    let id: FeatureID            // "node/6981737277"
    var kind: PointKind
    var name: String             // gate number (from ref) or place name
    var coordinate: Coordinate

    /// Text for map markers, VoiceOver and spoken directions.
    var title: String {
        switch kind {
        case .gate:      return name.isEmpty ? "Gate" : "Gate \(name)"
        case .restroom:  return "Restroom"
        case .water:     return "Drinking water"
        case .security:  return "Security checkpoint"
        case .atm:       return "ATM"
        case .lactation: return "Lactation room"
        default:         return name.isEmpty ? "Service" : name
        }
    }
}

/// A walkway, drawn as a line.
struct Walkway: Identifiable, Codable, Hashable {
    let id: FeatureID            // "way/1134479321"
    var kind: WalkKind
    var coordinates: [Coordinate]   // for drawing
    var nodeIDs: [Int64]            // same order; a shared id is a junction (for routing)
}

/// Everything loaded for concourse A. Only features on `floor` are kept when
/// the data is loaded, so no feature needs its own level.
struct ConcourseMap: Codable {
    var floor: Int
    var points: [IndoorPoint] = []
    var walkways: [Walkway] = []
}

// MARK: - Routes

enum StepKind: String, Codable {
    case walk, turn, arrive
}

struct RouteStep: Identifiable, Codable, Hashable {
    var id = UUID()
    var kind: StepKind
    var text: String             // the spoken sentence; made by our rules, not by OSM
    var distanceFeet: Double
    var coordinate: Coordinate
}

struct Route: Identifiable, Codable, Hashable {
    var id = UUID()
    var from: FeatureID          // IndoorPoint id where the route starts
    var to: FeatureID            // IndoorPoint id where it ends
    var totalFeet: Double
    var steps: [RouteStep]
    var path: [Coordinate] = []  // the walked line, start to end, for drawing on a map
}
