# Ghlbish Radio & TV

Android and iOS app (Flutter) that plays live radio and TV.

- Filter by country, city, language and category; arrange the list by any of them; search; favourites.
- Add, edit and delete stations. Import many from an M3U playlist, an Excel file (`.xlsx`) or CSV, from the phone or a link. `station_template.xlsx` shows the columns.
- More radio from two free public directories: [radio-browser.info](https://www.radio-browser.info) and [mp3quran.net](https://mp3quran.net/ar/api).
- Radio keeps playing with the screen off; TV keeps the screen on, and shrinks to a floating window (picture-in-picture) when you leave the app.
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

## Where things are

| What | Where |
| --- | --- |
| Channels that ship with the app | `assets/channels.json` |
| Station logos, 256×256 | `assets/logos/`, named in `channels.json` |
| Country, language and city names | `assets/names.json` (countries and languages from Unicode CLDR) |
| Interface texts | `lib/l10n/app_*.arb` |
| Playback, backup links, reconnecting | `lib/player/` |
| M3U, Excel and CSV reading | `lib/data/station_importer.dart` |

To add an interface language: add its `app_xx.arb`, a column in `names.json`, and a line in `uiLanguages` (`lib/ui/labels.dart`).

Only links published by the broadcasters themselves belong in `channels.json`. Public IPTV lists also carry pay-TV channels that are shared without permission.
