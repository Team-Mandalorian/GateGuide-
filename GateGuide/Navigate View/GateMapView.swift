// GateMapView.swift
// A map of concourse A with every routable gate plotted on the top half of the
// screen, and the list of gates on the bottom half. Tap a gate in the list to
// preview the route to it; tap a marker to find that gate in the list.

import SwiftUI
import MapKit

struct GateMapView: View {
    @State private var planner = RoutePlanner()
    @State private var position: MapCameraPosition = .automatic
    @State private var selectedGateID: FeatureID?
    @State private var path: [IndoorPoint] = []

    var body: some View {
        NavigationStack(path: $path) {
            VStack(spacing: 0) {
                map
                    .containerRelativeFrame(.vertical) { height, _ in height / 2 }
                gateList
            }
            .navigationTitle("Concourse A")
            .navigationBarTitleDisplayMode(.inline)
            .navigationDestination(for: IndoorPoint.self) { gate in
                RoutePreviewView(planner: planner, gate: gate)
            }
        }
        .task {
            planner.load()
            position = .fitting(planner.gates.map(\.coordinate))
        }
        .task { await planner.location.start() }
        .onAppear { planner.compass.start() }
        .onDisappear { planner.compass.stop() }
    }

    private var map: some View {
        Map(position: $position, selection: $selectedGateID) {
            ForEach(planner.gates) { gate in
                // The gate number inside the balloon, so each one can be told
                // apart even when the labels are hidden at this zoom.
                Marker(gate.title, monogram: Text(gate.name),
                       coordinate: gate.coordinate.clCoordinate)
                    .tint(.blue)
                    .tag(gate.id)
            }
            UserAnnotation()
        }
        .mapStyle(.standard(pointsOfInterest: .excludingAll))
        .mapControls {
            MapUserLocationButton()
            MapCompass()
            MapScaleView()
        }
    }

    private var gateList: some View {
        ScrollViewReader { proxy in
            List {
                if let error = planner.loadError {
                    Text(error)
                }
                Section("Choose a gate") {
                    ForEach(planner.gates) { gate in
                        Button {
                            selectedGateID = gate.id
                            path.append(gate)
                        } label: {
                            HStack {
                                Text(gate.title)
                                    .foregroundStyle(.primary)
                                Spacer()
                                Image(systemName: "chevron.right")
                                    .foregroundStyle(.tertiary)
                                    .accessibilityHidden(true)
                            }
                        }
                        .accessibilityHint("Shows the route to this gate.")
                        .listRowBackground(gate.id == selectedGateID ? Color.accentColor.opacity(0.15) : nil)
                        .id(gate.id)
                    }
                }
            }
            .listStyle(.plain)
            // A marker tapped on the map brings its gate into view in the list.
            .onChange(of: selectedGateID) { _, id in
                guard let id else { return }
                withAnimation { proxy.scrollTo(id, anchor: .center) }
            }
        }
    }
}

extension MapCameraPosition {
    /// A camera region that shows all of `coordinates`, with a margin around them.
    static func fitting(_ coordinates: [Coordinate]) -> MapCameraPosition {
        guard let first = coordinates.first else { return .automatic }
        var minLat = first.latitude, maxLat = first.latitude
        var minLon = first.longitude, maxLon = first.longitude
        for c in coordinates {
            minLat = min(minLat, c.latitude); maxLat = max(maxLat, c.latitude)
            minLon = min(minLon, c.longitude); maxLon = max(maxLon, c.longitude)
        }
        let center = CLLocationCoordinate2D(latitude: (minLat + maxLat) / 2,
                                            longitude: (minLon + maxLon) / 2)
        // 40% margin, and never closer than roughly a city block.
        let span = MKCoordinateSpan(latitudeDelta: max((maxLat - minLat) * 1.4, 0.001),
                                    longitudeDelta: max((maxLon - minLon) * 1.4, 0.001))
        return .region(MKCoordinateRegion(center: center, span: span))
    }
}

#Preview {
    GateMapView()
}
