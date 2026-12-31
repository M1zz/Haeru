import Foundation

/// Japanese tide tables, kept on disk once downloaded.
actor TideRepository {
    private let jmaClient = JMATideClient()
    private let directory: URL

    init() {
        let base = FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask)[0]
        directory = base.appendingPathComponent("TideCache", isDirectory: true)
        try? FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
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
        return TideExtreme.labelled(inRange)
    }

    private func jmaYearText(stationSymbol: String, year: Int) async throws -> String {
        let file = directory.appendingPathComponent("JMA_\(stationSymbol)_\(year).txt")
        if let cached = try? String(contentsOf: file, encoding: .utf8) { return cached }
        let text = try await jmaClient.fetchYear(stationSymbol: stationSymbol, year: year)
        try? text.write(to: file, atomically: true, encoding: .utf8)
        return text
    }

    /// Drops tables from past years.
    func pruneOld(before date: Date) {
        let year = LowTidePlanner.calendar.component(.year, from: date.addingTimeInterval(-3 * 86_400))
        guard let files = try? FileManager.default.contentsOfDirectory(at: directory, includingPropertiesForKeys: nil) else { return }
        for file in files where (Int(file.deletingPathExtension().lastPathComponent.suffix(4)) ?? 0) < year {
            try? FileManager.default.removeItem(at: file)
        }
    }
}
