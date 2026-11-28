import SwiftUI
import WidgetKit

// MARK: - Timeline

struct Provider: TimelineProvider {
    func placeholder(in context: Context) -> SalahEntry { .sample }

    func getSnapshot(in context: Context, completion: @escaping (SalahEntry) -> Void) {
        if context.isPreview {
            completion(.sample)
            return
        }
        Task {
            let days = await PrayerStore.refresh()
            completion(SalahEntry(date: Date(), days: days))
        }
    }

    /// The system wakes this once a day. We hand it every moment the widget needs to
    /// change for the next two days (each prayer starting, each jamā'ah, midnight), then exit.
    func getTimeline(in context: Context, completion: @escaping (Timeline<SalahEntry>) -> Void) {
        Task {
            let now = Date()
            let days = await PrayerStore.refresh(now: now)
            let midnight = Clock.day(now, plus: 1)

            guard days[Clock.key(for: now)] != nil else {
                // Offline with nothing saved yet: try again shortly.
                completion(Timeline(entries: [SalahEntry(date: now, days: days)],
                                    policy: .after(now.addingTimeInterval(15 * 60))))
                return
            }

            var moments: Set<Date> = [now, midnight, Clock.day(now, plus: 2)]
            for offset in 0...1 {
                let key = Clock.key(for: Clock.day(now, plus: offset))
                if let day = days[key] { moments.formUnion(SalahEntry.moments(in: day)) }
            }
            let entries = moments.filter { $0 >= now }.sorted().map { SalahEntry(date: $0, days: days) }
            completion(Timeline(entries: entries, policy: .after(midnight.addingTimeInterval(5 * 60))))
        }
    }
}

// MARK: - Widgets

struct TodayWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "SalahWidget", provider: Provider()) { entry in
            SalahWidgetView(entry: entry, style: .today)
        }
        .configurationDisplayName("Al-Falah Today")
        .description("The day's prayer and jamā'ah times at Masjid Al-Falah, Ilford.")
        .supportedFamilies([.systemSmall, .systemMedium])
    }
}

struct NextWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "SalahNext", provider: Provider()) { entry in
            SalahWidgetView(entry: entry, style: .next)
        }
        .configurationDisplayName("Al-Falah Next Prayer")
        .description("The next jamā'ah at Masjid Al-Falah, Ilford, with a countdown.")
        .supportedFamilies([.systemSmall])
    }
}

@main
struct SalahWidgets: WidgetBundle {
    var body: some Widget {
        TodayWidget()
        NextWidget()
    }
}
