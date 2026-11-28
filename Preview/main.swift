import AppKit
import SwiftUI

// Renders the real widget views, with today's live times, to preview.png:
// one row for each time of day.
drawsStaticCountdown = true
let now = Date()
let days = try await PrayerStore.fetch(now: now)
let key = Clock.key(for: now)

@MainActor func card<V: View>(_ view: V, _ entry: SalahEntry, width: CGFloat) -> some View {
    view
        .foregroundStyle(.white)
        .padding(16)
        .frame(width: width, height: 170)
        .background(WidgetBackground(entry: entry))
        .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
}

let sheet = VStack(spacing: 28) {
    HStack(spacing: 34) {
        ForEach(0..<5, id: \.self) { index in
            PrayerIcon(index: index).frame(width: 56, height: 56)
        }
    }
    .foregroundStyle(.white)
    .padding(.horizontal, 44)
    .padding(.vertical, 26)
    .background(Color(red: 0.07, green: 0.10, blue: 0.24))
    .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
    ForEach(["06:40", "12:20", "15:10", "16:01", "21:15"], id: \.self) { time in
        let entry = SalahEntry(date: Clock.date(key: key, time: time) ?? now, days: days)
        HStack(spacing: 28) {
            card(NextView(entry: entry), entry, width: 170)
            card(ListView(entry: entry), entry, width: 170)
            card(MediumView(entry: entry), entry, width: 364)
        }
    }
}
.padding(40)
.background(Color(red: 0.86, green: 0.87, blue: 0.89))

let renderer = ImageRenderer(content: sheet)
renderer.scale = 2
guard let tiff = renderer.nsImage?.tiffRepresentation,
      let png = NSBitmapImageRep(data: tiff)?.representation(using: .png, properties: [:]) else {
    fatalError("render failed")
}
try png.write(to: URL(fileURLWithPath: "preview.png"))
print("wrote preview.png")
