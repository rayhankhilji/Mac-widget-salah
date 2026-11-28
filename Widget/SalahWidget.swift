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
    /// change for the next two days (after each jamā'ah, and at midnight), then exit.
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
                for prayer in days[key]?.prayers ?? [] { moments.insert(prayer.jamaah) }
            }
            let entries = moments.filter { $0 >= now }.sorted().map { SalahEntry(date: $0, days: days) }
            completion(Timeline(entries: entries, policy: .after(midnight.addingTimeInterval(5 * 60))))
        }
    }
}

// MARK: - Widget

@main
struct SalahWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "SalahWidget", provider: Provider()) { entry in
            SalahWidgetView(entry: entry)
        }
        .configurationDisplayName("Masjid Al-Falah")
        .description("Today's prayer and jamā'ah times from Masjid Al-Falah, Ilford.")
        .supportedFamilies([.systemSmall, .systemMedium])
    }
}
