import Foundation

/// One day of the masjid's timetable, exactly as served by
/// https://masjid-alfalah.org.uk/api/prayer-times
struct PrayerDay: Codable, Hashable {
    var date: String
    var hijriDate: String?
    var fajr: String
    var sunrise: String
    var dhuhr: String
    var asr: String
    var maghrib: String
    var isha: String
    var fajrIqamahDelay: Int?
    var dhuhrIqamahDelay: Int?
    var asrIqamahDelay: Int?
    var maghribIqamahDelay: Int?
    var ishaIqamahDelay: Int?
    var isJumuah: Bool?

    /// "2026-11-28"
    var key: String { String(date.prefix(10)) }

    var prayers: [Prayer] {
        let rows: [(String, String, Int?)] = [
            ("Fajr", fajr, fajrIqamahDelay),
            (isJumuah == true ? "Jumu'ah" : "Dhuhr", dhuhr, dhuhrIqamahDelay),
            ("Asr", asr, asrIqamahDelay),
            ("Maghrib", maghrib, maghribIqamahDelay),
            ("Isha", isha, ishaIqamahDelay),
        ]
        return rows.compactMap { name, time, delay in
            guard let begins = Clock.date(key: key, time: time) else { return nil }
            return Prayer(name: name, begins: begins,
                          jamaah: begins.addingTimeInterval(Double(delay ?? 0) * 60))
        }
    }
}

struct Prayer: Hashable {
    let name: String
    let begins: Date
    let jamaah: Date
}

/// All times are the masjid's local time (Ilford), whatever the Mac's zone is.
enum Clock {
    static let calendar: Calendar = {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = TimeZone(identifier: "Europe/London") ?? .current
        return c
    }()

    static func key(for date: Date) -> String {
        let c = calendar.dateComponents([.year, .month, .day], from: date)
        return String(format: "%04d-%02d-%02d", c.year ?? 0, c.month ?? 0, c.day ?? 0)
    }

    static func date(key: String, time: String) -> Date? {
        let d = key.split(separator: "-").compactMap { Int($0) }
        let t = time.split(separator: ":").compactMap { Int($0) }
        guard d.count == 3, t.count >= 2 else { return nil }
        return calendar.date(from: DateComponents(year: d[0], month: d[1], day: d[2],
                                                  hour: t[0], minute: t[1]))
    }

    static func time(_ date: Date) -> String {
        let c = calendar.dateComponents([.hour, .minute], from: date)
        return String(format: "%d:%02d", c.hour ?? 0, c.minute ?? 0)
    }

    static func day(_ date: Date, plus days: Int) -> Date {
        calendar.date(byAdding: .day, value: days, to: calendar.startOfDay(for: date)) ?? date
    }
}

enum PrayerStore {
    private struct Response: Decodable { let docs: [PrayerDay] }

    private static var cacheURL: URL {
        let dir = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir.appendingPathComponent("prayer-times.json")
    }

    static func cached() -> [String: PrayerDay] {
        guard let data = try? Data(contentsOf: cacheURL),
              let days = try? JSONDecoder().decode([String: PrayerDay].self, from: data) else { return [:] }
        return days
    }

    /// Yesterday through ten days ahead: one ~13 KB request.
    static func fetch(now: Date = Date()) async throws -> [String: PrayerDay] {
        var parts = URLComponents(string: "https://masjid-alfalah.org.uk/api/prayer-times")!
        parts.queryItems = [
            URLQueryItem(name: "where[date][greater_than_equal]",
                         value: Clock.key(for: Clock.day(now, plus: -1)) + "T00:00:00.000Z"),
            URLQueryItem(name: "where[date][less_than_equal]",
                         value: Clock.key(for: Clock.day(now, plus: 10)) + "T00:00:00.000Z"),
            URLQueryItem(name: "sort", value: "date"),
            URLQueryItem(name: "limit", value: "60"),
            URLQueryItem(name: "depth", value: "0"),
        ]
        var request = URLRequest(url: parts.url!, cachePolicy: .reloadIgnoringLocalCacheData,
                                 timeoutInterval: 15)
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        let (data, response) = try await URLSession(configuration: .ephemeral).data(for: request)
        guard (response as? HTTPURLResponse)?.statusCode == 200 else { throw URLError(.badServerResponse) }
        let docs = try JSONDecoder().decode(Response.self, from: data).docs
        return Dictionary(docs.map { ($0.key, $0) }, uniquingKeysWith: { _, latest in latest })
    }

    /// Fresh times if the network is up, otherwise whatever was saved last time.
    static func refresh(now: Date = Date()) async -> [String: PrayerDay] {
        guard let fresh = try? await fetch(now: now), !fresh.isEmpty else { return cached() }
        if let data = try? JSONEncoder().encode(fresh) {
            try? data.write(to: cacheURL, options: .atomic)
        }
        return fresh
    }
}
