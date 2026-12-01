// LocationProvider.swift
// Follows the person's location with Location Services while a view is on screen.
// Call `start()` from a SwiftUI `.task`; the updates stop when the task is cancelled.

import Foundation
import CoreLocation
import Observation

@Observable
final class LocationProvider {
    /// The latest known location, or nil if there is none yet (or access is off).
    private(set) var coordinate: Coordinate?
    /// A short note on why there is no location; empty while locations arrive.
    private(set) var status = "Waiting for your location…"

    func start() async {
        // The session asks for "while using the app" permission the first time.
        let session = CLServiceSession(authorization: .whenInUse)
        defer { session.invalidate() }

        do {
            for try await update in CLLocationUpdate.liveUpdates() {
                if let location = update.location {
                    coordinate = Coordinate(latitude: location.coordinate.latitude,
                                            longitude: location.coordinate.longitude)
                    status = ""
                } else if update.authorizationDenied || update.authorizationDeniedGlobally
                            || update.authorizationRestricted {
                    coordinate = nil
                    status = "Location access is off."
                } else if update.locationUnavailable {
                    status = "Your location is not available right now."
                }
            }
        } catch {
            status = "Location updates stopped: \(error.localizedDescription)"
        }
    }
}
