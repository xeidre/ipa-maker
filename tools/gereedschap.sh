#!/bin/bash
# Zet het bouwgereedschap klaar in $IOS_TOOLS: SDK, linker, ldid en mbedTLS.
# Alles wordt uit de broncode gebouwd, op vaste versies.
set -euo pipefail
T="${IOS_TOOLS:-$HOME/ios-tools}"
# Bibliotheken die ook nodig zijn als het gereedschap uit de cache komt
if ! pkg-config --exists libplist-2.0 libcrypto uuid || ! command -v rsvg-convert > /dev/null; then
  S=""; [ "$(id -u)" = 0 ] || S=sudo
  $S apt-get update -qq || true
  $S apt-get install -y -qq libplist-dev libssl-dev uuid-dev pkg-config librsvg2-bin zip clang llvm > /dev/null
fi
[ -f "$T/klaar-1" ] && { echo "Gereedschap staat al klaar in $T"; exit 0; }
mkdir -p "$T/bin"; W="$(mktemp -d)"; trap 'rm -rf "$W"' EXIT
haal() { # url commit map
  git init -q "$3"; git -C "$3" remote add origin "$1"
}
echo "== iOS 9.3 SDK (draait vanaf iOS 8)"
haal https://github.com/theos/sdks 0 "$W/sdks"
git -C "$W/sdks" sparse-checkout set iPhoneOS9.3.sdk
git -C "$W/sdks" fetch -q --depth 1 --filter=blob:none origin 4e758fde09452752d94494591eba65624e4aa56e
git -C "$W/sdks" checkout -q FETCH_HEAD
rm -rf "$T/iPhoneOS9.3.sdk"; mv "$W/sdks/iPhoneOS9.3.sdk" "$T/"
python3 "$(dirname "$0")/patch_sdk.py" "$T/iPhoneOS9.3.sdk"

echo "== linker (ld64)"
haal https://github.com/tpoechtrager/cctools-port 0 "$W/cctools"
git -C "$W/cctools" fetch -q --depth 1 origin 939b14d3fef0f8ff0b0d28e1db0ccad308e3d745
git -C "$W/cctools" checkout -q FETCH_HEAD
( cd "$W/cctools/cctools" && ./configure --target=arm-apple-darwin11 --prefix="$W/inst" CC=clang CXX=clang++ \
  && make -j"$(nproc)" -C ld64 ) > "$W/ld.log" 2>&1 || { tail -40 "$W/ld.log"; exit 1; }
install -m755 "$(find "$W/cctools/cctools/ld64" -type f -name ld -perm -u+x | head -1)" "$T/bin/ld"

echo "== ldid (ondertekenen)"
haal https://github.com/ProcursusTeam/ldid 0 "$W/ldid"
git -C "$W/ldid" fetch -q --depth 1 origin 18255c55405ab1702d8677bf42018eadc76e0b87
git -C "$W/ldid" checkout -q FETCH_HEAD
make -C "$W/ldid" CXX=clang++ > "$W/ldid.log" 2>&1 || { tail -30 "$W/ldid.log"; exit 1; }
install -m755 "$W/ldid/ldid" "$T/bin/ldid"

echo "== mbedTLS (moderne https voor iOS 8)"
haal https://github.com/Mbed-TLS/mbedtls 0 "$W/mbedtls"
git -C "$W/mbedtls" fetch -q --depth 1 origin 068ff080b369adfac81509f9b57b2afabaf82dc5
git -C "$W/mbedtls" checkout -q FETCH_HEAD
rm -rf "$T/mbedtls"; mkdir -p "$T/mbedtls" "$W/obj"; cp -r "$W/mbedtls/include" "$T/mbedtls/"
LIB="$(cd "$(dirname "$0")/../lib" && pwd)"
ls "$W"/mbedtls/library/*.c | xargs -P "$(nproc)" -I{} sh -c 'clang -target armv7-apple-ios8.0 -isysroot "$1" -marm -fomit-frame-pointer -O2 -w \
  -DMBEDTLS_USER_CONFIG_FILE="\"$2/mbedtls_config.h\"" -I"$3/include" -I"$3/library" -c "$4" -o "$5/$(basename "$4" .c).o"' _ \
  "$T/iPhoneOS9.3.sdk" "$LIB" "$W/mbedtls" {} "$W/obj"
rm -f "$T/libmbedtls.a"; AR="$(command -v llvm-ar || ls /usr/bin/llvm-ar-* | tail -1)"
"$AR" --format=darwin rcs "$T/libmbedtls.a" "$W"/obj/*.o
touch "$T/klaar-1"; echo "Klaar: $T"
