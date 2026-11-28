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

    /// Every moment in the day at which the widget looks different.
    static func moments(in day: PrayerDay) -> [Date] {
        // Each prayer starting, each jamā'ah, sunrise, and every hour so the light moves.
        day.prayers.flatMap { [$0.begins, $0.jamaah] }
            + (0..<24).compactMap { Clock.date(key: day.key, time: "\($0):00") }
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
    case night, dawn, day, golden, dusk

    var colors: [Color] {
        switch self {
        case .night: return [rgb(0x050816), rgb(0x0D1433), rgb(0x1A2450)]
        case .dawn: return [rgb(0x121742), rgb(0x44397A), rgb(0xA4667C)]
        case .day: return [rgb(0x164E99), rgb(0x3378C6), rgb(0x5C9EDD)]
        case .golden: return [rgb(0x173678), rgb(0x3A5AA6), rgb(0x8068A6)]
        case .dusk: return [rgb(0x15163F), rgb(0x5E3672), rgb(0xC0624E)]
        }
    }
}

private func rgb(_ hex: UInt32, _ opacity: Double = 1) -> Color {
    Color(red: Double((hex >> 16) & 0xFF) / 255, green: Double((hex >> 8) & 0xFF) / 255,
          blue: Double(hex & 0xFF) / 255).opacity(opacity)
}

extension SalahEntry {
    var sky: Sky {
        guard let today, let sunrise = Clock.date(key: today.key, time: today.sunrise),
              today.prayers.count == 5 else { return .night }
        let prayers = today.prayers
        if date < prayers[0].begins { return .night }
        if date < sunrise { return .dawn }
        if date < prayers[2].begins { return .day }
        if date < prayers[3].begins { return .golden }
        if date < prayers[4].begins { return .dusk }
        return .night
    }

    /// How far the sun is through its day, 0 at sunrise and 1 at sunset.
    var daylight: Double {
        guard let today, let sunrise = Clock.date(key: today.key, time: today.sunrise),
              today.prayers.count == 5 else { return 0.5 }
        let length = today.prayers[3].begins.timeIntervalSince(sunrise)
        return length > 0 ? min(max(date.timeIntervalSince(sunrise) / length, 0), 1) : 0.5
    }
}

/// A sky gradient, with a soft light where the sun is and stars at night.
struct WidgetBackground: View {
    let entry: SalahEntry

    private static let stars: [(x: Double, y: Double, size: Double, glow: Double)] = [
        (0.08, 0.12, 1.4, 0.50), (0.21, 0.31, 1.0, 0.30), (0.33, 0.09, 1.2, 0.40), (0.46, 0.22, 0.9, 0.25),
        (0.58, 0.07, 1.5, 0.55), (0.69, 0.27, 1.0, 0.30), (0.79, 0.13, 1.2, 0.45), (0.92, 0.24, 0.9, 0.30),
        (0.14, 0.52, 0.9, 0.22), (0.39, 0.44, 1.1, 0.25), (0.63, 0.50, 0.9, 0.20), (0.87, 0.46, 1.2, 0.30),
        (0.27, 0.68, 0.8, 0.16), (0.74, 0.70, 0.9, 0.16), (0.52, 0.80, 0.8, 0.12), (0.95, 0.64, 0.8, 0.14),
    ]

    private var light: (color: Color, center: UnitPoint, reach: Double) {
        let sun = UnitPoint(x: 0.08 + 0.84 * entry.daylight, y: 1.0 - 1.1 * sin(.pi * entry.daylight))
        switch entry.sky {
        case .night: return (rgb(0x8FA4FF, 0.16), UnitPoint(x: 0.85, y: -0.1), 1.2)
        case .dawn: return (rgb(0xFF9E74, 0.55), UnitPoint(x: 0.1, y: 1.08), 1.0)
        case .day: return (rgb(0xFFF4D2, 0.30), sun, 0.95)
        case .golden: return (rgb(0xFF9A6B, 0.34), sun, 0.9)
        case .dusk: return (rgb(0xFF7F4D, 0.55), UnitPoint(x: 0.9, y: 1.08), 1.0)
        }
    }

    var body: some View {
        GeometryReader { geo in
            ZStack {
                LinearGradient(colors: entry.sky.colors, startPoint: .top, endPoint: .bottom)
                if entry.sky == .night {
                    ForEach(Array(Self.stars.enumerated()), id: \.offset) { _, star in
                        Circle()
                            .fill(Color.white.opacity(star.glow))
                            .frame(width: star.size, height: star.size)
                            .position(x: star.x * geo.size.width, y: star.y * geo.size.height)
                    }
                }
                RadialGradient(colors: [light.color, light.color.opacity(0)], center: light.center,
                               startRadius: 0, endRadius: geo.size.height * light.reach)
            }
        }
    }
}

// MARK: - Icons

/// One hand-drawn icon per prayer, telling the story of the sun through the day:
/// rising, overhead, lowering, setting, and gone.
struct PrayerIcon: View {
    /// 0 Fajr, 1 Dhuhr, 2 Asr, 3 Maghrib, 4 Isha
    let index: Int

    var body: some View {
        GeometryReader { geo in
            let scale = min(geo.size.width, geo.size.height) / 24
            let transform = CGAffineTransform(scaleX: scale, y: scale)
            ZStack {
                lines.applying(transform)
                    .stroke(style: StrokeStyle(lineWidth: 1.5 * scale, lineCap: .round, lineJoin: .round))
                solids.applying(transform).fill()
            }
        }
        .aspectRatio(1, contentMode: .fit)
    }

    private func rays(_ path: inout Path, around center: CGPoint, from inner: Double, to outer: Double,
                      degrees: [Double]) {
        for degree in degrees {
            let angle = degree * .pi / 180
            path.move(to: CGPoint(x: center.x + cos(angle) * inner, y: center.y + sin(angle) * inner))
            path.addLine(to: CGPoint(x: center.x + cos(angle) * outer, y: center.y + sin(angle) * outer))
        }
    }

    private func line(_ path: inout Path, y: Double, from: Double, to: Double) {
        path.move(to: CGPoint(x: from, y: y))
        path.addLine(to: CGPoint(x: to, y: y))
    }

    private var lines: Path {
        var path = Path()
        switch index {
        case 0: // Sun half-risen over the horizon, first rays.
            let center = CGPoint(x: 12, y: 17.5)
            path.addArc(center: center, radius: 4.5, startAngle: .degrees(180), endAngle: .degrees(360), clockwise: false)
            rays(&path, around: center, from: 7.5, to: 10, degrees: [-150, -90, -30])
            line(&path, y: 17.5, from: 2.5, to: 21.5)
        case 1: // Sun overhead.
            let center = CGPoint(x: 12, y: 12)
            path.addEllipse(in: CGRect(x: 8, y: 8, width: 8, height: 8))
            rays(&path, around: center, from: 7, to: 9.5, degrees: [0, 45, 90, 135, 180, 225, 270, 315])
        case 2: // Sun lowering towards the horizon.
            let center = CGPoint(x: 12, y: 10.5)
            path.addEllipse(in: CGRect(x: 8.5, y: 7, width: 7, height: 7))
            rays(&path, around: center, from: 6, to: 8, degrees: [180, 225, 270, 315, 0])
            line(&path, y: 20.5, from: 4, to: 20)
        case 3: // Sun sinking, its light on the water.
            path.addArc(center: CGPoint(x: 12, y: 13), radius: 5, startAngle: .degrees(180), endAngle: .degrees(360), clockwise: false)
            line(&path, y: 13, from: 2.5, to: 21.5)
            line(&path, y: 16.75, from: 6.5, to: 17.5)
            line(&path, y: 20.5, from: 10, to: 14)
        default: // Crescent moon.
            let moon = Path(ellipseIn: CGRect(x: 3.5, y: 5.5, width: 15, height: 15))
            path = moon.subtracting(Path(ellipseIn: CGRect(x: 8.2, y: 2.6, width: 13.5, height: 13.5)))
        }
        return path
    }

    private var solids: Path {
        var path = Path()
        guard index == 4 else { return path }
        // A four-pointed star beside the moon.
        let center = CGPoint(x: 17.6, y: 7.2)
        for step in 0..<8 {
            let angle = Double(step) * .pi / 4 - .pi / 2
            let radius = step % 2 == 0 ? 3.2 : 0.95
            let point = CGPoint(x: center.x + cos(angle) * radius, y: center.y + sin(angle) * radius)
            if step == 0 { path.move(to: point) } else { path.addLine(to: point) }
        }
        path.closeSubpath()
        return path
    }
}

// MARK: - Pieces

/// Set by the preview renderer, where a live-updating countdown cannot be drawn.
var drawsStaticCountdown = false

private func caps(_ text: String) -> some View {
    Text(text.uppercased())
        .font(.system(size: 9.5, weight: .semibold))
        .tracking(0.7)
        .opacity(0.55)
}

/// Icon, name, jamā'ah time and countdown for the next prayer.
private struct Hero: View {
    let entry: SalahEntry
    let next: Prayer

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 6) {
                PrayerIcon(index: entry.rows.firstIndex(of: next) ?? 0)
                    .frame(width: 18, height: 18)
                Text(next.name)
                    .font(.system(size: 17, weight: .medium, design: .serif))
            }
            Text(Clock.time(next.jamaah))
                .font(.system(size: 46, weight: .light))
                .tracking(-1.2)
                .padding(.top, -1)
            countdown
                .font(.system(size: 12, weight: .medium))
                .opacity(0.8)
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

private func emphasis(_ prayer: Prayer, in entry: SalahEntry) -> Double {
    prayer == entry.next ? 1 : prayer.jamaah <= entry.date ? 0.36 : 0.76
}

/// The day at a glance: five icons, the bright one is next.
private struct DayTrack: View {
    let entry: SalahEntry

    var body: some View {
        HStack(spacing: 0) {
            ForEach(Array(entry.rows.enumerated()), id: \.offset) { index, prayer in
                if index > 0 { Spacer(minLength: 0) }
                PrayerIcon(index: index)
                    .frame(width: 15, height: 15)
                    .opacity(emphasis(prayer, in: entry))
            }
        }
    }
}

private struct Row: View {
    let entry: SalahEntry
    let index: Int
    let prayer: Prayer
    var showsBegins = false

    var body: some View {
        let isNext = prayer == entry.next
        HStack(spacing: 0) {
            PrayerIcon(index: index)
                .frame(width: 14, height: 14)
                .padding(.trailing, 8)
            Text(prayer.name)
            Spacer(minLength: 4)
            if showsBegins {
                Text(Clock.time(prayer.begins))
                    .fontWeight(.regular)
                    .opacity(0.72)
                    .frame(width: 44, alignment: .trailing)
            }
            Text(Clock.time(prayer.jamaah))
                .frame(width: showsBegins ? 58 : nil, alignment: .trailing)
        }
        .font(.system(size: 13, weight: isNext ? .semibold : .regular))
        .monospacedDigit()
        .lineLimit(1)
        .opacity(emphasis(prayer, in: entry))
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
                Text("Begins \(Clock.time(next.begins))")
                    .font(.system(size: 11))
                    .opacity(0.55)
                    .padding(.top, 1)
                Spacer(minLength: 0)
                DayTrack(entry: entry)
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
            ForEach(Array(entry.rows.enumerated()), id: \.offset) { index, prayer in
                Spacer(minLength: 0)
                Row(entry: entry, index: index, prayer: prayer)
            }
        }
    }
}

/// Medium: the next prayer beside the full timetable.
struct MediumView: View {
    let entry: SalahEntry

    var body: some View {
        HStack(spacing: 16) {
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
                    caps("Jamā'ah").frame(width: 58, alignment: .trailing)
                }
                ForEach(Array(entry.rows.enumerated()), id: \.offset) { index, prayer in
                    Spacer(minLength: 0)
                    Row(entry: entry, index: index, prayer: prayer, showsBegins: true)
                }
            }
            .frame(width: 190)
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
        .containerBackground(for: .widget) { WidgetBackground(entry: entry) }
    }
}
