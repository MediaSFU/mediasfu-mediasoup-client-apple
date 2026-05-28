# Native Artifacts

This directory stages native binaries for the SwiftPM target graph. WebRTC can now be exposed to downstream bridge packages as the `WebRTCBinary` product when `WebRTC.xcframework` exists locally. The real libmediasoup C++ binding remains opt-in until the native artifact set is complete.

Expected artifacts:

- `WebRTC.xcframework`
- `libmediasoupclient.xcframework`

Suggested population flow:

1. Run `scripts/build_webrtc_ios.sh`
2. Run `scripts/build_libmediasoupclient_ios.sh`
3. Verify both XCFrameworks exist here and that iOS WebRTC was built with VP9 enabled
4. Update `Package.swift` linker/binary target wiring once the binary layout is stable

Current packaging stance:

- Default builds stay in safe pending-binding mode.
- `WebRTCBinary` may be linked by iOS bridge consumers when the local WebRTC artifact is present.
- `LibMediasoupClientBinary` and the ObjC++ real binding are enabled only with `MEDIA_SFU_ENABLE_REAL_LIBMEDIASOUPCLIENT_BINDING=1`.
- Before enabling the real binding, ensure `libsdptransform` symbols and the required WebRTC C++ API symbols are available to the final iOS link.

Environment overrides supported by the scripts:

- `WEBRTC_SRC_ROOT`
- `LIBMEDIASOUPCLIENT_SRC_ROOT`
- `FRAMEWORKS_DIR`
- `BUILD_DIR`
- `WEBRTC_ENABLE_VP9` defaults to `true`; keep it enabled for browser screenshare interop

The current Objective-C++ bridge remains stub-backed until these native artifacts are built and linked.
