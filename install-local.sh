#!/usr/bin/env bash
# Build AeroSpace from the current checkout and replace the local installation.
# The previous installation is kept in .install-backup/ for rollback.
cd "$(dirname "$0")"
source ./script/setup.sh

rebuild=1
codesign_identity="aerospace-codesign-certificate"
while test $# -gt 0; do
    case $1 in
        --dont-rebuild) rebuild=0; shift ;;
        --codesign-identity) codesign_identity="$2"; shift 2 ;;
        *) echo "Unknown option $1" > /dev/stderr; exit 1 ;;
    esac
done

app_dst=/Applications/AeroSpace.app
cli_dst="$(brew --prefix)/bin/aerospace"

#############
### BUILD ###
#############

if test $rebuild == 1; then
    if ! swiftly list &> /dev/null; then
        {
            echo "ERROR: swiftly is not initialized. Run:"
            echo "    swiftly init --no-modify-profile --skip-install"
            echo "    swiftly install $(cat .swift-version)"
        } > /dev/stderr
        exit 1
    fi

    source ./versions.sh
    export SWIFTPM_MACOS_MIN_DEPLOYMENT_TARGET=$MACOS_MIN_DEPLOYMENT_TARGET

    ./generate.sh

    build_info_file="$PWD/.build-info.txt"
    printf '%s\n%s\n%s\n' "0.0.0-SNAPSHOT" "$(git rev-parse HEAD)" "$(git rev-parse --short HEAD)" > "$build_info_file"

    rm -rf .release && mkdir .release

    echo "Building CLI (log: .release/build-cli.log)"
    ./script/build-release-cli.sh \
        --build-info-file "$build_info_file" \
        --codesign-identity "$codesign_identity" > .release/build-cli.log 2>&1 \
        || { tail -30 .release/build-cli.log; exit 1; }

    echo "Building app (log: .release/build-app.log)"
    ./script/build-release-app.sh \
        --build-info-file "$build_info_file" \
        --codesign-identity "$codesign_identity" > .release/build-app.log 2>&1 \
        || { tail -30 .release/build-app.log; exit 1; }

    ./script/validate-release-binaries.sh
fi

if ! test -d .release/AeroSpace.app || ! test -f .release/aerospace; then
    echo "ERROR: .release/ has no build. Run without --dont-rebuild" > /dev/stderr
    exit 1
fi

###############
### INSTALL ###
###############

is_running() { pgrep -f "$app_dst/Contents/MacOS/AeroSpace" > /dev/null; }

was_running=0
if is_running; then
    was_running=1
    echo "Quitting running AeroSpace"
    osascript -e 'quit app "AeroSpace"' || true
    for _ in $(seq 1 20); do is_running || break; sleep 0.5; done
    if is_running; then echo "ERROR: AeroSpace didn't quit" > /dev/stderr; exit 1; fi
fi

# Keep exactly one previous installation for rollback
rm -rf .install-backup && mkdir .install-backup
if test -d "$app_dst"; then mv "$app_dst" .install-backup/; fi
if test -f "$cli_dst"; then cp "$cli_dst" .install-backup/; fi

cp -R .release/AeroSpace.app "$app_dst"
mkdir -p "$(dirname "$cli_dst")"
cp .release/aerospace "$cli_dst"
xattr -dr com.apple.quarantine "$app_dst" 2> /dev/null || true
xattr -d com.apple.quarantine "$cli_dst" 2> /dev/null || true

echo "Installed $app_dst and $cli_dst (previous version saved in .install-backup/)"

if test $was_running == 1; then
    open -a "$app_dst"
    for _ in $(seq 1 20); do is_running || { sleep 0.5; continue; }; break; done
    sleep 1
    "$cli_dst" --version || true
fi
