import SwiftUI
import MapKit

/// Pick a reference station by where it is, not only by its name:
/// a map with every station on it, and a small map picture beside each name.
struct StationPickerView: View {
    @Environment(AppStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    @State private var query = ""
    @State private var country: Country = .korea
    @State private var camera: MapCameraPosition = .automatic

    /// While searching, look in both countries.
    private var stations: [Station] {
        query.isEmpty ? Station.stations(in: country) : Station.all.filter { $0.name.contains(query) || $0.displayName.localizedCaseInsensitiveContains(query) }
    }

    var body: some View {
        NavigationStack {
            List {
                Section {
                    Picker("나라", selection: $country) {
                        ForEach(Country.allCases) { Text($0.label).tag($0) }
                    }
                    .pickerStyle(.segmented)
                    .listRowBackground(Color.clear)
                    .listRowInsets(EdgeInsets())

                    map
                        .frame(height: 260)
                        .listRowInsets(EdgeInsets())
                }

                Section {
                    Button {
                        Task {
                            await store.useNearestStation()
                            dismiss()
                        }
                    } label: {
                        Label("내 위치에서 가까운 기준항", systemImage: "location.fill")
                    }
                } footer: {
                    Text("물때는 기준항 예보를 써요. 실제 갯벌은 기준항과 시간이 조금 다를 수 있어요.")
                        .font(.body)
                }

                Section {
                    ForEach(stations) { station in
                        Button {
                            choose(station)
                        } label: {
                            HStack(spacing: 12) {
                                StationThumbnail(station: station, side: 56)
                                Text(station.displayName).foregroundStyle(.primary)
                                Spacer()
                                if station == store.station {
                                    Image(systemName: "checkmark").foregroundStyle(.tint)
                                }
                            }
                        }
                    }
                }
            }
            .searchable(text: $query, prompt: "지역 이름")
            .navigationTitle("기준항 선택")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("닫기") { dismiss() }
                }
            }
            .onAppear {
                country = store.station.country
                camera = .region(Self.region(for: country))
            }
            .onChange(of: country) { _, new in
                withAnimation { camera = .region(Self.region(for: new)) }
            }
        }
    }

    private var map: some View {
        Map(position: $camera) {
            ForEach(stations) { station in
                Annotation(station.displayName, coordinate: station.location.coordinate) {
                    Button {
                        choose(station)
                    } label: {
                        let selected = station == store.station
                        Circle()
                            .fill(selected ? Color.orange : Color.accentColor)
                            .frame(width: selected ? 18 : 13, height: selected ? 18 : 13)
                            .overlay(Circle().stroke(.white, lineWidth: 2))
                            .shadow(radius: 2)
                            .padding(8)   // 손가락으로 누르기 쉽게
                            .contentShape(Circle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(station.displayName)
                }
            }
        }
        .mapStyle(.standard(pointsOfInterest: .excludingAll))
    }

    private func choose(_ station: Station) {
        store.station = station
        dismiss()
    }

    /// A view that fits every station of the country, with a little room around.
    private static func region(for country: Country) -> MKCoordinateRegion {
        let list = Station.stations(in: country)
        let lats = list.map(\.latitude), lons = list.map(\.longitude)
        guard let minLat = lats.min(), let maxLat = lats.max(), let minLon = lons.min(), let maxLon = lons.max() else {
            return MKCoordinateRegion()
        }
        return MKCoordinateRegion(
            center: CLLocationCoordinate2D(latitude: (minLat + maxLat) / 2, longitude: (minLon + maxLon) / 2),
            span: MKCoordinateSpan(latitudeDelta: (maxLat - minLat) * 1.25 + 0.5, longitudeDelta: (maxLon - minLon) * 1.25 + 0.5)
        )
    }
}

/// A small map picture of the coast around a station, with the station marked in the middle.
struct StationThumbnail: View {
    let station: Station
    let side: CGFloat

    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.displayScale) private var displayScale
    @State private var image: UIImage?

    private static let cache = NSCache<NSString, UIImage>()

    var body: some View {
        ZStack {
            if let image {
                Image(uiImage: image).resizable().scaledToFill()
            } else {
                Color(.tertiarySystemFill)
            }
            Circle()
                .fill(Color.orange)
                .frame(width: 8, height: 8)
                .overlay(Circle().stroke(.white, lineWidth: 1.5))
        }
        .frame(width: side, height: side)
        .clipShape(RoundedRectangle(cornerRadius: side * 0.22))
        .overlay(RoundedRectangle(cornerRadius: side * 0.22).stroke(.white.opacity(0.18), lineWidth: 1))
        .accessibilityHidden(true)
        .task(id: "\(station.code)-\(colorScheme)") { await load() }
    }

    private func load() async {
        let key = "\(station.code)-\(Int(side))-\(colorScheme)" as NSString
        if let cached = Self.cache.object(forKey: key) {
            image = cached
            return
        }
        image = nil
        let options = MKMapSnapshotter.Options()
        // 약 70km: 만과 섬의 모양으로 어디인지 알아볼 수 있는 넓이.
        options.region = MKCoordinateRegion(center: station.location.coordinate, latitudinalMeters: 70_000, longitudinalMeters: 70_000)
        options.size = CGSize(width: side, height: side)
        options.scale = displayScale
        options.pointOfInterestFilter = .excludingAll
        options.traitCollection = UITraitCollection(userInterfaceStyle: colorScheme == .dark ? .dark : .light)
        guard let snapshot = try? await MKMapSnapshotter(options: options).start() else { return }
        Self.cache.setObject(snapshot.image, forKey: key)
        if !Task.isCancelled { image = snapshot.image }
    }
}
