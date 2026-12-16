# Changelog

All notable changes to Stumpbook are documented here. The format follows
[Keep a Changelog](https://keepachangelog.com/en/1.1.0/), and the project uses
[Semantic Versioning](https://semver.org/spec/v2.0.0.html).

## [Unreleased]

## [1.0.0] - 2026-12-16

The first release: a complete timber sale, from mapping the stand to checking
the last load.

### Added

- **Sales**: create sales with owner, state and county, follow them through five
  stages (planning, taking bids, under contract, harvesting, closed), and see the
  next steps on an overview dashboard.
- **Stand maps**: draw harvest units on USGS imagery or topo maps with MapLibre,
  or walk the boundary and add GPS points. Live geodesic acreage, survey-acre
  override, and a warning for self-crossing boundaries.
- **Cruise**: import a forester's cruise from CSV (volume summary or tree tally,
  with flexible column names and unit detection), or type lines in by hand.
- **Plots**: record fixed-radius and prism plots on the phone with GPS. Volumes
  use Mesavage–Girard tables (Doyle, Scribner, International ¼″) and cords for
  pulpwood, with basal area, trees per acre and 95% sampling error.
- **Value range**: low–high stumpage value from an editable price sheet, with
  example prices for five US regions and a directory of state price reports.
- **Sealed-bid package**: PDF notice of sale with a vector stand map, estimated
  volumes, conditions of sale and a bid form, for lump-sum or pay-as-cut sales.
- **Contract checklist**: 28 items across six sections with notes, exportable
  as PDF; a contract editor for buyer, prices by product, dates, deposit,
  performance bond, payment terms and the load-ticket book.
- **Scale tickets**: photograph a ticket and read it with on-device ML Kit text
  recognition; every field read from the photo is marked for review. Tickets can
  also be typed in, with the next load-ticket number filled in.
- **Load checker**: running tally by product against the cruise and payments;
  flags missing, duplicate and out-of-book ticket numbers, price and payout
  mismatches, weight arithmetic, products and dates outside the contract,
  over-cruise harvest and overdue payments. Flags can be marked as explained.
- **Payments**: record checks and transfers; earned, received, balance and past
  due at a glance.
- **Reports and data**: harvest report PDF, ticket CSV export, and JSON backup
  and restore of every sale. All data stays on the device in SQLite.
- **Guide**: eight steps of a timber sale and a glossary, written for owners.
- **Sample sale**: a worked pay-as-cut pine sale to explore every screen.
- Light and dark themes, large-text layouts, and a new app icon.
- CI for formatting, analysis, tests, and Android and iOS builds; a tag-driven
  release workflow that publishes APKs, an App Bundle, an unsigned iOS archive
  and checksums.

[Unreleased]: https://github.com/lobojoel2003/Stumpbook/compare/v1.0.0...HEAD
[1.0.0]: https://github.com/lobojoel2003/Stumpbook/releases/tag/v1.0.0
