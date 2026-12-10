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
    /// Gate badge size; grows with Dynamic Type alongside the badge's `.cardTitle` text.
    @ScaledMetric(relativeTo: .headline) private var gateBadgeSize: CGFloat = 40

    var body: some View {
        NavigationStack(path: $path) {
            VStack(spacing: 0) {
                map
                    .containerRelativeFrame(.vertical) { height, _ in height / 2 }
                gateList
            }
            .background(Color.canvasBackground.ignoresSafeArea())
            .navigationTitle("Concourse A")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                GateGuideBrandToolbar(airportCode: "DTW", showBrandLeading: false)
            }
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
                    .tint(Color.forestPrimary)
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
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 10) {
                    if let error = planner.loadError {
                        Text(error)
                            .textStyle(.supporting)
                            .foregroundStyle(Color.inkSecondary)
                    }

                    Text("Choose a gate".uppercased())
                        .textStyle(.caption)
                        .tracking(0.9)
                        .foregroundStyle(Color.inkSecondary)
                        .accessibilityAddTraits(.isHeader)

                    ForEach(planner.gates) { gate in
                        gateRow(gate)
                            .id(gate.id)
                    }
                }
                .padding(.horizontal, 20)
                .padding(.top, 16)
                .padding(.bottom, 32)
            }
            .background(Color.canvasBackground)
            // A marker tapped on the map brings its gate into view in the list.
            .onChange(of: selectedGateID) { _, id in
                guard let id else { return }
                withAnimation { proxy.scrollTo(id, anchor: .center) }
            }
        }
    }

    /// A gate card in the list; the selected gate is highlighted in mint.
    private func gateRow(_ gate: IndoorPoint) -> some View {
        let isSelected = gate.id == selectedGateID
        return Button {
            selectedGateID = gate.id
            path.append(gate)
        } label: {
            HStack(spacing: 12) {
                Text(gate.name)
                    .font(.gateGuide(.cardTitle))
                    .foregroundStyle(isSelected ? .white : Color.forestPrimary)
                    .lineLimit(1)
                    // Fixed square keeps gate names aligned; long names shrink slightly to fit.
                    .minimumScaleFactor(0.75)
                    .padding(.horizontal, 3)
                    .frame(width: gateBadgeSize, height: gateBadgeSize)
                    .background(
                        RoundedRectangle(cornerRadius: 10, style: .continuous)
                            .fill(isSelected ? Color.forestPrimary : Color.mintTint)
                    )
                    .accessibilityHidden(true)

                // Font only, so the row button isn't announced as a heading.
                Text(gate.title)
                    .font(.gateGuide(.cardTitle))
                    .foregroundStyle(Color.inkPrimary)

                Spacer()

                Image(systemName: "chevron.right")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(Color.inkSecondary)
                    .accessibilityHidden(true)
            }
            .padding(12)
            .background(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .fill(isSelected ? Color.mintTint : Color.cardSurface)
                    .overlay(
                        RoundedRectangle(cornerRadius: 14, style: .continuous)
                            .stroke(isSelected ? Color.forestPrimary : Color.subtleBorder,
                                    lineWidth: 1)
                    )
            )
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .accessibilityHint("Shows the route to this gate.")
        .accessibilityAddTraits(isSelected ? .isSelected : [])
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
