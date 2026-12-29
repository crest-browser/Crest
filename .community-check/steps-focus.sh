xcrun simctl terminate "$id" "$bundle"; mkdir -p Focus.app
sdk=$(xcrun --sdk iphonesimulator --show-sdk-path); xcrun swiftc -parse-as-library -sdk "$sdk" -target arm64-apple-ios26.1-simulator -o Focus.app/Focus "$here/focus-app.swift" 2>&1 | grep -E "error" ; ls -la Focus.app
cat > Focus.app/Info.plist <<P
<?xml version="1.0" encoding="UTF-8"?><plist version="1.0"><dict><key>CFBundleIdentifier</key><string>test.focus</string><key>CFBundleExecutable</key><string>Focus</string><key>CFBundleName</key><string>Focus</string><key>CFBundlePackageType</key><string>APPL</string><key>CFBundleVersion</key><string>1</string><key>CFBundleShortVersionString</key><string>1</string><key>MinimumOSVersion</key><string>26.1</string><key>UIDeviceFamily</key><array><integer>1</integer><integer>2</integer></array><key>UILaunchScreen</key><dict/><key>LSRequiresIPhoneOS</key><true/></dict></plist>
P
codesign -s - -f Focus.app; xcrun simctl install "$id" Focus.app
keys() { osascript -e 'tell application "Simulator" to activate' -e 'delay 0.3' -e "tell application \"System Events\" to tell process \"Simulator\" to $1" 2>&1; sleep 0.7; }
tap() { for t in 1 2 3 4 5 6; do ./ax "$sim" state >/dev/null; q=$(./ax "$sim" find "$1" | head -1); [ -n "$q" ] && { ./pointer click $q; return; }; sleep 0.7; done; echo "MISSING $1"; }
for v in A K H N T L W D P; do echo "=== $kind $v"
  SIMCTL_CHILD_VARIANT=$v xcrun simctl launch "$id" test.focus >/dev/null; sleep 4; ./ax "$sim" state >/dev/null
  p=$(./ax "$sim" find Row | head -1); ./pointer press $p 1100; sleep 1.5; [ $v = P ] || { tap Edit; sleep 1; }; tap Go; sleep 3.5; keys 'keystroke "zz"'
  xcrun simctl io "$id" screenshot "out/$kind-focus-$v.png" >/dev/null 2>&1; sleep 0.5; f=$(xcrun simctl get_app_container "$id" test.focus data)/Documents/log.txt; sed 's/^/SAY /' "$f"; rm -f "$f"; xcrun simctl terminate "$id" test.focus; sleep 1; done
echo "=== $kind plain button A"; SIMCTL_CHILD_VARIANT=A xcrun simctl launch "$id" test.focus >/dev/null; sleep 4; click Plain; keys 'keystroke "zz"'; sed 's/^/SAY /' "$f"; rm -f "$f"; xcrun simctl terminate "$id" test.focus
