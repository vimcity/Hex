#!/bin/zsh
set -euo pipefail

repo_root=${0:A:h:h}
derived_data="$repo_root/.build/DerivedData"
destination="/Applications/Hex.app"
log_file="/private/tmp/hex-cleanup-install-build.log"

if pgrep -f "$destination/Contents/MacOS/" >/dev/null; then
  printf 'Quit Hex before updating it.\n' >&2
  exit 1
fi
if [[ -e "$destination" ]]; then
  installed_id=$(/usr/libexec/PlistBuddy -c 'Print :CFBundleIdentifier' "$destination/Contents/Info.plist")
  if [[ "$installed_id" != "com.vimcity.Hex.cleanup" ]]; then
    printf 'Refusing to replace an app with a different identity.\n' >&2
    exit 1
  fi
fi

cd "$repo_root"
printf 'Building Hex. Log: %s\n' "$log_file"
if ! xcodebuild -project Hex.xcodeproj -scheme Hex -configuration Release \
  -derivedDataPath "$derived_data" -skipMacroValidation -skipPackagePluginValidation \
  CODE_SIGN_IDENTITY="-" CODE_SIGNING_ALLOWED=YES DEVELOPMENT_TEAM="" build >"$log_file" 2>&1; then
  tail -40 "$log_file" >&2
  exit 1
fi

mkdir -p /Applications
if [[ -e "$destination" ]]; then
  backup="$repo_root/.build/previous-installs/Hex-$(date +%Y%m%d-%H%M%S).app"
  if [[ -e "$backup" ]]; then
    printf 'Backup already exists: %s\n' "$backup" >&2
    exit 1
  fi
  mkdir -p "${backup:h}"
  mv "$destination" "$backup"
  printf 'Previous test app preserved at %s\n' "$backup"
fi
cp -R "$derived_data/Build/Products/Release/Hex.app" "$destination"
plist="$destination/Contents/Info.plist"
/usr/libexec/PlistBuddy -c 'Set :CFBundleIdentifier com.vimcity.Hex.cleanup' "$plist"
/usr/libexec/PlistBuddy -c 'Set :CFBundleName Hex' "$plist"
if /usr/libexec/PlistBuddy -c 'Print :CFBundleDisplayName' "$plist" >/dev/null 2>&1; then
  /usr/libexec/PlistBuddy -c 'Set :CFBundleDisplayName Hex' "$plist"
else
  /usr/libexec/PlistBuddy -c 'Add :CFBundleDisplayName string Hex' "$plist"
fi
for key in SUFeedURL SUPublicEDKey SUEnableInstallerLauncherService; do
  /usr/libexec/PlistBuddy -c "Delete :$key" "$plist" >/dev/null 2>&1 || true
done
codesign --force --deep --sign - --preserve-metadata=entitlements "$destination"
codesign --verify --deep --strict "$destination"
printf 'Installed %s (not launched). Quit other Hex copies before opening it.\n' "$destination"
