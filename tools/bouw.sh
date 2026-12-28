#!/bin/bash
# Bouwt een app-map tot een .ipa voor de iPad mini (armv7, iOS 8).
# Gebruik: bash tools/bouw.sh apps/<id> [uitvoer.ipa]
set -euo pipefail
R="$(cd "$(dirname "$0")/.." && pwd)"; T="${IOS_TOOLS:-$HOME/ios-tools}"
A="$(cd "$1" && pwd)"; UIT="${2:-$R/bouw/$(basename "$A").ipa}"
[ -f "$T/klaar-1" ] || { echo "Eerst: bash tools/gereedschap.sh"; exit 1; }
W="$(mktemp -d)"; trap 'rm -rf "$W"' EXIT
SDK="$T/iPhoneOS9.3.sdk"; B="$W/Payload/App.app"; mkdir -p "$B" "$W/o" "$(dirname "$UIT")"
python3 "$R/tools/pakket.py" "$A" "$B" "$W"

DOEL=(-target armv7-apple-ios8.0 -isysroot "$SDK")
VLAG=("${DOEL[@]}" -Os -I"$R/lib" -I"$A/src" -I"$T/mbedtls/include" -DMBEDTLS_USER_CONFIG_FILE="\"$R/lib/mbedtls_config.h\""
  -Wall -Wno-deprecated-declarations -Wno-nullability-completeness -Wno-unused-variable -Wno-unused-function
  -Werror=unguarded-availability -Werror=unguarded-availability-new -Werror=objc-method-access
  -Werror=implicit-function-declaration -Werror=incompatible-pointer-types -fno-caret-diagnostics)
i=0; OBJ=(); PIDS=(); CPP=()
while IFS= read -r -d '' f; do
  i=$((i+1)); o="$W/o/$i.o"; OBJ+=("$o"); X=()
  case "$f" in *.m) X=(-fobjc-arc);; *.mm) X=(-fobjc-arc -std=c++11); CPP=(-lc++);; *.cpp) X=(-std=c++11); CPP=(-lc++);; esac
  clang "${VLAG[@]}" "${X[@]}" -c "$f" -o "$o" & PIDS+=($!)
done < <(find "$A/src" "$R/lib" -type f \( -name '*.m' -o -name '*.mm' -o -name '*.c' -o -name '*.cpp' \) -print0)
FOUT=0; for p in "${PIDS[@]}"; do wait "$p" || FOUT=1; done
[ $FOUT = 0 ] || { echo "BOUWFOUT: compileren mislukt, zie hierboven"; exit 1; }

FW=()
while read -r f; do [ -d "$SDK/System/Library/Frameworks/$f.framework" ] && FW+=(-framework "$f"); done < <(
  { echo UIKit; echo Foundation; echo CoreGraphics; echo QuartzCore; echo CoreFoundation
    grep -rhoE '^[[:space:]]*#(import|include)[[:space:]]*<[A-Za-z0-9]+/' "$A/src" "$R/lib" | sed -E 's/.*<(.*)\//\1/'; } | sort -u)
mapfile -t ZOEK < "$T/zoek-op-toestel.txt"
clang "${DOEL[@]}" -B"$T/bin" -mlinker-version=253.9 -Wl,-dead_strip -Wl,-S -Wl,-x "${ZOEK[@]}" "${FW[@]}" "${CPP[@]}" -lobjc -lsqlite3 -lz \
  "${OBJ[@]}" "$T/libmbedtls.a" -o "$B/App" > "$W/link.log" 2>&1 || { grep -v '^ld: warning' "$W/link.log"; echo "BOUWFOUT: linken mislukt"; exit 1; }
chmod 755 "$B/App"
"$T/bin/ldid" -Hsha1 -S"$W/rechten.plist" "$B"
rm -f "$UIT"; ( cd "$W" && zip -qr -X "$W/uit.ipa" Payload ); mv "$W/uit.ipa" "$UIT"
echo "GELUKT: $UIT ($(du -h "$UIT" | cut -f1))"
