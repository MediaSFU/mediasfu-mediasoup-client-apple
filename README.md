# MediaSFU Mediasoup Client for Apple Platforms

This package is the native Apple-side mediasoup/WebRTC bridge for MediaSFU's iOS and iPadOS integration.

It exposes a unified Swift API that bridges native `libmediasoupclient` (C++) and Google WebRTC into Apple platforms, allowing developers to create highly-optimized, low-latency audio/video rooms.

## Features

- **Swift Wrapper API**: Exposes clean Swift classes for `Device`, `SendTransport`, `RecvTransport`, `Producer`, `Consumer`, `DataProducer`, and `DataConsumer` structures.
- **Prebuilt Native Bridge**: Ships a hosted `MediaSFUMediasoupClient.xcframework` so Swift consumers do not compile ObjC++, WebRTC headers, or libmediasoupclient locally.
- **Unified WebRTC Linking**: Exposes `WebRTCBinary` alongside the client framework so downstream bridge packages can link the matching WebRTC runtime.
- **Broad Codec Coverage**: Supports Opus audio, VP8, VP9, and H.264 video.
- **Platform Support**: Supports iOS (v15+) and iPadOS.

## Installation

Refer to [USAGE.md](USAGE.md) for detailed installation instructions using Swift Package Manager (SwiftPM), the binary distribution model, and maintainer-only source rebuild commands.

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

## Maintainer Native Artifact Workflow

Maintainers can rebuild the native stack locally with the included helper scripts:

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

## License

This project is licensed under the MIT License - see the LICENSE file for details.
