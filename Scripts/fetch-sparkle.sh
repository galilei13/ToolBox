#!/bin/sh
set -eu

version=2.11.0
checksum=34940e60a4f8a0b1c3bcbb8a6ecc15a0708b55d0b667e9a3bfc732df354bb89e
destination="build/dependencies/Sparkle-$version"
[ ! -f "$destination/.verified" ] || exit 0

mkdir -p build/dependencies
stage=$(mktemp -d build/dependencies/staging.XXXXXX)
trap 'rm -rf "$stage"' EXIT

archive="$stage/Sparkle.tar.xz"
curl --fail --silent --show-error --location --proto '=https' --proto-redir '=https' \
    "https://github.com/sparkle-project/Sparkle/releases/download/$version/Sparkle-$version.tar.xz" \
    --output "$archive"
printf '%s  %s\n' "$checksum" "$archive" | shasum -a 256 --check
mkdir "$stage/distribution"
tar -xJf "$archive" -C "$stage/distribution"
test -f "$stage/distribution/Sparkle.framework/Headers/SPUStandardUpdaterController.h"
test -x "$stage/distribution/bin/generate_appcast"
touch "$stage/distribution/.verified"
mv "$stage/distribution" "$destination"
