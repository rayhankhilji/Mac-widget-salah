import AppKit
import SwiftUI

// Renders the real widget views, with today's live times, to preview.png.
let now = Date()
let entry = SalahEntry(date: now, days: try await PrayerStore.fetch(now: now))

@MainActor func card<V: View>(_ view: V, width: CGFloat) -> some View {
    view
        .foregroundStyle(.white)
        .padding(16)
        .frame(width: width, height: 170)
        .background(WidgetBackground())
        .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
}

let sheet = HStack(spacing: 28) {
    card(SmallView(entry: entry), width: 170)
    card(MediumView(entry: entry), width: 364)
}
.padding(36)
.background(Color(red: 0.55, green: 0.62, blue: 0.70))

let renderer = ImageRenderer(content: sheet)
renderer.scale = 2
guard let tiff = renderer.nsImage?.tiffRepresentation,
      let png = NSBitmapImageRep(data: tiff)?.representation(using: .png, properties: [:]) else {
    fatalError("render failed")
}
try png.write(to: URL(fileURLWithPath: "preview.png"))
print("wrote preview.png")
