xcodebuild -version | tr "\n" " "; xcrun --sdk iphonesimulator --show-sdk-version; ./pointer windows | grep Simul | head -4; screencapture -x "out/$kind-screen.png"
xcrun simctl terminate "$id" "$bundle"; mkdir -p Focus.app
sdk=$(xcrun --sdk iphonesimulator --show-sdk-path); xcrun swiftc -parse-as-library -sdk "$sdk" -target arm64-apple-ios26.1-simulator -o Focus.app/Focus "$here/focus-app.swift" 2>&1 | grep -E "error" ; ls -la Focus.app
cat > Focus.app/Info.plist <<P
<?xml version="1.0" encoding="UTF-8"?><plist version="1.0"><dict><key>CFBundleIdentifier</key><string>test.focus</string><key>CFBundleExecutable</key><string>Focus</string><key>CFBundleName</key><string>Focus</string><key>CFBundlePackageType</key><string>APPL</string><key>CFBundleVersion</key><string>1</string><key>CFBundleShortVersionString</key><string>1</string><key>MinimumOSVersion</key><string>26.1</string><key>UIDeviceFamily</key><array><integer>1</integer><integer>2</integer></array><key>UILaunchScreen</key><dict/><key>LSRequiresIPhoneOS</key><true/></dict></plist>
P
codesign -s - -f Focus.app; xcrun simctl install "$id" Focus.app
keys() { osascript -e 'tell application "Simulator" to activate' -e 'delay 0.3' -e "tell application \"System Events\" to tell process \"Simulator\" to $1" 2>&1; sleep 0.7; }
[ -x ocr ] || swiftc -O -o ocr "$here/ocr.swift"
if [ $kind = iPhone ]; then W=402; H=874; pt() { echo $((759+$1)) $((138+$2)); }; else W=820; H=1180; pt() { python3 -c "print(815+$1*.7627, 151+$2*.7627)"; }; fi
tap() { for t in 1 2 3 4 5; do xcrun simctl io "$id" screenshot now.png >/dev/null 2>&1; f=$(./ocr now.png "$1"); [ -n "$f" ] && { ./pointer click $(pt $(echo $f | awk -v w=$W -v h=$H '{printf "%d %d", $1*w, $2*h}')); return; }; sleep 0.6; done; echo "MISSING $1"; }
for v in X s smgrlde; do echo "=== $kind $v"
  SIMCTL_CHILD_VARIANT=$v xcrun simctl launch "$id" test.focus >/dev/null; sleep 4; ./ax "$sim" state >/dev/null
  p=$(./ax "$sim" find Row | head -1); ./pointer press $p 1100; sleep 1.5; [ $v = P ] || { tap Edit; sleep 1; }; tap Open; sleep 3.5; keys 'keystroke "zz"'
  xcrun simctl io "$id" screenshot "out/$kind-focus-$v.png" >/dev/null 2>&1; sleep 0.5; f=$(xcrun simctl get_app_container "$id" test.focus data)/Documents/log.txt; sed 's/^/SAY /' "$f"; rm -f "$f"; xcrun simctl terminate "$id" test.focus; sleep 1; done
echo "=== $kind plain button A"; SIMCTL_CHILD_VARIANT=A xcrun simctl launch "$id" test.focus >/dev/null; sleep 4; click Plain; keys 'keystroke "zz"'; sed 's/^/SAY /' "$f"; rm -f "$f"; xcrun simctl terminate "$id" test.focus
