#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PACKAGE_ROOT="$(cd "$SCRIPT_DIR/.." && pwd)"
WORKSPACE_ROOT="$(cd "$PACKAGE_ROOT/.." && pwd)"
PYTHON_HELPERS_DIR="$SCRIPT_DIR/python_helpers"

DEFAULT_WEBRTC_SRC_ROOT="$WORKSPACE_ROOT/.native-src/webrtc-ios-full/src"
WEBRTC_SRC_ROOT="${WEBRTC_SRC_ROOT:-$DEFAULT_WEBRTC_SRC_ROOT}"
FRAMEWORKS_DIR="${FRAMEWORKS_DIR:-$PACKAGE_ROOT/Frameworks}"
BUILD_DIR="${BUILD_DIR:-$PACKAGE_ROOT/.native-build/webrtc}"
OUTPUT_DIR="${OUTPUT_DIR:-$BUILD_DIR/out/ios-xcframework}"
BUILD_CONFIG="${BUILD_CONFIG:-release}"
IOS_ARCHS="${IOS_ARCHS:-device:arm64 simulator:arm64 simulator:x64}"
WEBRTC_ENABLE_VP9="${WEBRTC_ENABLE_VP9:-true}"
DEFAULT_EXTRA_GN_ARGS="rtc_use_h264=true is_component_build=false rtc_enable_protobuf=false use_siso=false use_clang_modules=false use_lld=false"
if [[ "$WEBRTC_ENABLE_VP9" == "true" ]]; then
	DEFAULT_EXTRA_GN_ARGS="$DEFAULT_EXTRA_GN_ARGS rtc_libvpx_build_vp9=true"
fi
EXTRA_GN_ARGS="${EXTRA_GN_ARGS:-$DEFAULT_EXTRA_GN_ARGS}"
WEBRTC_EXTRA_GN_TARGETS="${WEBRTC_EXTRA_GN_TARGETS:-api:create_peerconnection_factory api/video_codecs:builtin_video_encoder_factory api/video_codecs:builtin_video_decoder_factory}"
INCLUDE_MACOS="${INCLUDE_MACOS:-true}"
MACOS_ARCH="${MACOS_ARCH:-arm64}"
MACOS_EXTRA_GN_ARGS="${MACOS_EXTRA_GN_ARGS:-$EXTRA_GN_ARGS}"
DEPOT_TOOLS_PATH="${DEPOT_TOOLS_PATH:-}"
echo "Using WebRTC source root: $WEBRTC_SRC_ROOT"

INTERNAL_OUTPUT_DIR="${INTERNAL_OUTPUT_DIR:-$WEBRTC_SRC_ROOT/out_mediasfu_ios}" 
MACOS_BUILD_DIR="${MACOS_BUILD_DIR:-$WEBRTC_SRC_ROOT/out_mediasfu_macos_${MACOS_ARCH}}"
AUTO_DEPOT_TOOLS_SHIM_DIR="${AUTO_DEPOT_TOOLS_SHIM_DIR:-$BUILD_DIR/depot_tools_shim}"

BUILD_IOS_LIBS="$WEBRTC_SRC_ROOT/tools_webrtc/ios/build_ios_libs.py"
FIND_DEPOT_TOOLS_IN_TREE="$WEBRTC_SRC_ROOT/build/find_depot_tools.py"
EXPECTED_GN_DIR="$WEBRTC_SRC_ROOT/third_party/gn"
EXPECTED_BUILDTOOLS_DIR="$WEBRTC_SRC_ROOT/buildtools"
SISO_CONFIG_DIR="$WEBRTC_SRC_ROOT/build/config/siso"
SISO_BACKEND_STAR="$SISO_CONFIG_DIR/backend_config/backend.star"
SISO_ENV_FILE="$SISO_CONFIG_DIR/.sisoenv"
GN_BIN="${GN_BIN:-$WEBRTC_SRC_ROOT/buildtools/mac/gn}"
NINJA_BIN="${NINJA_BIN:-$WEBRTC_SRC_ROOT/third_party/ninja/ninja}"

if [[ ! -x "$GN_BIN" ]]; then
	GN_BIN="$(command -v gn || true)"
fi

if [[ ! -x "$NINJA_BIN" ]]; then
	NINJA_BIN="$(command -v ninja || true)"
fi

if [[ -z "$DEPOT_TOOLS_PATH" && -x "$GN_BIN" && -x "$NINJA_BIN" ]]; then
	mkdir -p "$AUTO_DEPOT_TOOLS_SHIM_DIR"
	cat > "$AUTO_DEPOT_TOOLS_SHIM_DIR/gn.py" <<'EOF'
#!/usr/bin/env python3
import os
import subprocess
import sys

gn_bin = os.environ.get("WEBRTC_GN_BIN")
if not gn_bin:
    raise RuntimeError("WEBRTC_GN_BIN must point at the gn executable.")

raise SystemExit(subprocess.call([gn_bin, *sys.argv[1:]]))
EOF
	chmod +x "$AUTO_DEPOT_TOOLS_SHIM_DIR/gn.py"
	ln -sf "$NINJA_BIN" "$AUTO_DEPOT_TOOLS_SHIM_DIR/ninja"
	DEPOT_TOOLS_PATH="$AUTO_DEPOT_TOOLS_SHIM_DIR"
	if [[ -z "${WEBRTC_GN_BIN:-}" ]]; then
		export WEBRTC_GN_BIN="$GN_BIN"
	fi
fi

if ! command -v python3 >/dev/null 2>&1; then
	echo "error: python3 is required" >&2
	exit 1
fi

if [[ ! -f "$BUILD_IOS_LIBS" ]]; then
	echo "error: build_ios_libs.py not found at: $BUILD_IOS_LIBS" >&2
	echo "Set WEBRTC_SRC_ROOT to the WebRTC src checkout used for the iOS build." >&2
	exit 1
fi

if [[ ! -d "$EXPECTED_GN_DIR" && ! -d "$EXPECTED_BUILDTOOLS_DIR" ]]; then
	echo "error: this WebRTC tree is missing both third_party/gn and buildtools." >&2
	echo "The upstream iOS build script requires a full gclient-synced WebRTC checkout, not just a partial vendored src tree." >&2
	echo "Missing expected paths:" >&2
	echo "  - $EXPECTED_GN_DIR" >&2
	echo "  - $EXPECTED_BUILDTOOLS_DIR" >&2
	echo "Point WEBRTC_SRC_ROOT at a full WebRTC checkout or sync the missing dependencies before rerunning." >&2
	exit 1
fi

if [[ -n "$DEPOT_TOOLS_PATH" ]]; then
	if [[ ! -f "$DEPOT_TOOLS_PATH/gn.py" || ! -e "$DEPOT_TOOLS_PATH/ninja" ]]; then
		echo "error: DEPOT_TOOLS_PATH is set but does not contain both gn.py and ninja: $DEPOT_TOOLS_PATH" >&2
		exit 1
	fi
	export PATH="$DEPOT_TOOLS_PATH:$PATH"
elif [[ ! -f "$FIND_DEPOT_TOOLS_IN_TREE" ]]; then
	if ! command -v gn >/dev/null 2>&1 && ! command -v ninja >/dev/null 2>&1; then
		echo "error: this WebRTC checkout is missing build/find_depot_tools.py and depot_tools was not provided." >&2
		echo "Set DEPOT_TOOLS_PATH to a depot_tools checkout containing gn.py and ninja." >&2
		exit 1
	fi
	if ! command -v ninja >/dev/null 2>&1; then
		echo "error: ninja is required when using an external depot_tools or PATH-based setup." >&2
		exit 1
	fi
fi

if [[ "$INCLUDE_MACOS" == "true" ]]; then
	if ! command -v xcodebuild >/dev/null 2>&1; then
		echo "error: xcodebuild is required when INCLUDE_MACOS=true" >&2
		exit 1
	fi
	if [[ -z "$GN_BIN" || ! -x "$GN_BIN" ]]; then
		echo "error: unable to resolve a usable gn binary for the macOS WebRTC build." >&2
		exit 1
	fi
	if [[ -z "$NINJA_BIN" || ! -x "$NINJA_BIN" ]]; then
		echo "error: unable to resolve a usable ninja binary for the macOS WebRTC build." >&2
		exit 1
	fi
fi

mkdir -p "$FRAMEWORKS_DIR" "$BUILD_DIR"

build_extra_webrtc_targets() {
	local output_dir="$1"
	local targets=()

	if [[ -z "${WEBRTC_EXTRA_GN_TARGETS// }" ]]; then
		return 0
	fi

	read -r -a targets <<<"$WEBRTC_EXTRA_GN_TARGETS"
	if [[ "${#targets[@]}" -eq 0 ]]; then
		return 0
	fi

	echo "==> Building supplemental WebRTC targets"
	echo "    output dir: $output_dir"
	echo "    targets: ${targets[*]}"
	"$NINJA_BIN" -C "$output_dir" "${targets[@]}"
}

build_extra_ios_targets() {
	local arch_spec
	local target_environment
	local target_cpu
	local output_dir

	for arch_spec in $IOS_ARCHS; do
		if [[ "$arch_spec" == *:* ]]; then
			target_environment="${arch_spec%%:*}"
			target_cpu="${arch_spec##*:}"
		else
			case "$arch_spec" in
				arm64)
					target_environment="device"
					target_cpu="$arch_spec"
					;;
				x64|x86_64)
					target_environment="simulator"
					target_cpu="$arch_spec"
					;;
				*)
					echo "error: unsupported IOS_ARCHS entry for supplemental targets: $arch_spec" >&2
					return 1
					;;
			esac
		fi

		output_dir="$INTERNAL_OUTPUT_DIR/${target_environment}_${target_cpu}_libs"
		if [[ ! -d "$output_dir" ]]; then
			echo "error: expected WebRTC build output at $output_dir" >&2
			return 1
		fi

		build_extra_webrtc_targets "$output_dir"
	done
}

verify_ios_vp9_enabled() {
	local arch_spec
	local target_environment
	local target_cpu
	local output_dir
	local decoder_ninja
	local compile_commands

	if [[ "$WEBRTC_ENABLE_VP9" != "true" ]]; then
		return 0
	fi

	for arch_spec in $IOS_ARCHS; do
		if [[ "$arch_spec" == *:* ]]; then
			target_environment="${arch_spec%%:*}"
			target_cpu="${arch_spec##*:}"
		else
			case "$arch_spec" in
				arm64)
					target_environment="device"
					target_cpu="$arch_spec"
					;;
				x64|x86_64)
					target_environment="simulator"
					target_cpu="$arch_spec"
					;;
				*)
					echo "error: unsupported IOS_ARCHS entry for VP9 verification: $arch_spec" >&2
					return 1
					;;
			esac
		fi

		output_dir="$INTERNAL_OUTPUT_DIR/${target_environment}_${target_cpu}_libs"
		decoder_ninja="$output_dir/obj/sdk/vp9/RTCVideoDecoderVP9.ninja"
		compile_commands="$output_dir/compile_commands.json"

		if ! grep -q '^rtc_libvpx_build_vp9 = true$' "$output_dir/args.gn"; then
			echo "error: VP9 was requested but rtc_libvpx_build_vp9=true is missing in $output_dir/args.gn" >&2
			return 1
		fi

		if [[ -f "$decoder_ninja" ]]; then
			if ! grep -q 'RTC_ENABLE_VP9' "$decoder_ninja"; then
				echo "error: VP9 was requested but RTC_ENABLE_VP9 is missing from $decoder_ninja" >&2
				return 1
			fi
		elif [[ -f "$compile_commands" ]]; then
			if ! grep -q 'RTCVideoDecoderVP9\.mm' "$compile_commands" || ! grep -q 'RTC_ENABLE_VP9' "$compile_commands"; then
				echo "error: VP9 was requested but RTCVideoDecoderVP9 compile metadata with RTC_ENABLE_VP9 is missing from $compile_commands" >&2
				return 1
			fi
		else
			echo "error: VP9 was requested but no decoder build metadata was found at $decoder_ninja or $compile_commands" >&2
			return 1
		fi
	done
}

populate_macos_framework_headers() {
	local framework_dir="$1"
	local normalized_headers_dir="${2:-}"
	local headers_dir
	headers_dir="$(cd "$framework_dir/Headers" && pwd -P)"
	local umbrella_header="$headers_dir/WebRTC.h"

	if [[ ! -f "$umbrella_header" ]]; then
		echo "error: expected macOS WebRTC umbrella header at $umbrella_header" >&2
		return 1
	fi

	find "$headers_dir" -maxdepth 1 -type f -name '*.h' ! -name 'WebRTC.h' -delete

	while IFS= read -r header_name; do
		[[ -n "$header_name" ]] || continue
		if [[ -f "$headers_dir/$header_name" ]]; then
			continue
		fi

		local source_header
		if [[ -n "$normalized_headers_dir" && -f "$normalized_headers_dir/$header_name" ]]; then
			source_header="$normalized_headers_dir/$header_name"
		else
			source_header="$(find "$WEBRTC_SRC_ROOT/sdk/objc" -type f -name "$header_name" -print -quit)"
			if [[ -z "$source_header" ]]; then
				echo "error: unable to locate macOS WebRTC public header $header_name in $WEBRTC_SRC_ROOT/sdk/objc" >&2
				return 1
			fi
		fi

		cp "$source_header" "$headers_dir/$header_name"
		sed -E -i '' \
			-e 's@#(import|include) "sdk/objc/[^"]*/([^/"]+\.h)"@#\1 <WebRTC/\2>@g' \
			"$headers_dir/$header_name"
		done < <(sed -n 's/^#import <WebRTC\/\([^>]*\)>$/\1/p' "$umbrella_header")
}

if [[ -d "$SISO_CONFIG_DIR" && ! -f "$SISO_BACKEND_STAR" ]]; then
	mkdir -p "$(dirname "$SISO_BACKEND_STAR")"
	cat > "$SISO_BACKEND_STAR" <<'EOF'
# -*- bazel-starlark -*-
load("@builtin//struct.star", "module")

def __platform_properties(ctx):
    return {}

backend = module(
    "backend",
    platform_properties = __platform_properties,
)
EOF
	if [[ ! -f "$SISO_ENV_FILE" ]]; then
		: > "$SISO_ENV_FILE"
	fi
	echo "    seeded local Siso backend config: $SISO_BACKEND_STAR"
fi

echo "==> Building WebRTC.xcframework"
echo "    source: $WEBRTC_SRC_ROOT"
echo "    internal output: $INTERNAL_OUTPUT_DIR"
echo "    staged output: $OUTPUT_DIR"
echo "    frameworks: $FRAMEWORKS_DIR"
if [[ -n "$DEPOT_TOOLS_PATH" ]]; then
	echo "    depot_tools: $DEPOT_TOOLS_PATH"
fi

case "$INTERNAL_OUTPUT_DIR" in
	"$WEBRTC_SRC_ROOT"/*) ;;
	*)
		echo "error: INTERNAL_OUTPUT_DIR must be inside WEBRTC_SRC_ROOT. Current value: $INTERNAL_OUTPUT_DIR" >&2
		exit 1
		;;
esac

if [[ "$INCLUDE_MACOS" == "true" ]]; then
	case "$MACOS_BUILD_DIR" in
		"$WEBRTC_SRC_ROOT"/*) ;;
		*)
			echo "error: MACOS_BUILD_DIR must be inside WEBRTC_SRC_ROOT. Current value: $MACOS_BUILD_DIR" >&2
			exit 1
			;;
	esac
fi

pushd "$WEBRTC_SRC_ROOT" >/dev/null
PYTHONPATH="$PYTHON_HELPERS_DIR${PYTHONPATH:+:$PYTHONPATH}" python3 "$BUILD_IOS_LIBS" \
	--build_config "$BUILD_CONFIG" \
	--arch $IOS_ARCHS \
	--extra-gn-args "$EXTRA_GN_ARGS" \
	--output-dir "$INTERNAL_OUTPUT_DIR"

build_extra_ios_targets
verify_ios_vp9_enabled

if [[ "$INCLUDE_MACOS" == "true" ]]; then
	echo "==> Building macOS WebRTC.framework"
	echo "    macOS build dir: $MACOS_BUILD_DIR"
	"$GN_BIN" gen "$MACOS_BUILD_DIR" --args="target_os=\"mac\" target_cpu=\"$MACOS_ARCH\" is_debug=false $MACOS_EXTRA_GN_ARGS"
	"$NINJA_BIN" -C "$MACOS_BUILD_DIR" mac_framework_objc
	build_extra_webrtc_targets "$MACOS_BUILD_DIR"
fi
popd >/dev/null

WEBRTC_XCFRAMEWORK_SOURCE="${WEBRTC_XCFRAMEWORK_SOURCE:-$INTERNAL_OUTPUT_DIR/WebRTC.xcframework}"
WEBRTC_XCFRAMEWORK_DEST="$FRAMEWORKS_DIR/WebRTC.xcframework"

if [[ ! -d "$WEBRTC_XCFRAMEWORK_SOURCE" ]]; then
	echo "error: expected WebRTC.xcframework at $WEBRTC_XCFRAMEWORK_SOURCE" >&2
	exit 1
fi

if [[ "$INCLUDE_MACOS" == "true" ]]; then
	MACOS_FRAMEWORK_SOURCE="$MACOS_BUILD_DIR/WebRTC.framework"
	IOS_PUBLIC_HEADERS_DIR="$WEBRTC_XCFRAMEWORK_SOURCE/ios-arm64/WebRTC.framework/Headers"
	if [[ ! -d "$MACOS_FRAMEWORK_SOURCE" ]]; then
		echo "error: expected macOS WebRTC.framework at $MACOS_FRAMEWORK_SOURCE" >&2
		exit 1
	fi
	if [[ ! -d "$IOS_PUBLIC_HEADERS_DIR" ]]; then
		echo "error: expected normalized iOS WebRTC headers at $IOS_PUBLIC_HEADERS_DIR" >&2
		exit 1
	fi

	populate_macos_framework_headers "$MACOS_FRAMEWORK_SOURCE" "$IOS_PUBLIC_HEADERS_DIR"

	framework_args=()
	while IFS= read -r framework_path; do
		framework_args+=( -framework "$framework_path" )
	done < <(find "$WEBRTC_XCFRAMEWORK_SOURCE" -mindepth 2 -maxdepth 2 -type d -name WebRTC.framework | sort)

	if [[ "${#framework_args[@]}" -eq 0 ]]; then
		echo "error: no iOS WebRTC.framework slices were found in $WEBRTC_XCFRAMEWORK_SOURCE" >&2
		exit 1
	fi

	framework_args+=( -framework "$MACOS_FRAMEWORK_SOURCE" )

	rm -rf "$WEBRTC_XCFRAMEWORK_DEST"
	xcodebuild -create-xcframework "${framework_args[@]}" -output "$WEBRTC_XCFRAMEWORK_DEST"
else
	rm -rf "$WEBRTC_XCFRAMEWORK_DEST"
	cp -R "$WEBRTC_XCFRAMEWORK_SOURCE" "$WEBRTC_XCFRAMEWORK_DEST"
fi

echo "==> WebRTC.xcframework staged at: $WEBRTC_XCFRAMEWORK_DEST"
