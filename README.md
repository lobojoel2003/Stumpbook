<p align="center">
  <img src="docs/images/banner.png" alt="Stumpbook: sell your timber with your eyes open" width="100%">
</p>

<p align="center">
  <a href="https://github.com/lobojoel2003/Stumpbook/actions/workflows/ci.yml"><img src="https://github.com/lobojoel2003/Stumpbook/actions/workflows/ci.yml/badge.svg?branch=main" alt="CI"></a>
  <a href="https://github.com/lobojoel2003/Stumpbook/releases/latest"><img src="https://img.shields.io/github/v/release/lobojoel2003/Stumpbook?sort=semver&color=2E5E3E" alt="Latest release"></a>
  <a href="LICENSE"><img src="https://img.shields.io/badge/license-GPL--3.0--or--later-7A5230" alt="License: GPL-3.0-or-later"></a>
  <img src="https://img.shields.io/badge/Flutter-3.50-02569B?logo=flutter" alt="Flutter 3.50">
  <img src="https://img.shields.io/badge/platforms-Android%20%7C%20iOS-D9A441" alt="Android and iOS">
</p>

# Stumpbook

**A timber sale guide and load-ticket checker for woodland owners.**

Families who own woodland may sell timber once or twice in a lifetime. Many take the first offer, sign the buyer's contract, and are paid per truckload, with no easy way to check the volumes on the scale tickets. The buyer does this every week; the owner does it once and has no tools.

Stumpbook helps you through the whole sale on your phone. Draw the stand on a map, import your forester's cruise or record a few plots yourself, and see a value range from your state's stumpage prices. Build a sealed-bid package and work through a contract checklist. During the harvest, photograph each scale ticket: Stumpbook reads it on the phone and keeps a running tally by product against the cruise and the payments. It flags missing load tickets and prices that don't match the contract.

Everything stays on the device: no account and no server.

## Why it matters

- About **60 percent of US forest land is privately owned**: 412 million acres held by more than 10 million owners ([USDA Forest Service, National Woodland Owner Survey](https://research.fs.usda.gov/programs/nwos)).
- Research cited by [University of Wisconsin Extension](https://forestry.extension.wisc.edu/2022/12/why-do-i-need-a-forester-for-my-timber-sale) found that owners who used a forester to run their sale **received 23 percent more** than those who did not.
- The free tools that exist serve foresters, not owners. [opencruise](https://github.com/jcrivard/opencruise) records a timber cruise, and [stumpage-us](https://github.com/mihiarc/stumpage-us) collects public stumpage prices. Extension services publish guides and contract checklists as PDFs. Nothing helps an owner run a sale and then check every load.

## Features

| | |
|---|---|
| 🗺️ **Stand maps** | Trace each harvest unit on USGS aerial imagery or topo maps (MapLibre), or walk the line and drop GPS points. Acreage is computed live, and a crossed boundary gets a warning. |
| 🌲 **Cruise** | Import a forester's cruise as CSV: a volume summary or a tree tally, with loosely matched column names. You can also record fixed-radius or prism plots on the phone. Stumpbook expands plots to the stand with Mesavage–Girard volume tables (Doyle, Scribner or International ¼″) and reports the 95% sampling error. |
| 💲 **Value range** | Cruise volume × a low–high stumpage price sheet. Each state lists its price reports to search for. New sales start from clearly labeled example prices, so the screens work before you enter real ones. |
| 📨 **Sealed-bid package** | A printable PDF: notice of sale, stand map with scale bar and north arrow, estimated volumes, conditions of sale and a bid form, for a lump-sum or pay-as-cut sale. |
| ✅ **Contract checklist** | 28 items in six sections (boundaries, BMPs, insurance, performance bond, payment terms and more), each with notes. Exports as a PDF. |
| 📷 **Scale-ticket OCR** | Photograph a ticket and on-device text recognition fills in the load ticket, mill ticket, date, mill, truck, product, gross, tare, net, tons or board feet, rate and amount. Every field read from the photo is marked for you to check. |
| 🔎 **Load checker** | Running tally by product against the cruise and payments. It flags missing and duplicate ticket numbers, prices and payouts that differ from the contract, gross − tare ≠ net, loads outside the contract dates, harvest over the cruise, and overdue payments. |
| 📖 **Guide** | Eight plain-language steps from first walk to final inspection, plus a glossary. |
| 🔒 **Local-first** | SQLite on the device, JSON backup and restore, PDF harvest report, CSV ticket export. |

## Screenshots

<p align="center">
  <img src="docs/images/gallery-1.png" alt="Overview, woods and sell tabs" width="100%">
  <img src="docs/images/gallery-2.png" alt="Harvest checks, a flagged ticket and a sample plot" width="100%">
</p>

The screenshots show the built-in **sample sale**, a pay-as-cut pine sale in its sixth week of logging, with a missing load ticket, a load paid at the wrong rate, a scale ticket whose net weight doesn't add up, and payments running behind. Open it from the welcome screen to explore the app with realistic numbers.

### What it prints

<p align="center">
  <img src="docs/images/pdfs.png" alt="Notice of timber sale, sealed bid form, and harvest report" width="100%">
</p>

## How the load checker works

Give your logger a numbered **load-ticket book**. Each truck leaving the landing carries one ticket, and the mill's scale ticket refers to it. Stumpbook checks every load you enter:

| Check | Flags when |
|---|---|
| Missing load tickets | A number is skipped between recorded loads, or at the start of your ticket book |
| Duplicates | A load ticket or mill ticket number is used twice, or two loads have the same day, truck and weight |
| Price | The rate on a ticket differs from the contract price for that product |
| Payout | Amount paid ≠ volume × contract price (to the cent, within ½ %) |
| Weights | Gross − tare ≠ net, or net pounds ÷ 2,000 ≠ tons |
| Contract terms | A product isn't in the contract, or a load falls outside the contract dates |
| Cruise | A product runs more than 15% over the cruise, or wasn't in the cruise at all |
| Payments | Loads past the payment terms are worth more than you've been paid |

Each flag can be marked as explained with a note, for example "Ticket 4113 voided, truck broke down". It moves out of the open list and stays in the harvest report.

## Install

**Android:** download the APK for your phone from the [latest release](https://github.com/lobojoel2003/Stumpbook/releases/latest). Most phones need the `arm64-v8a` file; the `universal` file works everywhere. Allow installing from your browser when asked. Each release lists SHA-256 checksums.

**iOS:** each release includes an unsigned `.ipa` for sideloading. To run it on your own iPhone, build from source with Xcode and your Apple ID (below).

## Build from source

Requirements: [Flutter 3.50](https://docs.flutter.dev/get-started/install) (Dart 3.14), Android Studio with SDK 36 and JDK 17+, and for iOS, Xcode on macOS.

```bash
git clone https://github.com/lobojoel2003/Stumpbook.git
```

```bash
cd Stumpbook && flutter pub get
```

```bash
flutter run
```

Run the same checks as CI:

```bash
dart format --output=none --set-exit-if-changed lib test tool
```

```bash
flutter analyze
```

```bash
flutter test
```

Regenerate the README screenshots from the sample sale:

```bash
flutter test tool/screenshots --update-goldens
```

## Architecture

```
lib/
├── main.dart                 App entry: opens SQLite, wires services
└── src/
    ├── domain/               Pure Dart, no Flutter: the forestry and the checks
    │   ├── catalog.dart        Species, product classes, units, log rules
    │   ├── volume.dart         Mesavage–Girard tree volumes, log rules, conversions
    │   ├── geo.dart            Geodesic acreage, perimeter, centroid, self-intersection
    │   ├── cruise.dart         Plot expansion, sampling error, cruise summary
    │   ├── cruise_import.dart  CSV cruise reader (summary and tree tally)
    │   ├── valuation.dart      Value range from a price sheet
    │   ├── stumpage.dart       Regions, example prices, state report directory
    │   ├── ticket_parser.dart  OCR text → scale-ticket fields
    │   ├── harvest_check.dart  Tally, payments and every flag
    │   ├── checklist.dart      Contract checklist template
    │   └── models.dart         Records stored in SQLite and backups
    ├── data/                 Repository over SQLite (sqflite) or memory, backups, sample sale
    ├── services/             ML Kit OCR, camera/GPS/files/share, PDF generation, CSV export
    ├── state/                AppState (ChangeNotifier) and swappable platform services
    ├── theme/                Colors and typography (Fraunces + Inter)
    └── ui/                   Screens: home, sale (overview, woods, sell, harvest), guide
```

The domain layer has no Flutter dependency and carries most of the tests. The UI reads one in-memory `SaleBundle` per sale and recomputes derived numbers after every change. A woodland owner has a handful of sales at most.

## Methods and their limits

- **Tree volume:** Wiant's (1986) equations for the Mesavage and Girard form-class 78 tables, adjusted 3% per form-class point. Pulpwood uses a form-factor cubic volume and 85 ft³ per standard cord.
- **Plots:** fixed-radius plots expand by 1 ÷ plot size, prism plots by BAF ÷ basal area. Plots tagged to a stand expand by that stand's acres. Sampling error is the two-sided 95% Student's *t* interval.
- **Area:** spherical-excess polygon area on the WGS84 radius; accurate to well under 1% at stand scale.
- **Weight conversions** (tons per cord, tons per MBF by log rule) are regional rules of thumb. Stumpbook uses them only when a cruise and a contract use different units, and labels the result as converted.
- **Stumpage prices** change every quarter. Stumpbook ships *example* ranges only, labeled as such, and points you to the report your state publishes. Enter the real prices before you rely on the value range.

Stumpbook is not legal, tax or forestry advice. Work with a consulting forester and an attorney.

## Versioning and releases

Stumpbook follows [Semantic Versioning](https://semver.org). `version: X.Y.Z+N` in `pubspec.yaml` is the single source of truth: `X.Y.Z` is the version name and `N` is the build number (Android `versionCode`, iOS `CFBundleVersion`). Pushing a tag `vX.Y.Z` runs the [release workflow](.github/workflows/release.yml). It checks that the tag matches `pubspec.yaml` and `CHANGELOG.md`, runs the tests, and builds:

- Android APKs (per ABI and universal) and an App Bundle
- An unsigned iOS archive
- `SHA256SUMS.txt`

It then publishes a GitHub release with notes from the changelog. See [RELEASING.md](RELEASING.md) for the steps and for setting up your own signing key.

## Contributing

Bug reports, cruise and ticket formats that don't import, and state price-report corrections are all welcome. See [CONTRIBUTING.md](CONTRIBUTING.md). Please report security issues privately ([SECURITY.md](SECURITY.md)). What the app does with your data is in [PRIVACY.md](PRIVACY.md).

## License

Copyright © 2026 Joel Stain Lobo.

Stumpbook is free software: you can redistribute it and/or modify it under the terms of the [GNU General Public License](LICENSE), version 3 or (at your option) any later version.

Third-party components keep their own licenses: Inter and Fraunces fonts (SIL Open Font License, in `assets/fonts/`), MapLibre, and Google ML Kit text recognition (Google's ML Kit terms). Map imagery is from the [USGS National Map](https://www.usgs.gov/programs/national-geospatial-program/national-map) (public domain).
