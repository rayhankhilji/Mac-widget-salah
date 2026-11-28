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

    var rows: [Prayer] { today?.prayers ?? [] }

    /// The next jamā'ah still to come: later today, or tomorrow's Fajr after Isha.
    var next: Prayer? {
        rows.first { $0.jamaah > date } ?? tomorrow?.prayers.first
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

// MARK: - Views

private let gold = Color(red: 0.96, green: 0.82, blue: 0.50)

struct WidgetBackground: View {
    var body: some View {
        LinearGradient(colors: [Color(red: 0.05, green: 0.30, blue: 0.26),
                                Color(red: 0.02, green: 0.11, blue: 0.14)],
                       startPoint: .topLeading, endPoint: .bottomTrailing)
    }
}

struct SalahWidgetView: View {
    @Environment(\.widgetFamily) private var family
    let entry: SalahEntry

    var body: some View {
        Group {
            if entry.today == nil {
                VStack(spacing: 4) {
                    Image(systemName: "wifi.slash")
                    Text("Waiting for prayer times").font(.caption)
                }
                .opacity(0.8)
            } else if family == .systemMedium {
                MediumView(entry: entry)
            } else {
                SmallView(entry: entry)
            }
        }
        .foregroundStyle(.white)
        .containerBackground(for: .widget) { WidgetBackground() }
    }
}

private struct Countdown: View {
    let entry: SalahEntry
    let target: Date

    var body: some View {
        Text(timerInterval: min(entry.date, target)...target, countsDown: true)
            .monospacedDigit()
    }
}

struct SmallView: View {
    let entry: SalahEntry

    var body: some View {
        VStack(alignment: .leading, spacing: 5) {
            if let next = entry.next {
                VStack(alignment: .leading, spacing: 0) {
                    HStack(alignment: .firstTextBaseline) {
                        Text(next.name)
                        Spacer(minLength: 4)
                        Text(Clock.time(next.jamaah)).monospacedDigit()
                    }
                    .font(.system(size: 18, weight: .bold, design: .rounded))
                    HStack {
                        Text("Jamā'ah in")
                        Countdown(entry: entry, target: next.jamaah)
                            .multilineTextAlignment(.trailing)
                    }
                    .font(.system(size: 11, weight: .medium))
                    .foregroundStyle(gold)
                }
            }
            Spacer(minLength: 0)
            VStack(spacing: 1) {
                ForEach(entry.rows, id: \.self) { prayer in
                    HStack(spacing: 4) {
                        Text(prayer.name)
                        Spacer(minLength: 2)
                        Text(Clock.time(prayer.begins)).opacity(0.6)
                        Text(Clock.time(prayer.jamaah))
                            .fontWeight(.bold)
                            .frame(width: 36, alignment: .trailing)
                    }
                    .font(.system(size: 11))
                    .monospacedDigit()
                    .lineLimit(1)
                    .padding(.horizontal, 5)
                    .padding(.vertical, 2)
                    .background(Color.white.opacity(prayer == entry.next ? 0.16 : 0),
                                in: RoundedRectangle(cornerRadius: 5, style: .continuous))
                }
            }
            .padding(.horizontal, -5)
        }
    }
}

struct MediumView: View {
    let entry: SalahEntry

    var body: some View {
        HStack(spacing: 14) {
            if let next = entry.next {
                VStack(alignment: .leading, spacing: 0) {
                    Text("NEXT JAMĀ'AH")
                        .font(.system(size: 9, weight: .semibold))
                        .opacity(0.6)
                    Text(next.name)
                        .font(.system(size: 20, weight: .bold, design: .rounded))
                    Text(Clock.time(next.jamaah))
                        .font(.system(size: 32, weight: .semibold, design: .rounded))
                        .monospacedDigit()
                    Spacer(minLength: 0)
                    HStack(spacing: 4) {
                        Text("in")
                        Countdown(entry: entry, target: next.jamaah)
                    }
                    .font(.system(size: 13, weight: .medium))
                    .foregroundStyle(gold)
                }
                .lineLimit(1)
                .minimumScaleFactor(0.7)
                .frame(width: 92, alignment: .leading)
            }
            VStack(spacing: 0) {
                HStack(spacing: 2) {
                    ForEach(entry.rows, id: \.self) { prayer in
                        VStack(spacing: 8) {
                            Text(prayer.name)
                                .font(.system(size: 10, weight: .semibold))
                            Text(Clock.time(prayer.begins))
                                .font(.system(size: 12))
                                .opacity(0.6)
                            Text(Clock.time(prayer.jamaah))
                                .font(.system(size: 13, weight: .bold))
                        }
                        .monospacedDigit()
                        .lineLimit(1)
                        .minimumScaleFactor(0.7)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 12)
                        .background(Color.white.opacity(prayer == entry.next ? 0.16 : 0),
                                    in: RoundedRectangle(cornerRadius: 8, style: .continuous))
                    }
                }
                Spacer(minLength: 0)
                Text(footer)
                    .font(.system(size: 10))
                    .opacity(0.6)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
            }
        }
    }

    private var footer: String {
        guard let today = entry.today else { return "" }
        var parts: [String] = []
        if let sunrise = Clock.date(key: today.key, time: today.sunrise) {
            parts.append("Sunrise \(Clock.time(sunrise))")
        }
        if let hijri = today.hijriDate { parts.append(hijri) }
        return parts.joined(separator: "  ·  ")
    }
}
