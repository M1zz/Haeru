import Foundation

/// Loads extrema for a span of days, caching each day on disk.
/// Tide predictions for a past-issued day never change, so cached days are reused as-is.
actor TideRepository {
    private let client = TideAPIClient()
    private let jmaClient = JMATideClient()
    private let directory: URL

    init() {
        let base = FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask)[0]
        directory = base.appendingPathComponent("TideCache", isDirectory: true)
        try? FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
    }

    /// Fetches `days` days starting the day before `start` (so the first night has its previous high).
    func extremes(stationCode: String, start: Date, days: Int, serviceKey: String) async throws -> [TideExtreme] {
        let calendar = LowTidePlanner.calendar
        let firstDay = calendar.date(byAdding: .day, value: -1, to: calendar.startOfDay(for: start))!
        let dayList = (0..<(days + 1)).compactMap { calendar.date(byAdding: .day, value: $0, to: firstDay) }

        var all: [TideExtreme] = []
        var missing: [Date] = []
        for day in dayList {
            if let cached = cached(stationCode: stationCode, day: day) {
                all.append(contentsOf: cached)
            } else {
                missing.append(day)
            }
        }

        let client = self.client
        let results: [(Date, Result<[TideExtreme], Error>)] = await withTaskGroup(of: (Date, Result<[TideExtreme], Error>).self) { group in
            for day in missing {
                group.addTask {
                    do {
                        return (day, .success(try await client.fetchExtremes(stationCode: stationCode, day: day, serviceKey: serviceKey)))
                    } catch {
                        return (day, .failure(error))
                    }
                }
            }
            var collected: [(Date, Result<[TideExtreme], Error>)] = []
            for await item in group { collected.append(item) }
            return collected
        }

        var firstError: Error?
        for (day, result) in results {
            switch result {
            case let .success(chunk):
                all.append(contentsOf: chunk)
                store(chunk, stationCode: stationCode, day: day)
            case let .failure(error):
                if firstError == nil || error is TideAPIError { firstError = error }
            }
        }

        if let keyError = firstError as? TideAPIError, case .invalidKey = keyError { throw keyError }
        if all.isEmpty, let firstError { throw firstError }
        let unique = Dictionary(all.map { ($0.date, $0) }, uniquingKeysWith: { a, _ in a }).values
        return TideAPIClient.normalizeKinds(Array(unique))
    }

    /// Japan: JMA publishes a whole year per station in one file, so we cache the file itself.
    func japanExtremes(stationSymbol: String, start: Date, days: Int) async throws -> [TideExtreme] {
        let calendar = LowTidePlanner.calendar
        let firstDay = calendar.date(byAdding: .day, value: -1, to: calendar.startOfDay(for: start))!
        let end = calendar.date(byAdding: .day, value: days + 1, to: firstDay)!
        let years = Set([firstDay, end.addingTimeInterval(-1)].map { calendar.component(.year, from: $0) }).sorted()

        var all: [TideExtreme] = []
        var firstError: Error?
        for year in years {
            do {
                all.append(contentsOf: JMATideClient.parse(try await jmaYearText(stationSymbol: stationSymbol, year: year)))
            } catch {
                // Next year's table may not be published yet; keep what we have.
                if firstError == nil { firstError = error }
            }
        }

        let inRange = all.filter { $0.date >= firstDay && $0.date < end }
        if inRange.isEmpty { throw firstError ?? JMATideError.unexpectedFormat }
        return TideAPIClient.normalizeKinds(inRange)
    }

    private func jmaYearText(stationSymbol: String, year: Int) async throws -> String {
        let file = directory.appendingPathComponent("JMA_\(stationSymbol)_\(year).txt")
        if let cached = try? String(contentsOf: file, encoding: .utf8) { return cached }
        let text = try await jmaClient.fetchYear(stationSymbol: stationSymbol, year: year)
        try? text.write(to: file, atomically: true, encoding: .utf8)
        return text
    }

    func pruneOld(before date: Date) {
        let limit = date.addingTimeInterval(-3 * 86_400)
        guard let files = try? FileManager.default.contentsOfDirectory(at: directory, includingPropertiesForKeys: [.contentModificationDateKey]) else { return }
        for file in files {
            let modified = (try? file.resourceValues(forKeys: [.contentModificationDateKey]).contentModificationDate) ?? .distantPast
            if modified < limit { try? FileManager.default.removeItem(at: file) }
        }
    }

    // MARK: - Private

    private func fileURL(stationCode: String, day: Date) -> URL {
        directory.appendingPathComponent("\(stationCode)_\(TideAPIClient.requestDateString(day)).json")
    }

    private func cached(stationCode: String, day: Date) -> [TideExtreme]? {
        guard let data = try? Data(contentsOf: fileURL(stationCode: stationCode, day: day)) else { return nil }
        return try? JSONDecoder().decode([TideExtreme].self, from: data)
    }

    private func store(_ extremes: [TideExtreme], stationCode: String, day: Date) {
        guard let data = try? JSONEncoder().encode(extremes) else { return }
        try? data.write(to: fileURL(stationCode: stationCode, day: day), options: .atomic)
    }
}
