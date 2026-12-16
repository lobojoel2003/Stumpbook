# Contributing to Stumpbook

Thank you for helping woodland owners get a fair deal. Contributions of every
size are welcome: a scale ticket the app can't read, a cruise file that won't
import, a better price report for your state, or code.

## Reporting a problem

Open an [issue](https://github.com/lobojoel2003/Stumpbook/issues/new/choose) and include:

- what you did, what you expected, and what happened;
- your phone and Android or iOS version, and the Stumpbook version (menu → About);
- for a ticket the app misread, a photo or the text under **Text read from the photo**
  on the ticket screen. Remove names, account numbers and anything else private first.

## Development

1. Install [Flutter 3.50](https://docs.flutter.dev/get-started/install).
2. Fork and clone the repository, then run `flutter pub get`.
3. Make your change on a branch, with tests:
   - forestry math, parsing and checks live in `lib/src/domain/` and are tested in `test/domain/`;
   - database and PDF code in `test/data/`;
   - screens in `test/widget/`, using the fakes in `test/support/harness.dart`.
4. Before you push, run what CI runs:

   ```bash
   dart format lib test tool
   ```

   ```bash
   flutter analyze
   ```

   ```bash
   flutter test
   ```

5. Open a pull request and describe the change. CI must pass.

## Guidelines

- Keep `lib/src/domain/` free of Flutter imports, so the important logic stays easy to test.
- Write for owners, not foresters: plain words, US units, and no jargon without a gloss in the guide.
- Never present an estimate as a fact. Volumes, prices and conversions are labeled as estimates in the app.
- Stumpbook stores nothing off the device. Changes that send data anywhere need a discussion first.
- Add a line to `CHANGELOG.md` under `[Unreleased]` for anything a user would notice.

By contributing you agree that your work is licensed under the GPL-3.0-or-later,
like the rest of the project.

## Code of conduct

Be kind and constructive. Harassment of any kind is not tolerated. Maintainers may
remove comments, commits or contributors that don't follow this.
