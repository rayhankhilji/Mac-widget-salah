import SwiftUI
import WidgetKit

// MARK: - Entry

struct SalahEntry: TimelineEntry {
    let date: Date
    let today: PrayerDay?
    let tomorrow: PrayerDay?

    init(date: Date, days: [String: PrayerDay]) {
        self.date = date
        today = days[Clock.key(for: date)]
        tomorrow = days[Clock.key(for: Clock.day(date, plus: 1))]
    }

    /// Today, until the last jamā'ah has been prayed; then tomorrow.
    var day: PrayerDay? {
        guard let today else { return nil }
        if let last = today.prayers.last, last.jamaah <= date, let tomorrow { return tomorrow }
        return today
    }

    var rows: [Prayer] { day?.prayers ?? [] }

    /// The next jamā'ah still to come.
    var next: Prayer? { rows.first { $0.jamaah > date } }

    var sky: Sky {
        guard let today, let fajr = today.prayers.first, today.prayers.count == 5,
              let sunrise = Clock.date(key: today.key, time: today.sunrise) else { return .night }
        if date < fajr.begins { return .night }
        if date < sunrise { return .dawn }
        if date < today.prayers[3].begins { return .day }
        if date < today.prayers[4].begins { return .dusk }
        return .night
    }

    /// Every moment in the day at which the widget looks different.
    static func moments(in day: PrayerDay) -> [Date] {
        day.prayers.flatMap { [$0.begins, $0.jamaah] }
            + [Clock.date(key: day.key, time: day.sunrise)].compactMap { $0 }
    }

    static var sample: SalahEntry {
        let now = Date()
        let day = PrayerDay(date: Clock.key(for: now), hijriDate: "18 Jamadi-Ul-Ukhra",
                            fajr: "05:54", sunrise: "07:39", dhuhr: "11:53", asr: "14:10",
                            maghrib: "16:00", isha: "17:36",
                            fajrIqamahDelay: 66, dhuhrIqamahDelay: 67, asrIqamahDelay: 35,
                            maghribIqamahDelay: 2, ishaIqamahDelay: 54, isJumuah: false)
        var next = day
        next.date = Clock.key(for: Clock.day(now, plus: 1))
        return SalahEntry(date: now, days: [day.key: day, next.key: next])
    }
}

// MARK: - Sky

/// The background follows the light outside the masjid.
enum Sky {
    case night, dawn, day, dusk

    var colors: [Color] {
        func rgb(_ hex: UInt32) -> Color {
            Color(red: Double((hex >> 16) & 0xFF) / 255, green: Double((hex >> 8) & 0xFF) / 255,
                  blue: Double(hex & 0xFF) / 255)
        }
        switch self {
        case .night: return [rgb(0x060A1C), rgb(0x10183A), rgb(0x1B2552)]
        case .dawn: return [rgb(0x141A48), rgb(0x4B3F7C), rgb(0xB06F7C)]
        case .day: return [rgb(0x1B5AA6), rgb(0x3D82CC), rgb(0x62A4E2)]
        case .dusk: return [rgb(0x181A4A), rgb(0x6A3D78), rgb(0xCB6A52)]
        }
    }
}

struct WidgetBackground: View {
    let sky: Sky

    var body: some View {
        LinearGradient(colors: sky.colors, startPoint: .top, endPoint: .bottom)
    }
}

// MARK: - Pieces

/// Set by the preview renderer, where a live-updating countdown cannot be drawn.
var drawsStaticCountdown = false

private func caps(_ text: String) -> some View {
    Text(text.uppercased())
        .font(.system(size: 9.5, weight: .semibold))
        .tracking(0.6)
        .opacity(0.55)
}

/// Name, jamā'ah time and countdown for the next prayer.
private struct Hero: View {
    let entry: SalahEntry
    let next: Prayer
    var timeSize: CGFloat = 46

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(next.name)
                .font(.system(size: 15, weight: .semibold))
            Text(Clock.time(next.jamaah))
                .font(.system(size: timeSize, weight: .light))
                .tracking(-1)
                .padding(.top, -2)
            countdown
                .font(.system(size: 12))
                .opacity(0.7)
        }
        .lineLimit(1)
        .minimumScaleFactor(0.8)
    }

    @ViewBuilder private var countdown: some View {
        if drawsStaticCountdown {
            let minutes = Int(next.jamaah.timeIntervalSince(entry.date) / 60)
            Text(minutes >= 60 ? "in \(minutes / 60) hr, \(minutes % 60) min" : "in \(minutes) min")
        } else {
            Text("in \(next.jamaah, style: .relative)")
        }
    }
}

/// Five quiet marks for the day's prayers; the bright one is next.
private struct DayTrack: View {
    let entry: SalahEntry

    var body: some View {
        HStack(spacing: 4) {
            ForEach(entry.rows, id: \.self) { prayer in
                Capsule()
                    .fill(Color.white.opacity(prayer == entry.next ? 1 : prayer.jamaah <= entry.date ? 0.18 : 0.38))
                    .frame(height: 3)
            }
        }
    }
}

private struct Row: View {
    let entry: SalahEntry
    let prayer: Prayer
    var showsBegins = false

    var body: some View {
        let isNext = prayer == entry.next
        let isPast = prayer.jamaah <= entry.date
        HStack(spacing: 0) {
            Text(prayer.name)
            Spacer(minLength: 4)
            if showsBegins {
                Text(Clock.time(prayer.begins))
                    .opacity(isNext ? 0.7 : 0.75)
                    .fontWeight(.regular)
                    .frame(width: 44, alignment: .trailing)
            }
            Text(Clock.time(prayer.jamaah))
                .frame(width: showsBegins ? 60 : nil, alignment: .trailing)
        }
        .font(.system(size: 13, weight: isNext ? .semibold : .regular))
        .monospacedDigit()
        .lineLimit(1)
        .opacity(isNext ? 1 : isPast ? 0.38 : 0.78)
    }
}

private func dateLine(_ entry: SalahEntry) -> String {
    guard let day = entry.day, let date = Clock.date(key: day.key, time: "12:00") else { return "" }
    let formatter = DateFormatter()
    formatter.calendar = Clock.calendar
    formatter.timeZone = Clock.calendar.timeZone
    formatter.locale = Locale(identifier: "en_GB")
    formatter.dateFormat = "EEE d MMM"
    return formatter.string(from: date)
}

// MARK: - Layouts

/// Small: only the next prayer.
struct NextView: View {
    let entry: SalahEntry

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            if let next = entry.next {
                Hero(entry: entry, next: next)
                Spacer(minLength: 0)
                DayTrack(entry: entry)
                HStack {
                    Text("Begins").opacity(0.6)
                    Spacer()
                    Text(Clock.time(next.begins)).monospacedDigit()
                }
                .font(.system(size: 12))
                .padding(.top, 10)
            }
        }
    }
}

/// Small: the day's five jamā'ah times.
struct ListView: View {
    let entry: SalahEntry

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                caps(dateLine(entry))
                Spacer()
                caps("Jamā'ah")
            }
            ForEach(entry.rows, id: \.self) { prayer in
                Spacer(minLength: 0)
                Row(entry: entry, prayer: prayer)
            }
        }
    }
}

/// Medium: the next prayer beside the full timetable.
struct MediumView: View {
    let entry: SalahEntry

    var body: some View {
        HStack(spacing: 18) {
            VStack(alignment: .leading, spacing: 0) {
                if let next = entry.next {
                    Hero(entry: entry, next: next)
                }
                Spacer(minLength: 0)
                VStack(alignment: .leading, spacing: 2) {
                    if let day = entry.day, let sunrise = Clock.date(key: day.key, time: day.sunrise) {
                        Text("Sunrise \(Clock.time(sunrise))")
                    }
                    if let hijri = entry.day?.hijriDate { Text(hijri) }
                }
                .font(.system(size: 11))
                .lineLimit(1)
                .minimumScaleFactor(0.8)
                .opacity(0.6)
            }
            .frame(maxWidth: .infinity, alignment: .leading)

            Rectangle()
                .fill(Color.white.opacity(0.14))
                .frame(width: 1)

            VStack(spacing: 0) {
                HStack(spacing: 0) {
                    caps(dateLine(entry))
                    Spacer(minLength: 4)
                    caps("Begins").frame(width: 44, alignment: .trailing)
                    caps("Jamā'ah").frame(width: 60, alignment: .trailing)
                }
                ForEach(entry.rows, id: \.self) { prayer in
                    Spacer(minLength: 0)
                    Row(entry: entry, prayer: prayer, showsBegins: true)
                }
            }
            .frame(width: 184)
        }
    }
}

// MARK: - Widget view

struct SalahWidgetView: View {
    enum Style { case next, today }

    @Environment(\.widgetFamily) private var family
    let entry: SalahEntry
    let style: Style

    var body: some View {
        Group {
            if entry.day == nil {
                VStack(spacing: 6) {
                    Image(systemName: "wifi.slash")
                    Text("Waiting for prayer times").font(.system(size: 12))
                }
                .opacity(0.7)
            } else if style == .next {
                NextView(entry: entry)
            } else if family == .systemMedium {
                MediumView(entry: entry)
            } else {
                ListView(entry: entry)
            }
        }
        .foregroundStyle(.white)
        .containerBackground(for: .widget) { WidgetBackground(sky: entry.sky) }
    }
}
