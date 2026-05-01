#!/bin/bash
cd "$(dirname "$0")"
source ./script/setup.sh

# setup.sh's swift() tries swiftly, which may be installed but not initialized
swift() { /usr/bin/env swift "$@"; }

rebuild=1
while test $# -gt 0; do
    case $1 in
        --dont-rebuild) rebuild=0; shift ;;
        *) echo "Unknown option $1"; exit 1 ;;
    esac
done

if test $rebuild == 1; then
    ./generate.sh --generate-git-hash

    swift build -c release --arch arm64 --arch x86_64 --product aerospace -Xswiftc -warnings-as-errors

    rm -rf .release && mkdir .release

    xcodebuild-pretty .release/xcodebuild.log clean build \
        -scheme AeroSpace \
        -destination "generic/platform=macOS" \
        -configuration Release \
        -derivedDataPath .xcode-build

    git checkout .

    cp -r .xcode-build/Build/Products/Release/AeroSpace.app .release
    cp -r .build/apple/Products/Release/aerospace .release

    codesign -s aerospace-codesign-certificate .release/aerospace
fi

xattr -d com.apple.quarantine .release/aerospace 2>/dev/null || true
xattr -d com.apple.quarantine .release/AeroSpace.app 2>/dev/null || true

rm -rf /Applications/AeroSpace.app
cp -r .release/AeroSpace.app /Applications/AeroSpace.app

install_bin=$(brew --prefix)/bin
mkdir -p "$install_bin"
cp .release/aerospace "$install_bin/aerospace"

echo "Installed AeroSpace.app to /Applications and aerospace CLI to $install_bin"
