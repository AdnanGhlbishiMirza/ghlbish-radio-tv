# Ghlbish Radio & TV

Android and iOS app (Flutter) that plays live radio and TV.

- Filter by country, city, language and category; arrange the list by any of them; search.
- Any number of favourite lists, which can be named, reordered and deleted; a station can be in several.
- Add, edit and delete stations. Import many from an M3U playlist, an Excel file (`.xlsx`) or CSV, from the phone or a link. `station_template.xlsx` shows the columns.
- More radio from two free public directories: [radio-browser.info](https://www.radio-browser.info) and [mp3quran.net](https://mp3quran.net/ar/api).
- Radio keeps playing with the screen off; TV keeps the screen on, and shrinks to a floating window (picture-in-picture) when you leave the app.
- Previous and next move through the list the station was picked from: in the player, the notification, the lock screen, and with headset and steering wheel buttons.
- Android Auto: browse radio by favourite list, country, language and category, and search by voice. Favourite stations are large buttons on the first page, like a car radio's presets.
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

## Where things are

| What | Where |
| --- | --- |
| Channels that ship with the app | `assets/channels.json` |
| Station logos, 256×256 | `assets/logos/`, named in `channels.json` |
| Country, language and city names | `assets/names.json` (countries and languages from Unicode CLDR) |
| Interface texts | `lib/l10n/app_*.arb` |
| Playback, backup links, reconnecting | `lib/player/` |
| Folders for Android Auto | `lib/player/car_menu.dart` |
| M3U, Excel and CSV reading | `lib/data/station_importer.dart` |

To add an interface language: add its `app_xx.arb`, a column in `names.json`, and a line in `uiLanguages` (`lib/ui/labels.dart`).

Only links published by the broadcasters themselves belong in `channels.json`. Public IPTV lists also carry pay-TV channels that are shared without permission.
