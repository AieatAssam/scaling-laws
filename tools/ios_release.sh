#!/bin/bash
# Export a portable Xcode project and compile it for a physical device without signing.
set -euo pipefail
cd "$(dirname "$0")/.."
out="${IOS_OUT:-$PWD/export/ios}"
build="${IOS_BUILD_NUMBER:-1}"
[[ "$build" =~ ^[1-9][0-9]*$ ]] || { echo "Invalid IOS_BUILD_NUMBER" >&2; exit 1; }
mkdir -p "$out"
out=$(cd "$out" && pwd)
project="$out/ScalingLaws.xcodeproj"
if [[ -e "$project" ]]; then
  echo "Use a fresh IOS_OUT directory for each export" >&2
  exit 1
fi
engine="${GODOT:-godot}"
"$engine" --headless --path . --import
"$engine" --headless --path . --export-release iOS "$out/ScalingLaws.zip"
test -s "$out/ScalingLaws.pck"
plist="$out/ScalingLaws/ScalingLaws-Info.plist"
# The engine template adds empty descriptions even when these permissions are unused.
for key in NSCameraUsageDescription NSMicrophoneUsageDescription NSPhotoLibraryUsageDescription; do
  if value=$(plutil -extract "$key" raw "$plist" 2>/dev/null) && [[ -z "$value" ]]; then
    plutil -remove "$key" "$plist"
  fi
done
plutil -lint "$plist" "$out/PrivacyInfo.xcprivacy"
sed -i '' -E "s/CURRENT_PROJECT_VERSION = [0-9]+;/CURRENT_PROJECT_VERSION = $build;/g" "$project/project.pbxproj"
grep -Fq "CURRENT_PROJECT_VERSION = $build;" "$project/project.pbxproj"
derived=$(mktemp -d)
xcodebuild -project "$project" -scheme ScalingLaws -configuration Release \
  -destination 'generic/platform=iOS' -derivedDataPath "$derived" CODE_SIGNING_ALLOWED=NO build
app="$derived/Build/Products/Release-iphoneos/ScalingLaws.app"
test -s "$app/ScalingLaws"
test -s "$app/ScalingLaws.pck"
test -s "$app/PrivacyInfo.xcprivacy"
