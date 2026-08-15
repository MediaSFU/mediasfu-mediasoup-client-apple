# Native Artifacts

This directory is for maintainers who rebuild the native Apple artifacts from source. Published SwiftPM users should not need to add anything here; they receive hosted XCFrameworks from the package release.

Expected artifacts:

- `WebRTC.xcframework`
- `libmediasoupclient.xcframework`

Maintainer population flow:

1. Run `scripts/build_webrtc_ios.sh`
2. Run `scripts/build_libmediasoupclient_ios.sh`
3. Verify both XCFrameworks exist here and that iOS WebRTC was built with VP9 enabled
4. Update `Package.swift` linker/binary target wiring once the binary layout is stable

Local source-checkout behavior:

- Default local builds stay in safe pending-binding mode unless the native artifacts are present.
- `WebRTCBinary` may be linked by iOS bridge consumers when the local WebRTC artifact is present.
- `LibMediasoupClientBinary` and the ObjC++ real binding are enabled only with `MEDIA_SFU_ENABLE_REAL_LIBMEDIASOUPCLIENT_BINDING=1`.
- Before enabling the real binding, ensure `libsdptransform` symbols and the required WebRTC C++ API symbols are available to the final iOS link.

Environment overrides supported by the scripts:

- `WEBRTC_SRC_ROOT`
- `LIBMEDIASOUPCLIENT_SRC_ROOT`
- `FRAMEWORKS_DIR`
- `BUILD_DIR`
- `WEBRTC_ENABLE_VP9` defaults to `true`; keep it enabled for browser screenshare interop

The Objective-C++ bridge remains stub-backed until these native artifacts are built and linked.
