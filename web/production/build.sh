#!/bin/sh
# Run from the project root. Swift.org tools can stay in the ignored build tree.
set -eu
root=$PWD
work=$root/build/production
bin=${SWIFT_BIN:-$work/tools/swiftpkg/swift-6.4.4-RELEASE-osx-package.pkg/Payload/usr/bin}
export PATH="$bin:$PATH"
target=${SWIFT_TARGET:-x86_64-swift-linux-musl}
mkdir -p "$work/linux"
# Reuse the locked local checkouts so deployment never needs GitHub credentials.
if [ ! -f "$work/linux/workspace-state.json" ]; then
  cp -R build/web/checkouts build/web/repositories build/web/workspace-state.json "$work/linux/"
fi
# Stage an isolated package. The iOS-only on-disk calendar cache needs CryptoKit.
# Netlify is stateless. Keep the shared computation sources and package pin intact.
source=$(mktemp -d "$work/source-XXXXXXXX")
mkdir -p "$source/web" "$source/ios/AstralKit"
cp web/Package.swift web/Package.resolved "$source/web/"
ln -s "$root/web/Sources" "$source/web/Sources"
ln -s "$root/ios/AstralKit/Sources" "$source/ios/AstralKit/Sources"
sed 's/dependencies: \[.product(name: "Nirayana", package: "nirayana-public")\],/dependencies: [.product(name: "Nirayana", package: "nirayana-public")], exclude: ["CalendarCache.swift"],/' \
    ios/AstralKit/Package.swift > "$source/ios/AstralKit/Package.swift"
mkdir -p "$source/ios/AstralKit/Tests/AstralEngineTests/Fixtures"
"$bin/swift-build" --package-path "$source/web" --scratch-path "$work/linux" -c release \
  --swift-sdks-path "$work/tools/sdks" --swift-sdk "$target" \
  --only-use-versions-from-resolved-file -Xlinker -s
