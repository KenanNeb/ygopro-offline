#!/bin/sh
# Prepares the iPhone app: copies the web build (dist/) into ios/web and writes the Xcode
# project with XcodeGen. Run after `npm run build` (and core/build.sh for the rules engine).
set -e
cd "$(dirname "$0")/.."
test -f dist/index.html || { echo "dist/ is missing: run npm run build first"; exit 1; }
rm -rf ios/web
cp -R dist ios/web
# The service worker only works on web servers, not inside the app.
rm -f ios/web/sw.js
command -v xcodegen >/dev/null 2>&1 || { echo "XcodeGen is missing: brew install xcodegen"; exit 1; }
(cd ios && xcodegen generate)
echo "Open ios/YGOProXR.xcodeproj in Xcode"
