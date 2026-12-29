sed -n '1,8p' "$here/steps-url-ios.sh" > fns.sh; . ./fns.sh
echo "--- typing without touching the field"; edit 1; see 2-field; type_ "127.0.0.1:8810/green"; see 3-untouched
echo "--- refused text stays"; type_ "new meeting"; keys 'key code 36'; see 4-refused; echo "--- typing again"; type_ "127.0.0.1:8810/green"; see 5-again; keys 'key code 36'; sleep 1; see 6-saved
edit 7; see 8-reopened; ./pointer click 200 700; sleep 1.5; see 9-tapped-away
