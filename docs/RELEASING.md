# Releasing the iOS app: Xcode Cloud → TestFlight

Publishing a GitHub release makes Xcode Cloud archive the iOS app and send the build to
TestFlight. The repository holds the build preparation; the workflow itself lives in
App Store Connect, and you set it up once from Xcode.

## What the repository does

- **`app/Darwin/ci_scripts/ci_post_clone.sh`.** Xcode Cloud runs it after cloning. It:
  - installs Rust, builds NSS and the Rust core for iOS devices, and generates the
    Swift bindings, as the GitHub workflow does;
  - trusts Skip's build plugin and macros;
  - takes the version from the release tag (`v1.2.3` → 1.2.3) and the build number from
    Xcode Cloud.
- **Signing.** Simulator builds need none. Device builds use `DEVELOPMENT_TEAM` from
  `app/Skip.env`, with automatic signing, for the app and its AutoFill extension.
- **GitHub CI.** Every push archives an unsigned device build, so a build that would
  fail in Xcode Cloud fails there first.

## One-time setup

You need a paid Apple Developer Program membership and a Mac with Xcode.

1. **Team ID.** Find yours at developer.apple.com → Account → Membership details. In
   `app/Skip.env`, replace `// DEVELOPMENT_TEAM = ABCDE12345` with
   `DEVELOPMENT_TEAM = <your team ID>`, then commit and push.

2. **App IDs and capabilities.**
   - Open `app/Darwin/ZenMobile.xcodeproj`. For each of the targets **ZenMobile App**
     and **ZenMobileCredentials**, open Signing & Capabilities and check that the team
     is yours and "Automatically manage signing" is on.
   - Xcode then registers the two bundle IDs (`io.github.asyrique.zenmobile` and
     `io.github.asyrique.zenmobile.credentials`) and their capabilities: the App Group
     `group.io.github.asyrique.zenmobile`, Keychain Sharing and AutoFill Credential
     Provider. Fix anything it flags in red.
   - If Xcode changed the project file, commit it.

3. **App record.** In App Store Connect, go to Apps → + → New App: iOS, any name, bundle
   ID `io.github.asyrique.zenmobile`, any SKU.

4. **TestFlight group.** In the app's TestFlight tab, add an internal testing group and
   add yourself.

5. **Xcode Cloud workflow.**
   - In Xcode, choose Integrate → Create Workflow… and pick the **ZenMobile App**
     product.
   - Let Xcode Cloud reach the GitHub repository: it asks you to install its GitHub App
     on `asyrique/zenmobile`.
   - Then edit the workflow:
     - **Name:** Release to TestFlight.
     - **Start conditions:** delete "Branch Changes". Add **Tag Changes**, choose
       custom tags, and set the condition to tags that *begin with* `v`.
     - **Environment:** latest Xcode release, latest macOS.
     - **Actions:** Archive, platform iOS, scheme **ZenMobile App**. Set distribution
       preparation to "TestFlight (Internal Testing Only)", or "TestFlight and App
       Store" if you'll ship it.
     - **Post-actions:** TestFlight Internal Testing, with the group from step 4.
   - Save. You can change the workflow later in App Store Connect → Xcode Cloud.

## Releasing

1. On GitHub, go to Releases → Draft a new release. Create a tag like `v0.1.0`, then
   publish. A draft release has no tag yet, so it starts nothing.
2. Xcode Cloud starts on the new tag. The first build takes the longest, about 45–60
   minutes, because NSS and the Rust core are compiled from scratch.
3. When the build finishes and App Store Connect has processed it, it appears in the
   TestFlight app on your iPhone.

Each release needs a higher version or build number than the last. The build number
always rises, because it's Xcode Cloud's.

## Notes

- **Compute hours.** The Developer Program includes 25 Xcode Cloud compute hours a
  month, roughly 25–30 releases.
- **Export compliance.** `Info.plist` sets `ITSAppUsesNonExemptEncryption` to false. The
  app uses only standard encryption (HTTPS, and NSS for Firefox Sync), as browsers
  generally declare. Confirm this fits your situation before shipping to the App Store.
- **The iOS AutoFill extension.** It needs the App Group and Keychain group from step 2
  to read the saved passwords (ADR 0007).
