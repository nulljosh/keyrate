#!/bin/sh
# Build, sign and notarize the Mac app, then attach Keyrate-X.Y.Z.dmg to its GitHub release.
# Runs on Joshua's Mac, where the Developer ID certificate is: sh scripts/dmg.sh v2.6.0
# Once first: xcrun notarytool store-credentials keyrate
set -e
cd "$(dirname "$0")/.."
tag=$1
[ -n "$tag" ] || { echo "usage: sh scripts/dmg.sh vX.Y.Z"; exit 1; }
[ "$(git rev-parse HEAD)" = "$(git rev-parse --verify "$tag^{commit}")" ] || { echo "check out $tag first"; exit 1; }
[ -z "$(git status --porcelain --untracked-files=no)" ] || { echo "commit or stash your changes first"; exit 1; }
gh release view "$tag" >/dev/null

work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
dmg="$work/Keyrate-${tag#v}.dmg"

echo "== build"
(cd apple && xcodegen generate -q && xcodebuild archive -quiet -scheme Keyrate -configuration Release -destination 'generic/platform=macOS' -derivedDataPath "$work/dd" -archivePath "$work/Keyrate.xcarchive" -allowProvisioningUpdates)
# ExportOptions-mac.plist is for the App Store; a download needs Developer ID instead
cp apple/ExportOptions-mac.plist "$work/export.plist"
plutil -replace method -string developer-id "$work/export.plist"
plutil -remove uploadSymbols "$work/export.plist"
xcodebuild -exportArchive -quiet -archivePath "$work/Keyrate.xcarchive" -exportOptionsPlist "$work/export.plist" -exportPath "$work/export" -allowProvisioningUpdates

echo "== dmg"
mkdir "$work/disk"
ditto "$work/export/Keyrate.app" "$work/disk/Keyrate.app"
ln -s /Applications "$work/disk/Applications"
hdiutil create -quiet -volname Keyrate -srcfolder "$work/disk" -format UDZO "$dmg"
codesign --sign "Developer ID Application" --timestamp "$dmg"

echo "== notarize"
xcrun notarytool submit "$dmg" --keychain-profile keyrate --wait
xcrun stapler staple "$dmg" # fails if Apple said no, so nothing unnotarized is attached
spctl --assess --type open --context context:primary-signature "$dmg"

echo "== attach"
gh release upload "$tag" "$dmg" --clobber
