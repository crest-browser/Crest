#!/usr/bin/env bash
#MISE description="macOS: bundle the shared desktop forms"
#MISE hide=true
set -euo pipefail
[[ $OSTYPE == darwin* ]] || { echo "build:pages needs macOS and Xcode." >&2; exit 1; }

out="${TARGET_BUILD_DIR:?}/${UNLOCALIZED_RESOURCES_FOLDER_PATH:?}/CrestPages"
cd CrestDesktop/ui
# Xcode sees the directory change when a file moves, but misses edits deeper in the tree.
if [[ -f $out/CrestPages.js && -f $out/CrestPages.css ]] &&
    [[ -z $(find app/src packages/*/src app/vite.config.ts package-lock.json "$0" \
        ../../CrestShared/Resources/{SearchProviderLogos.xcassets,CrestHeraldry.xcassets,Fonts} ../../Config/Version.xcconfig \
        -newer "$out/CrestPages.js" -print -quit) ]]; then
    exit 0
fi
if [[ ! -x node_modules/.bin/vite ]]; then
    npm ci --ignore-scripts --no-audit --no-fund
fi
cd app
../node_modules/.bin/vite build --mode pages --outDir "$out" --emptyOutDir
