#!/bin/bash
# Adds what `import MediaSFUMediasoupClient` needs (Headers and Modules) to a built XCFramework.
# The compiled code is not touched. It stops when the XCFramework lacks anything the module promises.
# Needs Frameworks/WebRTC.xcframework. Usage: scripts/add_module_description.sh <MediaSFUMediasoupClient.xcframework>
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
XC="$(cd "$1" && pwd)"
NAME=MediaSFUMediasoupClient
WORK="$(mktemp -d)"
trap 'rm -rf "$WORK"' EXIT

# One framework: its own C header is part of the module, so the separate C module is not imported.
cp -R "$ROOT/Sources/$NAME" "$WORK/src"
find "$WORK/src" -name '*.swift' -exec sed -i '' '/^import CLibmediasoupclient$/d' {} +

add() { # sdk, target, slice, arch, interface name
  local framework="$XC/$3/$NAME.framework" out="$WORK/$5"
  mkdir -p "$framework/Headers" "$framework/Modules/$NAME.swiftmodule"
  cp "$ROOT/Sources/CLibmediasoupclient/include/mediasoupclient_wrapper.h" "$framework/Headers/"
  printf 'framework module %s {\n  header "mediasoupclient_wrapper.h"\n  export *\n}\n' "$NAME" > "$framework/Modules/module.modulemap"
  find "$WORK/src" -name '*.swift' -print0 | sort -z | xargs -0 xcrun -sdk "$1" swiftc -swift-version 5 -O -whole-module-optimization \
    -parse-as-library -module-name "$NAME" -target "$2" -sdk "$(xcrun -sdk "$1" --show-sdk-path)" \
    -enable-library-evolution -import-underlying-module \
    -DMSC_HAVE_WEBRTC_BINARY -DMSC_HAVE_LIBMEDIASOUPCLIENT_BINARY -DMSC_HAVE_REAL_LIBMEDIASOUPCLIENT_BINDING \
    -F "$XC/$3" -F "$ROOT/Frameworks/WebRTC.xcframework/$3" \
    -emit-module -emit-module-path "$out.swiftmodule" -emit-module-interface-path "$out.swiftinterface" -c -o "$out.o"
  nm -gUm "$out.o" | grep -v 'private external' | awk '{print $NF}' | sort -u > "$out.promised"
  nm -gU -arch "$4" "$framework/$NAME" | awk '{print $3}' | sort -u > "$out.present"
  local missing
  missing="$(comm -23 "$out.promised" "$out.present")"
  if [ -n "$missing" ]; then
    echo "$5: the XCFramework was built from other sources, or without BUILD_LIBRARY_FOR_DISTRIBUTION=YES. Missing:" >&2
    echo "$missing" | head >&2
    exit 1
  fi
  cp "$out.swiftinterface" "$framework/Modules/$NAME.swiftmodule/$5.swiftinterface"
  echo "$5: $(wc -l < "$out.promised" | tr -d ' ') public symbols, all present"
}

SIM=ios-arm64_x86_64-simulator
add iphoneos arm64-apple-ios15.0 ios-arm64 arm64 arm64-apple-ios
add iphonesimulator arm64-apple-ios15.0-simulator "$SIM" arm64 arm64-apple-ios-simulator
add iphonesimulator x86_64-apple-ios15.0-simulator "$SIM" x86_64 x86_64-apple-ios-simulator
codesign -f -s - "$XC/$SIM/$NAME.framework"
