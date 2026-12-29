launch ext; state start; shot start
page "https://chromewebstore.google.com/detail/ublock-origin-lite/ddkjiahejlhfcafbddmgiahcphecmpfh" 12; shot store
click "Site Controls"; sleep 2; state controls; shot controls; click "Install Extension…"; sleep 4; state ask; shot ask
click "Install"; sleep 4; click "Add Extension"; sleep 12; state installed; shot installed
page "https://example.com/"; click "Site Controls"; sleep 2; state tiles; ./ax "$pid" dump | grep -iE "ublock|extension" | head; shot tiles
rclick "uBlock Origin Lite"; menu a; shot menu
