# Salah Widget

A native macOS desktop widget showing today's prayer and jamā'ah times from
[Masjid Al-Falah, Ilford](https://masjid-alfalah.org.uk/prayer-time), with a live
countdown to the next jamā'ah. Small and medium sizes.

## How it stays light

It is a WidgetKit widget, so there is no app, daemon or menu-bar item running.
About once a day macOS wakes the widget for a moment; it downloads ~13 KB of
times from the masjid's own feed (`/api/prayer-times`), hands the system a
schedule of what to show and when, and exits. The countdown and the highlight
moving from one prayer to the next are drawn by macOS from that schedule. The
last download is saved, so it keeps working offline.

## Install

Requires macOS 14 or later.

**Without Xcode:** open the latest run under the repo's Actions tab, download the
`SalahWidget` artifact, unzip it and move `SalahWidget.app` to Applications.
The build is not notarised, so clear the download flag once, then open it:

```bash
xattr -dr com.apple.quarantine /Applications/SalahWidget.app
```

```bash
open /Applications/SalahWidget.app
```

**With Xcode:**

```bash
brew install xcodegen
```

```bash
xcodegen generate && open SalahWidget.xcodeproj
```

Then press Run.

Either way: right-click the desktop, choose **Edit Widgets**, search for
"Masjid Al-Falah" and drag it out. The app can be quit afterwards.

## Notes

- Times are always shown in UK time, whatever zone the Mac is in.
- On Fridays the Dhuhr slot is labelled Jumu'ah and shows the first khutbah time.
- The masjid's feed is unofficial; if they change their website the widget will
  keep showing saved times for up to ten days and then go blank.
