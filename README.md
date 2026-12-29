# Ghlbish Radio & TV

Android and iOS app (Flutter) that plays live radio and TV.

- Filter by country, city, language and category; arrange the list by any of them; search.
- Any number of favourite lists, which can be named, reordered and deleted; a station can be in several.
- Add, edit and delete stations. Import many from an M3U playlist, an Excel file (`.xlsx`) or CSV, from the phone or a link. `station_template.xlsx` shows the columns.
- More radio from two free public directories: [radio-browser.info](https://www.radio-browser.info) and [mp3quran.net](https://mp3quran.net/ar/api).
- Radio keeps playing with the screen off; TV keeps the screen on, and shrinks to a floating window (picture-in-picture) when you leave the app.
- Previous and next move through the list the station was picked from: in the player, the notification, the lock screen, and with headset and steering wheel buttons.
- A strip of stations along the bottom of the player, for radio and TV, to switch without going back to the list. In full screen it comes and goes with the controls.
- Android Auto: browse radio by favourite list, country, language and category, and search by voice. Favourite stations are large buttons on the first page, like a car radio's presets.
- Play TV and radio on a TV with Google Cast (Chromecast, Google TV) on the same Wi-Fi network, with volume, previous and next from the phone. On Android also on TVs with DLNA, such as LG ones.
- Sleep timer: stops the station after a chosen time, from 5 minutes to 4 hours, on the TV as well.
- Shows the song or programme the radio stream names, and station logos. A logo can also come from an M3U (`tvg-logo`), a table column or the edit screen.
- Light and dark themes; follows the phone unless changed.
- Interface in Arabic, Sorani, Kurmanji, Turkish and English.

## Build

    flutter pub get
    flutter test
    flutter build apk --release --split-per-abi

Release builds are signed with the key named in `android/key.properties` (`storeFile`, `storePassword`, `keyAlias`). Keep that key: Android only installs an update signed with the same one.

### iOS

iOS apps can only be built on a Mac. `.github/workflows/ios.yml` does it on a GitHub-hosted one and puts an unsigned `.ipa` under the repository's releases. It has to be signed with an Apple ID to be installed: Sideloadly or AltStore do that from Windows, and with a free Apple ID the app must be renewed every 7 days.

`ios/Runner/TvWindow.swift` keeps the screen lit during TV and moves TV to a floating window.

## In the car

Cars only take the radio stations; TV is left out while driving.

Android Auto hides apps that were not installed from Google Play until its developer option "Unknown sources" is on: Android Auto settings, tap "Version and permission info" ten times, then the ⋮ menu, Developer settings, Unknown sources.

CarPlay shows the app's own icon and station lists only with an entitlement that Apple grants to a paid developer account, which this project does not have. That part is not written. Without it the app can still be played from the phone and controlled through the standard media controls (play, previous, next).

## On the TV

The TV opens the stream itself, through the media player every Cast device carries (app id CC1AD845), so the phone needs no Google Play services and no registered app. It follows that the TV can't send the request headers some imported stations ask for, and that an HLS stream must allow other sites to read it (CORS).

Other TVs are reached through DLNA (UPnP MediaRenderer). They know neither HLS nor https, so the phone fetches the stream and hands it on as one endless download over plain http (`lib/cast/relay.dart`); it has to stay on Wi-Fi meanwhile. HLS pieces are strung together, picture and sound joined where a station keeps them apart, and nothing is re-encoded: a TV that lacks a station's codec can't play it. Encrypted and fragmented-MP4 HLS is not supported there. The TV's list of formats decides which form a stream is offered in first; if it refuses, others follow: another type, a playlist of short pieces, a stated length. "Details from the TV" in the app shows how each attempt went. The aim is what LG lists for its TVs of 2014 (webOS 1): H.264 up to level 4.1 and 1080p at 30 pictures a second, and AAC only inside video. So lighter versions are preferred where a station has them, a claimed level 4.2 is lowered to 4.1, and radio is sent as a channel with a black picture, since these TVs call endless MP3 an "unrecognizable file". iOS only lets apps search for such TVs with Apple's permission, so it is left out there.

`test/fake_tv.dart` and `test/fake_dlna.dart` answer like such TVs, for the tests.

## Where things are

| What | Where |
| --- | --- |
| Channels that ship with the app | `assets/channels.json` |
| Station logos, 256×256 | `assets/logos/`, named in `channels.json` |
| Country, language and city names | `assets/names.json` (countries and languages from Unicode CLDR) |
| Interface texts | `lib/l10n/app_*.arb` |
| Playback, backup links, reconnecting | `lib/player/` |
| Playing on a TV: the Cast protocol, DLNA and the relay for it | `lib/cast/` |
| Finding TVs on the network | `CastFinder.kt`, `ios/Runner/CastFinder.swift`; DLNA: `lib/cast/dlna_finder.dart` |
| Folders for Android Auto | `lib/player/car_menu.dart` |
| M3U, Excel and CSV reading | `lib/data/station_importer.dart` |

To add an interface language: add its `app_xx.arb`, a column in `names.json`, and a line in `uiLanguages` (`lib/ui/labels.dart`).

A station is recognised by its first link. When that link changes, add `"id"` with the old one, so favourites on phones move to the new link.

Only links published by the broadcasters themselves belong in `channels.json`. Public IPTV lists also carry pay-TV channels that are shared without permission.
