# Releasing Stumpbook

## Version numbers

`pubspec.yaml` holds the only version number:

```yaml
version: 1.4.2+7
```

- `1.4.2` is the **version name**, following [Semantic Versioning](https://semver.org):
  bump MAJOR for changes that break backups or data, MINOR for features, PATCH for fixes.
  A pre-release looks like `1.5.0-beta.1`.
- `7` is the **build number**: Android's `versionCode` and iOS's `CFBundleVersion`.
  It must go up by at least one with every release, including pre-releases, or
  phones refuse the update.

Tags are the version name with a `v`: `v1.4.2`.

## Cutting a release

1. Bump the version. This raises the build number by one and moves the
   `[Unreleased]` changelog notes under a new heading dated today:

   ```bash
   dart run tool/bump_version.dart minor
   ```

   Use `major`, `minor`, `patch`, or an exact version such as `1.5.0-beta.1`.

2. Review `CHANGELOG.md`, then commit:

   ```bash
   git commit -am "Release v1.5.0"
   ```

3. Tag and push:

   ```bash
   git tag -a v1.5.0 -m "Stumpbook 1.5.0"
   ```

   ```bash
   git push origin main --follow-tags
   ```

The [release workflow](.github/workflows/release.yml) then:

- checks that the tag matches `pubspec.yaml` and that `CHANGELOG.md` has a section
  for the version;
- runs formatting, analysis and the test suite;
- builds Android APKs (arm64-v8a, armeabi-v7a, x86_64 and universal), an Android
  App Bundle, and an unsigned iOS `.ipa`;
- publishes a GitHub release with the changelog section as notes, the files, and
  `SHA256SUMS.txt`. Versions with a hyphen are marked as pre-releases.

To rebuild an existing tag, run the workflow by hand from the Actions tab and
enter the tag; the files on the release are replaced.

## Android signing

Without a release key, the workflow signs with the public debug key committed at
`android/app/debug.keystore`. Every build then has the same signature, so
updates install over older versions. But anyone can sign with that key, so it
protects nothing. Before distributing widely, create your own key and store it
as repository secrets.

1. Create a key once and keep it safe. If it is lost, existing installs cannot be updated.

   ```bash
   keytool -genkeypair -v -keystore stumpbook-release.jks -alias stumpbook -keyalg RSA -keysize 4096 -validity 10000
   ```

2. Add these secrets under **Settings → Secrets and variables → Actions**:

   | Secret | Value |
   |---|---|
   | `ANDROID_KEYSTORE_BASE64` | output of `base64 -w0 stumpbook-release.jks` |
   | `ANDROID_KEYSTORE_PASSWORD` | the keystore password |
   | `ANDROID_KEY_ALIAS` | `stumpbook` |
   | `ANDROID_KEY_PASSWORD` | the key password |

The next release is signed with your key. Android treats it as a different app
from builds signed with the debug key, so testers uninstall the old build once.

For local release builds, create `android/key.properties` (git ignores it):

```properties
storeFile=/absolute/path/to/stumpbook-release.jks
storePassword=…
keyAlias=stumpbook
keyPassword=…
```

## iOS

The release includes an unsigned `.ipa` for sideloading tools. To distribute through
TestFlight or the App Store, open `ios/Runner.xcworkspace` in Xcode, set your team
and bundle identifier, and archive.
