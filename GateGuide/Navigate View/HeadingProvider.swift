// HeadingProvider.swift
// Reads the compass so the first direction can say which way to turn.
// The heading is the direction the top of the phone points, so it only matches
// the person when the phone is held flat and pointing the way they face.
//
// `reliableHeading` is nil whenever the reading should not be trusted (no compass,
// interference, needs calibration, or too old); the router then falls back to
// naming a gate to walk toward.

import Foundation
import CoreLocation
import Observation

@Observable
final class HeadingProvider: NSObject, CLLocationManagerDelegate {
    /// Readings less accurate than this (in degrees) are not used.
    let maxErrorDegrees = 30.0
    /// Readings older than this (in seconds) are not used.
    let maxAgeSeconds = 10.0

    /// Degrees clockwise from north (true north when available).
    private(set) var heading: Double?
    /// Possible error of `heading` in degrees; negative means the reading is invalid.
    private(set) var errorDegrees: Double?
    private(set) var timestamp: Date?
    private(set) var isAvailable = CLLocationManager.headingAvailable()

    @ObservationIgnored private let manager = CLLocationManager()

    /// The heading if it is good enough to give left/right directions, otherwise nil.
    var reliableHeading: Double? {
        guard let heading, let errorDegrees, let timestamp,
              errorDegrees >= 0, errorDegrees <= maxErrorDegrees,
              Date().timeIntervalSince(timestamp) <= maxAgeSeconds else { return nil }
        return heading
    }

    /// Short text for the screen describing the compass state.
    var status: String {
        guard isAvailable else { return "No compass on this device; directions use gates." }
        guard let errorDegrees else { return "Waiting for the compass…" }
        if reliableHeading != nil {
            return "Compass ready (±\(Int(errorDegrees))°). Hold your phone flat, pointing the way you face."
        }
        if errorDegrees < 0 { return "Compass needs calibrating; directions use gates." }
        return "Compass is off by up to \(Int(errorDegrees))°; directions use gates."
    }

    func start() {
        isAvailable = CLLocationManager.headingAvailable()
        guard isAvailable else { return }
        manager.delegate = self
        manager.headingFilter = 5
        manager.startUpdatingHeading()
    }

    func stop() {
        manager.stopUpdatingHeading()
    }

    // The manager is created on the main thread, so its delegate calls arrive there.
    nonisolated func locationManager(_ manager: CLLocationManager, didUpdateHeading newHeading: CLHeading) {
        // trueHeading is negative when it cannot be worked out; fall back to magnetic.
        let value = newHeading.trueHeading >= 0 ? newHeading.trueHeading : newHeading.magneticHeading
        let error = newHeading.headingAccuracy
        let time = newHeading.timestamp
        MainActor.assumeIsolated {
            heading = value
            errorDegrees = error
            timestamp = time
        }
    }

    // Let iOS show its calibration prompt when the compass needs it.
    nonisolated func locationManagerShouldDisplayHeadingCalibration(_ manager: CLLocationManager) -> Bool {
        true
    }
}
