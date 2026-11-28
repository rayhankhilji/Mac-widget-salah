import Foundation

// Smoke test: the live feed still decodes and gives five sane prayers for today.
let now = Date()
let days = try await PrayerStore.fetch(now: now)
guard let today = days[Clock.key(for: now)] else { fatalError("no entry for today") }
let prayers = today.prayers
precondition(prayers.count == 5, "expected 5 prayers")
precondition(zip(prayers, prayers.dropFirst()).allSatisfy { $0.begins < $1.begins }, "prayers out of order")
precondition(prayers.allSatisfy { $0.jamaah >= $0.begins }, "jamaah before start")
print("\(today.key) (\(today.hijriDate ?? "?")), \(days.count) days fetched")
for p in prayers { print("  \(p.name): begins \(Clock.time(p.begins)), jamaah \(Clock.time(p.jamaah))") }
