#!/bin/sh
# Runs as a build phase. Stops a Release build (Archive) that still has placeholders or test ads in it.
# Usage: check-config.sh <Config.plist> <Info.plist>. CONFIGURATION is set by Xcode.
# ALLOW_TEST_ADS=YES (the TestFlight lane sets it) turns the test-ad and placeholder errors into warnings:
# a TestFlight build may show Google's TEST ads; an App Store build may not.
config="$1"
info="$2"
[ "$CONFIGURATION" = "Release" ] || exit 0
status=0
for file in "$config" "$info"; do
  if [ ! -f "$file" ]; then echo "error: $file not found"; status=1; fi
done
[ $status -eq 0 ] || exit $status
values() { sed -e 's/<!--.*-->//' "$1"; }

# Prints a warning when ALLOW_TEST_ADS=YES, otherwise an error that fails the build.
problem() {
  if [ "$ALLOW_TEST_ADS" = "YES" ]; then
    echo "warning: $1 (allowed for TestFlight because ALLOW_TEST_ADS=YES; not for the App Store)"
  else
    echo "error: $1"; status=1
  fi
}

if values "$config" | grep -q "<string>REPLACE_ME"; then
  problem "Config.plist still has REPLACE_ME values"
fi
if values "$config" | grep -q "com.example"; then
  echo "error: ProductPrefix in Config.plist is still com.example.*"; status=1
fi
force=$(values "$config" | tr -d '\n\t\r ' | grep -c "<key>ForceTestAds</key><true/>")
if [ "$force" != "0" ]; then
  problem "ForceTestAds is on: this build shows Google TEST ads"
fi
if values "$config" | grep -q "3940256099942544"; then
  problem "a Google test ID is in Config.plist"
fi
if values "$info" | grep -q "3940256099942544"; then
  problem "GADApplicationIdentifier is still Google's test app ID"
fi
exit $status
