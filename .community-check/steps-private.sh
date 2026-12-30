# The private Start Page's notice on iPhone and iPad.
sed -n '1,8p' "$here/steps-url-ios.sh" > fns.sh; . ./fns.sh
swiftc -O -o ocr "$here/ocr.swift"
shot() { sleep 1; xcrun simctl io "$id" screenshot "out/$kind-$1.png" >/dev/null 2>&1; echo "SAY $kind $1: $(./ocr "out/$kind-$1.png" | cut -d'(' -f1 | grep -iE "private|memory|session|cookies|passwords" | tr '\n' '|')"; }
shot a-start; keys 'keystroke "n" using {command down, shift down}'; sleep 5; shot b-private
