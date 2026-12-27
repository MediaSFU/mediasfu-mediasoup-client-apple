# MediaSFU Mediasoup Client for Apple Platforms

This package is the native Apple-side mediasoup/WebRTC bridge used by MediaSFU's iOS and iPadOS SDK.

Most app developers should install the higher-level [`mediasfu-apple-sdk`](https://github.com/MediaSFU/mediasfu-apple-sdk) package instead. Use this package directly only if you are building custom mediasoup signaling and transport integration.

## Features

- **Swift Wrapper API**: Exposes clean Swift classes for `Device`, `SendTransport`, `RecvTransport`, `Producer`, `Consumer`, `DataProducer`, and `DataConsumer` structures.
- **Prebuilt Native Bridge**: Ships hosted XCFrameworks so Swift consumers do not compile ObjC++, WebRTC headers, or libmediasoupclient locally.
- **Unified WebRTC Linking**: Exposes `WebRTCBinary` alongside the client framework so downstream bridge packages can link the matching WebRTC runtime.
- **Broad Codec Coverage**: Supports Opus audio, VP8, VP9, and H.264 video.
- **Platform Support**: Supports iOS (v15+) and iPadOS.

## Installation

Refer to [USAGE.md](USAGE.md) for Swift Package Manager installation and direct native-client examples.

## Architecture

Host applications import `MediaSFUMediasoupClient` to access the native device and transport controls:

- `MSCDevice`
- `MSCSendTransport` / `MSCRecvTransport`
- `MSCProducer` / `MSCConsumer`
- `MSCDataProducer` / `MSCDataConsumer`

The concrete native bindings are registered dynamically using the `MSCNativeBindingRegistry` during app initialization, allowing cross-platform frameworks (like Kotlin Multiplatform) to route their media signaling pipelines directly through WebRTC.

## Binary Distribution

Public SwiftPM consumers install hosted binary artifacts by default:

- `MediaSFUMediasoupClient.xcframework`
- `WebRTC.xcframework`

That keeps the install path small and predictable for Apple developers. Maintainers still have a source rebuild path when native artifacts need to be refreshed.

## Maintainers: Native Artifact Workflow

Maintainers can rebuild the native stack locally with the included helper scripts. App developers do not need these steps when using the published Swift package.

* **Build WebRTC**: `scripts/build_webrtc_ios.sh`
* **Build libmediasoupclient**: `scripts/build_libmediasoupclient_ios.sh`

These scripts compile the respective source trees and stage outputs directly under the `Frameworks/` directory:
- `Frameworks/WebRTC.xcframework`
- `Frameworks/libmediasoupclient.xcframework`

### Prerequisites for Native Builds
Building native WebRTC requires Google's `depot_tools` (providing `gn` and `ninja`) and a WebRTC source checkout. You can override directory paths using environment variables before running the build scripts:

```sh
export WEBRTC_SRC_ROOT="/path/to/webrtc/src"
export DEPOT_TOOLS_PATH="/path/to/depot_tools"
./scripts/build_webrtc_ios.sh
```

**More from MediaSFU:** [SDKs with finished video rooms](https://mediasfu.com/docs/sdks/) · [Sign language](https://mediasfu.com/sign-language) (an avatar signs what people say) · [Meeting Assist](https://mediasfu.com/meeting-assist) (live translation, captions and AI notes in your Zoom, Teams or Google Meet calls)

## Versions

- **0.1.4**: `import MediaSFUMediasoupClient` works. In 0.1.3 the download had no module description, so Xcode could not find `MSCDevice`. The compiled code is the same as in 0.1.3.

## License

This project is licensed under the MIT License - see the LICENSE file for details.
