#!/usr/bin/env bash
# Xcode Cloud runs this after cloning, before it resolves Swift packages and
# builds (it finds ci_scripts/ next to ZenMobile.xcodeproj). It prepares what
# the iOS app links but the repository doesn't hold, the same way the GitHub
# workflow's iOS job does:
#   - NSS, built for iOS devices with application-services' scripts;
#   - the Rust core, as ZenCoreRust.xcframework (device slice);
#   - the Swift bindings UniFFI generates from it.
# It also trusts Skip's build plugin and macros, which Xcode Cloud otherwise
# refuses to run, and takes the app's versions from the release: the tag
# (v1.2.3 → 1.2.3) and Xcode Cloud's build number.
#
# Archives only need devices, so no simulator slices are built. See
# docs/RELEASING.md for the workflow this serves.
set -euo pipefail

ROOT="${CI_PRIMARY_REPOSITORY_PATH:-$(cd "$(dirname "$0")/../../.." && pwd)}"
cd "$ROOT"

echo "Trusting Swift package plugins and macros (Skip)"
defaults write com.apple.dt.Xcode IDESkipPackagePluginFingerprintValidatation -bool YES
defaults write com.apple.dt.Xcode IDESkipMacroFingerprintValidation -bool YES

echo "Versions"
if [[ -n "${CI_TAG:-}" ]]; then
  version="${CI_TAG#v}"
  if [[ "$version" =~ ^[0-9]+(\.[0-9]+){0,2}$ ]]; then
    sed -i '' "s/^MARKETING_VERSION = .*/MARKETING_VERSION = $version/" app/Skip.env
  else
    echo "warning: tag $CI_TAG isn't a version like v1.2.3; keeping MARKETING_VERSION from Skip.env"
  fi
fi
if [[ -n "${CI_BUILD_NUMBER:-}" ]]; then
  sed -i '' "s/^CURRENT_PROJECT_VERSION = .*/CURRENT_PROJECT_VERSION = $CI_BUILD_NUMBER/" app/Skip.env
fi
grep -E '^(MARKETING_VERSION|CURRENT_PROJECT_VERSION) =' app/Skip.env

echo "Rust"
if ! command -v rustup > /dev/null; then
  curl --proto '=https' --tlsv1.2 -sSf https://sh.rustup.rs | sh -s -- -y --profile minimal --default-toolchain stable
fi
# shellcheck source=/dev/null
. "$HOME/.cargo/env"
rustup target add aarch64-apple-ios

echo "NSS build tools"
command -v ninja > /dev/null || brew install ninja
python3 -m venv "$TMPDIR/gyp"
"$TMPDIR/gyp/bin/pip" install -q gyp-next
export PATH="$TMPDIR/gyp/bin:$PATH"

echo "NSS for iOS devices"
NSS_IOS_ARCHS=arm64 scripts/build-nss.sh ios

echo "Rust core"
scripts/build-core-apple.sh ios

echo "Swift bindings"
scripts/generate-swift-bindings.sh core/target/aarch64-apple-ios/release/libzen_core.a
