# MediaSFU Mediasoup Client for Apple Platforms

This package is the native Apple-side mediasoup/WebRTC bridge for MediaSFU's iOS, iPadOS, and macOS integration.

It exposes a unified Swift API that bridges native `libmediasoupclient` (C++) and Google WebRTC into Apple platforms, allowing developers to create highly-optimized, low-latency audio/video rooms.

## Features

- **Swift Wrapper API**: Exposes clean Swift classes for `Device`, `SendTransport`, `RecvTransport`, `Producer`, `Consumer`, `DataProducer`, and `DataConsumer` structures.
- **Unified WebRTC Linking**: Dynamically links `WebRTC.xcframework` and bridges it to SwiftPM targets.
- **Opt-in Native Binding**: Uses a safe, header-only fallback mock mode by default to compile anywhere, and activates the real native C++ binding when `MEDIA_SFU_ENABLE_REAL_LIBMEDIASOUPCLIENT_BINDING=1` is specified.
- **Broad Codec Coverage**: Supports Opus audio, VP8, VP9, and H.264 video.
- **Platform Support**: Supports iOS (v15+) and iPadOS. macOS (v13+) builds are supported in safe Swift package mode.

## Installation

Refer to [USAGE.md](USAGE.md) for detailed installation instructions using Swift Package Manager (SwiftPM), framework staging guidelines, and build commands.

## Architecture

Host applications import `MediaSFUMediasoupClient` to access the native device and transport controls:

- `MSCDevice`
- `MSCSendTransport` / `MSCRecvTransport`
- `MSCProducer` / `MSCConsumer`
- `MSCDataProducer` / `MSCDataConsumer`

The concrete native bindings are registered dynamically using the `MSCNativeBindingRegistry` during app initialization, allowing cross-platform frameworks (like Kotlin Multiplatform) to route their media signaling pipelines directly through WebRTC.

## Native Artifact Workflow

Real native media operations require compiled XCFrameworks of WebRTC and libmediasoupclient. This package includes helper scripts to compile these libraries:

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
