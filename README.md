# MediaSFU Mediasoup Client for Apple Platforms

This package is the native Apple-side mediasoup/WebRTC bridge for MediaSFU's iOS, iPadOS, and macOS integration work.

## Current state

- Swift package structure is in place and buildable for iOS-oriented consumers, with `.iOS(.v15)` and `.macOS(.v13)` declared in `Package.swift`
- Public wrapper types expose device, transport, producer, consumer, data producer, and data consumer APIs
- ObjC++ bridging entry points remain safe by default and only compile the real C++ binding when explicitly enabled with `MEDIA_SFU_ENABLE_REAL_LIBMEDIASOUPCLIENT_BINDING=1`
- The package exposes `WebRTCBinary` as a SwiftPM product so bridge consumers can link WebRTC directly on iOS
- Major Android-facing bridge parity is implemented at the package API level
- Physical iPhone validation through the KMP iOS sample and bridge path has confirmed local video production, local screen-share production with `appData.mediaTag=screen-video`, browser-to-iPhone screen-share consumption, and late-join audio/video receive refresh
- Codec capability coverage now includes Opus, DTMF/`telephone-event`, PCMU, PCMA, VP8, VP9, and H264 through the staged WebRTC/native factory surface; VP9 is explicitly enabled in the WebRTC build script for browser screen-share interop
- macOS safe-mode package builds/tests pass; the real native WebRTC/libmediasoup binding is intentionally iOS-only until the macOS WebRTC artifact exports the ObjC classes needed by the bridge

Additional documentation:

- `USAGE.md` — SwiftPM installation, artifact staging, codec support, and native-binding flags

## Native artifact workflow

The package now includes executable build wrappers for the two required native artifacts:

- `scripts/build_webrtc_ios.sh`
- `scripts/build_libmediasoupclient_ios.sh`

These scripts stage outputs into `Frameworks/` and support environment overrides such as:

- `WEBRTC_SRC_ROOT`
- `LIBMEDIASOUPCLIENT_SRC_ROOT`
- `FRAMEWORKS_DIR`
- `BUILD_DIR`

Current limitations:

- The real C++ binding is opt-in via `MEDIA_SFU_ENABLE_REAL_LIBMEDIASOUPCLIENT_BINDING=1`; the default path stays stub/pending-binding backed so the bridge package can build while native artifacts are incomplete.
- Direct generic iOS package consumption through `MediaSFUIosBridge` is build-proven with the real-binding flags, and the signed physical sample-app media probe has now passed on a real iPhone.
- PCMU, PCMA, and `telephone-event` are source/capability covered; a live negotiated PSTN/DTMF room remains a release-strength follow-up.
- macOS is declared in the package and safe-mode `swift test` passes, but macOS real media remains pending until the WebRTC artifact/export and runtime gates are complete.
- the currently vendored WebRTC tree under `MediaSFUKotlin/third_party/.../webrtc/src` is missing `buildtools` / `third_party/gn`, so the iOS XCFramework build requires either a full gclient-synced WebRTC checkout or a separately prepared tool/binary source tree
- the vendored WebRTC iOS build currently also requires a usable `depot_tools` checkout (`gn.py` + `ninja`), typically via `DEPOT_TOOLS_PATH`
- the vendored `libmediasoupclient` CMake currently expects static `libwebrtc.a` directories, not only `WebRTC.xcframework`, so additional WebRTC static-lib outputs or a CMake adaptation are still required

Current manifest behavior:

- `Package.swift` auto-detects `Frameworks/WebRTC.xcframework` and `Frameworks/libmediasoupclient.xcframework`
- `WebRTCBinary` can be exposed as a product when the WebRTC artifact exists locally
- the real `LibMediasoupClientBinary` target is declared only when artifacts exist and `MEDIA_SFU_ENABLE_REAL_LIBMEDIASOUPCLIENT_BINDING=1` is set
- Swift code can inspect `MSCNativeBinaryStatus` to determine whether the package is using the stub-backed path or a bundled native stack
- Swift code can inspect `MSCNativeIntegrationStatus` / `MSCNativeIntegrationMode` to distinguish between stub mode, artifact-staged mode, and fully bundled native mode
- a concrete native backend can be installed through `MSCNativeBindingRegistry` using a custom `MSCNativeBindingProvider`
- transport stats/control, producer/consumer metadata, data channels, codec input forwarding, and lifecycle callbacks are exposed through the public Swift wrappers

## Intended use

Host apps import both:

- `MediaSFUMediasoupClient`
- `MediaSFUIosBridge`

Then install or resolve the concrete native device/backend during app startup.

See `USAGE.md` for SwiftPM installation, artifact staging, native-binding flags, codec support, and private-repository publishing notes.
