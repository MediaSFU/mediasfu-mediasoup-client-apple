#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PACKAGE_ROOT="$(cd "$SCRIPT_DIR/.." && pwd)"
WORKSPACE_ROOT="$(cd "$PACKAGE_ROOT/.." && pwd)"

DEFAULT_LIBMEDIASOUPCLIENT_SRC_ROOT="$WORKSPACE_ROOT/mediasfu-mediasoup-client-android/mediasoup-client/deps/libmediasoupclient"
DEFAULT_WEBRTC_SOURCE_ROOT="$WORKSPACE_ROOT/.native-src/webrtc-ios-full/src"
LIBMEDIASOUPCLIENT_SRC_ROOT="${LIBMEDIASOUPCLIENT_SRC_ROOT:-$DEFAULT_LIBMEDIASOUPCLIENT_SRC_ROOT}"
FRAMEWORKS_DIR="${FRAMEWORKS_DIR:-$PACKAGE_ROOT/Frameworks}"
BUILD_DIR="${BUILD_DIR:-$PACKAGE_ROOT/.native-build/libmediasoupclient}"
DEPLOYMENT_TARGET="${DEPLOYMENT_TARGET:-15.0}"
MACOS_DEPLOYMENT_TARGET="${MACOS_DEPLOYMENT_TARGET:-13.0}"
INCLUDE_MACOS="${INCLUDE_MACOS:-true}"
BUNDLE_WEBRTC_OBJECTS="${BUNDLE_WEBRTC_OBJECTS:-true}"
BUNDLE_WEBRTC_OBJC_OBJECTS="${BUNDLE_WEBRTC_OBJC_OBJECTS:-false}"
WEBRTC_XCFRAMEWORK="${WEBRTC_XCFRAMEWORK:-$FRAMEWORKS_DIR/WebRTC.xcframework}"
WEBRTC_SOURCE_ROOT="${WEBRTC_SOURCE_ROOT:-$DEFAULT_WEBRTC_SOURCE_ROOT}"
WEBRTC_IOS_BUILD_ROOT="${WEBRTC_IOS_BUILD_ROOT:-$WEBRTC_SOURCE_ROOT/out_mediasfu_ios}"
WEBRTC_IOS_DEVICE_BUILD_DIR="${WEBRTC_IOS_DEVICE_BUILD_DIR:-$WEBRTC_IOS_BUILD_ROOT/device_arm64_libs}"
WEBRTC_IOS_SIM_ARM64_BUILD_DIR="${WEBRTC_IOS_SIM_ARM64_BUILD_DIR:-$WEBRTC_IOS_BUILD_ROOT/simulator_arm64_libs}"
WEBRTC_IOS_SIM_X64_BUILD_DIR="${WEBRTC_IOS_SIM_X64_BUILD_DIR:-$WEBRTC_IOS_BUILD_ROOT/simulator_x64_libs}"
WEBRTC_MACOS_BUILD_DIR="${WEBRTC_MACOS_BUILD_DIR:-$WEBRTC_SOURCE_ROOT/out_mediasfu_macos_arm64}"
WEBRTC_NINJA_BIN="${WEBRTC_NINJA_BIN:-$WEBRTC_SOURCE_ROOT/third_party/ninja/ninja}"
WEBRTC_HEADERS_DIR="${WEBRTC_HEADERS_DIR:-$WEBRTC_SOURCE_ROOT}"
WEBRTC_LIBCXX_CONFIG_DIR="${WEBRTC_LIBCXX_CONFIG_DIR:-$WEBRTC_SOURCE_ROOT/buildtools/third_party/libc++}"
WEBRTC_LIBCXX_INCLUDE_DIR="${WEBRTC_LIBCXX_INCLUDE_DIR:-$WEBRTC_SOURCE_ROOT/third_party/libc++/src/include}"
WEBRTC_LIBCXXABI_INCLUDE_DIR="${WEBRTC_LIBCXXABI_INCLUDE_DIR:-$WEBRTC_SOURCE_ROOT/third_party/libc++abi/src/include}"
WEBRTC_CXX_FLAGS="${WEBRTC_CXX_FLAGS:--nostdinc++ -isystem$WEBRTC_LIBCXX_INCLUDE_DIR -isystem$WEBRTC_LIBCXXABI_INCLUDE_DIR -I$WEBRTC_LIBCXX_CONFIG_DIR -D_LIBCPP_HARDENING_MODE=_LIBCPP_HARDENING_MODE_EXTENSIVE -D_LIBCPP_DISABLE_VISIBILITY_ANNOTATIONS -D_LIBCXXABI_DISABLE_VISIBILITY_ANNOTATIONS -D_LIBCPP_INSTRUMENTED_WITH_ASAN=0}"

DEVICE_BUILD_DIR="$BUILD_DIR/device-arm64"
SIM_BUILD_DIR="$BUILD_DIR/simulator-arm64-x86_64"
MAC_BUILD_DIR="$BUILD_DIR/macos-arm64"
DEVICE_LIB="$DEVICE_BUILD_DIR/libmediasoupclient.a"
SIM_LIB="$SIM_BUILD_DIR/libmediasoupclient.a"
MAC_LIB="$MAC_BUILD_DIR/libmediasoupclient.a"
DEVICE_SDP_LIB="$DEVICE_BUILD_DIR/libsdptransform/libsdptransform.a"
SIM_SDP_LIB="$SIM_BUILD_DIR/libsdptransform/libsdptransform.a"
MAC_SDP_LIB="$MAC_BUILD_DIR/libsdptransform/libsdptransform.a"
COMBINED_BUILD_DIR="$BUILD_DIR/combined"
COMBINED_DEVICE_LIB="$COMBINED_BUILD_DIR/libmediasoupclient-device.a"
COMBINED_SIM_ARM64_LIB="$COMBINED_BUILD_DIR/libmediasoupclient-sim-arm64.a"
COMBINED_SIM_X64_LIB="$COMBINED_BUILD_DIR/libmediasoupclient-sim-x86_64.a"
COMBINED_SIM_LIB="$COMBINED_BUILD_DIR/libmediasoupclient-simulator.a"
COMBINED_MAC_LIB="$COMBINED_BUILD_DIR/libmediasoupclient-macos.a"
OUTPUT_XCFRAMEWORK="$FRAMEWORKS_DIR/libmediasoupclient.xcframework"

if ! command -v cmake >/dev/null 2>&1; then
	echo "error: cmake is required" >&2
	exit 1
fi

if ! command -v xcodebuild >/dev/null 2>&1; then
	echo "error: xcodebuild is required" >&2
	exit 1
fi

if [[ ! -x "$WEBRTC_NINJA_BIN" ]]; then
	WEBRTC_NINJA_BIN="$(command -v ninja || true)"
fi

if [[ ! -d "$LIBMEDIASOUPCLIENT_SRC_ROOT" ]]; then
	echo "error: libmediasoupclient source not found at: $LIBMEDIASOUPCLIENT_SRC_ROOT" >&2
	exit 1
fi

if [[ ! -d "$WEBRTC_XCFRAMEWORK" ]]; then
	echo "error: WebRTC.xcframework not found at: $WEBRTC_XCFRAMEWORK" >&2
	echo "Run scripts/build_webrtc_ios.sh first or set WEBRTC_XCFRAMEWORK." >&2
	exit 1
fi

if [[ ! -d "$WEBRTC_SOURCE_ROOT" ]]; then
	echo "error: WebRTC source root not found at: $WEBRTC_SOURCE_ROOT" >&2
	echo "Set WEBRTC_SOURCE_ROOT to the full WebRTC checkout used to build $WEBRTC_XCFRAMEWORK." >&2
	exit 1
fi

if [[ -z "$WEBRTC_HEADERS_DIR" || ! -d "$WEBRTC_HEADERS_DIR" ]]; then
	echo "error: WEBRTC_HEADERS_DIR is missing or invalid: $WEBRTC_HEADERS_DIR" >&2
	exit 1
fi

if [[ ! -d "$WEBRTC_LIBCXX_CONFIG_DIR" || ! -d "$WEBRTC_LIBCXX_INCLUDE_DIR" || ! -d "$WEBRTC_LIBCXXABI_INCLUDE_DIR" ]]; then
	echo "error: WebRTC libc++ headers are incomplete." >&2
	echo "  config dir: $WEBRTC_LIBCXX_CONFIG_DIR" >&2
	echo "  include dir: $WEBRTC_LIBCXX_INCLUDE_DIR" >&2
	echo "  abi include dir: $WEBRTC_LIBCXXABI_INCLUDE_DIR" >&2
	echo "Set WEBRTC_LIBCXX_CONFIG_DIR, WEBRTC_LIBCXX_INCLUDE_DIR, and WEBRTC_LIBCXXABI_INCLUDE_DIR to the in-tree libc++ locations that match the WebRTC build." >&2
	exit 1
fi

if [[ ! -f "$WEBRTC_HEADERS_DIR/api/peer_connection_interface.h" ]]; then
	echo "error: WEBRTC_HEADERS_DIR must point at the full WebRTC source/include root." >&2
	echo "Missing expected header: $WEBRTC_HEADERS_DIR/api/peer_connection_interface.h" >&2
	exit 1
fi

mkdir -p "$FRAMEWORKS_DIR" "$DEVICE_BUILD_DIR" "$SIM_BUILD_DIR"

rm -rf "$DEVICE_BUILD_DIR" "$SIM_BUILD_DIR"
if [[ "$INCLUDE_MACOS" == "true" ]]; then
	rm -rf "$MAC_BUILD_DIR"
fi

mkdir -p "$FRAMEWORKS_DIR" "$DEVICE_BUILD_DIR" "$SIM_BUILD_DIR"
if [[ "$INCLUDE_MACOS" == "true" ]]; then
	mkdir -p "$MAC_BUILD_DIR"
fi

echo "==> Building libmediasoupclient for Apple platforms"
echo "    source: $LIBMEDIASOUPCLIENT_SRC_ROOT"
echo "    webrtc: $WEBRTC_XCFRAMEWORK"
echo "    webrtc source root: $WEBRTC_SOURCE_ROOT"
echo "    webrtc headers: $WEBRTC_HEADERS_DIR"
echo "    webrtc libc++ config: $WEBRTC_LIBCXX_CONFIG_DIR"
echo "    webrtc libc++ include: $WEBRTC_LIBCXX_INCLUDE_DIR"
echo "    webrtc libc++abi include: $WEBRTC_LIBCXXABI_INCLUDE_DIR"
echo "    frameworks: $FRAMEWORKS_DIR"


ensure_webrtc_native_api_objects() {
	local build_dir="$1"
	local platform_label="$2"
	local required_rel_paths=(
		"api/create_peerconnection_factory/create_peerconnection_factory.o"
		"api/video_codecs/builtin_video_encoder_factory/builtin_video_encoder_factory.o"
		"api/video_codecs/builtin_video_decoder_factory/builtin_video_decoder_factory.o"
	)
	local supplemental_targets=(
		"api:create_peerconnection_factory"
		"api/video_codecs:builtin_video_encoder_factory"
		"api/video_codecs:builtin_video_decoder_factory"
	)
	local rel_path
	local needs_build="false"

	for rel_path in "${required_rel_paths[@]}"; do
		if [[ ! -f "$build_dir/obj/$rel_path" ]]; then
			needs_build="true"
			break
		fi
	done

	if [[ "$needs_build" == "true" ]]; then
		if [[ ! -d "$build_dir" ]]; then
			echo "error: missing WebRTC build directory for $platform_label: $build_dir" >&2
			return 1
		fi
		if [[ -z "$WEBRTC_NINJA_BIN" || ! -x "$WEBRTC_NINJA_BIN" ]]; then
			echo "error: unable to resolve a ninja binary to build supplemental WebRTC targets." >&2
			return 1
		fi

		echo "==> Building supplemental WebRTC targets for $platform_label"
		echo "    build dir: $build_dir"
		"$WEBRTC_NINJA_BIN" -C "$build_dir" "${supplemental_targets[@]}"
	fi

	for rel_path in "${required_rel_paths[@]}"; do
		if [[ ! -f "$build_dir/obj/$rel_path" ]]; then
			echo "error: missing supplemental WebRTC object for $platform_label: $build_dir/obj/$rel_path" >&2
			return 1
		fi
	done
}

extract_thin_static_lib() {
	local input_lib="$1"
	local arch="$2"
	local output_lib="$3"

	if lipo -info "$input_lib" 2>/dev/null | grep -q '^Non-fat file:'; then
		cp "$input_lib" "$output_lib"
	elif lipo "$input_lib" -extract "$arch" -output "$output_lib" >/dev/null 2>&1; then
		:
	else
		echo "error: $input_lib does not contain architecture $arch" >&2
		return 1
	fi
}

combine_platform_archive() {
	local output_lib="$1"
	local mediasoup_lib="$2"
	local sdptransform_lib="$3"
	local webrtc_build_dir="${4:-}"
	local object_list="${5:-}"
	local framework_binary
	local framework_objc_symbols

	if [[ "$BUNDLE_WEBRTC_OBJECTS" == "true" ]]; then
		if [[ -z "$webrtc_build_dir" || -z "$object_list" ]]; then
			echo "error: WebRTC object bundling requires a build directory and object list path." >&2
			return 1
		fi

		if [[ "$BUNDLE_WEBRTC_OBJC_OBJECTS" == "true" ]]; then
			find "$webrtc_build_dir/obj" -name '*.o' | sort > "$object_list"
		else
			framework_binary="$WEBRTC_XCFRAMEWORK/ios-arm64/WebRTC.framework/WebRTC"
			if [[ "$webrtc_build_dir" == *simulator_arm64_libs || "$webrtc_build_dir" == *simulator_x64_libs ]]; then
				framework_binary="$WEBRTC_XCFRAMEWORK/ios-arm64_x86_64-simulator/WebRTC.framework/WebRTC"
			elif [[ "$webrtc_build_dir" == *macos* ]]; then
				framework_binary="$WEBRTC_XCFRAMEWORK/macos-arm64/WebRTC.framework/Versions/A/WebRTC"
			fi

			if [[ ! -f "$framework_binary" ]]; then
				echo "error: expected WebRTC framework binary at $framework_binary" >&2
				return 1
			fi

			framework_objc_symbols="${object_list%.txt}-framework-objc-symbols.txt"
			nm -j "$framework_binary" | grep '^_OBJC_CLASS_\$_' | sort -u > "$framework_objc_symbols" || true

			while IFS= read -r object_file; do
				if nm "$object_file" | awk '$1 != "U" && $NF ~ /^_OBJC_CLASS_\$_/ { print $NF }' | grep -Fxf "$framework_objc_symbols" >/dev/null 2>&1; then
					continue
				fi
				echo "$object_file"
			done < <(find "$webrtc_build_dir/obj" -name '*.o' | sort) > "$object_list"
		fi

		if [[ ! -s "$object_list" ]]; then
			echo "error: no WebRTC object files were found under $webrtc_build_dir/obj" >&2
			return 1
		fi

		libtool -static -o "$output_lib" "$mediasoup_lib" "$sdptransform_lib" -filelist "$object_list"
		return
	fi

	libtool -static -o "$output_lib" "$mediasoup_lib" "$sdptransform_lib"
}

cmake -S "$LIBMEDIASOUPCLIENT_SRC_ROOT" -B "$DEVICE_BUILD_DIR" \
	-G "Unix Makefiles" \
	-DCMAKE_POLICY_VERSION_MINIMUM=3.5 \
	-DCMAKE_SYSTEM_NAME=iOS \
	-DCMAKE_OSX_SYSROOT=iphoneos \
	-DCMAKE_OSX_ARCHITECTURES=arm64 \
	-DCMAKE_OSX_DEPLOYMENT_TARGET="$DEPLOYMENT_TARGET" \
	-DCMAKE_BUILD_TYPE=Release \
	-DCMAKE_CXX_STANDARD=14 \
	-DCMAKE_CXX_FLAGS="$WEBRTC_CXX_FLAGS" \
	-DLIBWEBRTC_INCLUDE_PATH="$WEBRTC_HEADERS_DIR" \
	-DLIBWEBRTC_SKIP_LINK=ON

cmake --build "$DEVICE_BUILD_DIR" --config Release --target mediasoupclient

cmake -S "$LIBMEDIASOUPCLIENT_SRC_ROOT" -B "$SIM_BUILD_DIR" \
	-G "Unix Makefiles" \
	-DCMAKE_POLICY_VERSION_MINIMUM=3.5 \
	-DCMAKE_SYSTEM_NAME=iOS \
	-DCMAKE_OSX_SYSROOT=iphonesimulator \
	-DCMAKE_OSX_ARCHITECTURES="arm64;x86_64" \
	-DCMAKE_OSX_DEPLOYMENT_TARGET="$DEPLOYMENT_TARGET" \
	-DCMAKE_BUILD_TYPE=Release \
	-DCMAKE_CXX_STANDARD=14 \
	-DCMAKE_CXX_FLAGS="$WEBRTC_CXX_FLAGS" \
	-DLIBWEBRTC_INCLUDE_PATH="$WEBRTC_HEADERS_DIR" \
	-DLIBWEBRTC_SKIP_LINK=ON

cmake --build "$SIM_BUILD_DIR" --config Release --target mediasoupclient

if [[ "$INCLUDE_MACOS" == "true" ]]; then
	cmake -S "$LIBMEDIASOUPCLIENT_SRC_ROOT" -B "$MAC_BUILD_DIR" \
		-G "Unix Makefiles" \
		-DCMAKE_POLICY_VERSION_MINIMUM=3.5 \
		-DCMAKE_BUILD_TYPE=Release \
		-DCMAKE_OSX_ARCHITECTURES=arm64 \
		-DCMAKE_OSX_DEPLOYMENT_TARGET="$MACOS_DEPLOYMENT_TARGET" \
		-DCMAKE_CXX_STANDARD=14 \
		-DCMAKE_CXX_FLAGS="$WEBRTC_CXX_FLAGS" \
		-DLIBWEBRTC_INCLUDE_PATH="$WEBRTC_HEADERS_DIR" \
		-DLIBWEBRTC_SKIP_LINK=ON

	cmake --build "$MAC_BUILD_DIR" --config Release --target mediasoupclient
fi

if [[ ! -f "$DEVICE_LIB" || ! -f "$SIM_LIB" ]]; then
	echo "error: expected libmediasoupclient static libraries were not produced." >&2
	echo "Checked: $DEVICE_LIB" >&2
	echo "Checked: $SIM_LIB" >&2
	echo "You may need to adapt this script to the exact libmediasoupclient CMake output paths." >&2
	exit 1
fi

if [[ ! -f "$DEVICE_SDP_LIB" || ! -f "$SIM_SDP_LIB" ]]; then
	echo "error: expected libsdptransform static libraries were not produced." >&2
	echo "Checked: $DEVICE_SDP_LIB" >&2
	echo "Checked: $SIM_SDP_LIB" >&2
	echo "You may need to adapt this script to the exact libsdptransform CMake output paths." >&2
	exit 1
fi

if [[ "$INCLUDE_MACOS" == "true" && ! -f "$MAC_LIB" ]]; then
	echo "error: expected macOS libmediasoupclient static library was not produced." >&2
	echo "Checked: $MAC_LIB" >&2
	echo "You may need to adapt this script to the exact libmediasoupclient CMake output paths." >&2
	exit 1
fi

if [[ "$INCLUDE_MACOS" == "true" && ! -f "$MAC_SDP_LIB" ]]; then
	echo "error: expected macOS libsdptransform static library was not produced." >&2
	echo "Checked: $MAC_SDP_LIB" >&2
	echo "You may need to adapt this script to the exact libsdptransform CMake output paths." >&2
	exit 1
fi

rm -rf "$COMBINED_BUILD_DIR"
mkdir -p "$COMBINED_BUILD_DIR"

if [[ "$BUNDLE_WEBRTC_OBJECTS" == "true" ]]; then
	ensure_webrtc_native_api_objects "$WEBRTC_IOS_DEVICE_BUILD_DIR" "iOS device"
	ensure_webrtc_native_api_objects "$WEBRTC_IOS_SIM_ARM64_BUILD_DIR" "iOS simulator arm64"
	ensure_webrtc_native_api_objects "$WEBRTC_IOS_SIM_X64_BUILD_DIR" "iOS simulator x86_64"
fi

combine_platform_archive \
	"$COMBINED_DEVICE_LIB" \
	"$DEVICE_LIB" \
	"$DEVICE_SDP_LIB" \
	"$WEBRTC_IOS_DEVICE_BUILD_DIR" \
	"$COMBINED_BUILD_DIR/device-objects.txt"

extract_thin_static_lib "$SIM_LIB" arm64 "$COMBINED_BUILD_DIR/libmediasoupclient-sim-arm64-input.a"
extract_thin_static_lib "$SIM_SDP_LIB" arm64 "$COMBINED_BUILD_DIR/libsdptransform-sim-arm64-input.a"
combine_platform_archive \
	"$COMBINED_SIM_ARM64_LIB" \
	"$COMBINED_BUILD_DIR/libmediasoupclient-sim-arm64-input.a" \
	"$COMBINED_BUILD_DIR/libsdptransform-sim-arm64-input.a" \
	"$WEBRTC_IOS_SIM_ARM64_BUILD_DIR" \
	"$COMBINED_BUILD_DIR/sim-arm64-objects.txt"

extract_thin_static_lib "$SIM_LIB" x86_64 "$COMBINED_BUILD_DIR/libmediasoupclient-sim-x86_64-input.a"
extract_thin_static_lib "$SIM_SDP_LIB" x86_64 "$COMBINED_BUILD_DIR/libsdptransform-sim-x86_64-input.a"
combine_platform_archive \
	"$COMBINED_SIM_X64_LIB" \
	"$COMBINED_BUILD_DIR/libmediasoupclient-sim-x86_64-input.a" \
	"$COMBINED_BUILD_DIR/libsdptransform-sim-x86_64-input.a" \
	"$WEBRTC_IOS_SIM_X64_BUILD_DIR" \
	"$COMBINED_BUILD_DIR/sim-x86_64-objects.txt"

lipo -create \
	"$COMBINED_SIM_ARM64_LIB" \
	"$COMBINED_SIM_X64_LIB" \
	-output "$COMBINED_SIM_LIB"

if [[ "$INCLUDE_MACOS" == "true" ]]; then
	if [[ "$BUNDLE_WEBRTC_OBJECTS" == "true" ]]; then
		ensure_webrtc_native_api_objects "$WEBRTC_MACOS_BUILD_DIR" "macOS"
	fi
	combine_platform_archive \
		"$COMBINED_MAC_LIB" \
		"$MAC_LIB" \
		"$MAC_SDP_LIB" \
		"$WEBRTC_MACOS_BUILD_DIR" \
		"$COMBINED_BUILD_DIR/macos-objects.txt"
fi

xcframework_args=(
	-library "$COMBINED_DEVICE_LIB" -headers "$LIBMEDIASOUPCLIENT_SRC_ROOT/include"
	-library "$COMBINED_SIM_LIB" -headers "$LIBMEDIASOUPCLIENT_SRC_ROOT/include"
)

if [[ "$INCLUDE_MACOS" == "true" ]]; then
	xcframework_args+=( -library "$COMBINED_MAC_LIB" -headers "$LIBMEDIASOUPCLIENT_SRC_ROOT/include" )
fi

rm -rf "$OUTPUT_XCFRAMEWORK"
xcodebuild -create-xcframework \
	"${xcframework_args[@]}" \
	-output "$OUTPUT_XCFRAMEWORK"

echo "==> libmediasoupclient.xcframework staged at: $OUTPUT_XCFRAMEWORK"
