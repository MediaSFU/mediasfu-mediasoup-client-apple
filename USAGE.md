# MediaSFU Apple Mediasoup Client Usage

This package is the standalone SwiftPM Apple mediasoup/WebRTC client. It provides the lower-level native mediasoup/WebRTC surface. App developers who want the full MediaSFU hosted UI should start with the [MediaSFU Kotlin SDK](https://github.com/MediaSFU/mediasfu-sdk-kotlin) instead.

## Package Layout

- `MediaSFUMediasoupClient`: Swift wrapper API for devices, transports, producers, consumers, data producers, and data consumers.
- `CLibmediasoupclient`: ObjC++ bridge target for libmediasoupclient/WebRTC.
- `WebRTCBinary`: SwiftPM binary product exposed when `Frameworks/WebRTC.xcframework` exists.
- `LibMediasoupClientBinary`: SwiftPM binary target used only when both native artifacts exist and real binding is enabled.

## Add With SwiftPM

For the private repository phase:

```swift
.package(url: "git@github.com:MediaSFU/mediasfu-mediasoup-client-apple.git", branch: "main")
```

For public release tags later:

```swift
.package(url: "https://github.com/MediaSFU/mediasfu-mediasoup-client-apple.git", from: "0.1.0")
```

Then add the product to your target:

```swift
.product(name: "MediaSFUMediasoupClient", package: "mediasfu-mediasoup-client-apple")
```

If your app needs direct WebRTC symbols, also link:

```swift
.product(name: "WebRTCBinary", package: "mediasfu-mediasoup-client-apple")
```

## Native Artifacts

Real media binding requires:

```text
Frameworks/WebRTC.xcframework
Frameworks/libmediasoupclient.xcframework
```

Build or restage them with:

```sh
./scripts/build_webrtc_ios.sh
./scripts/build_libmediasoupclient_ios.sh
```

The package intentionally stays safe by default. Enable the real binding only for builds that have the artifacts staged:

```sh
MEDIA_SFU_ENABLE_REAL_LIBMEDIASOUPCLIENT_BINDING=1 swift build
```

Without that flag, SwiftPM builds the safe package surface and does not attempt to link the real C++ binding.

## Basic Swift Flow

```swift
import MediaSFUMediasoupClient

let device = MSCDevice()
let routerCapabilitiesJson = "{ ... mediasoup router RTP capabilities ... }"

try device.load(routerRtpCapabilitiesJson: routerCapabilitiesJson)

let sendTransport = try device.createSendTransport(
    id: "send-transport-id",
    iceParametersJson: "{ ... }",
    iceCandidatesJson: "[ ... ]",
    dtlsParametersJson: "{ ... }"
)

sendTransport.setConnectHandler { dtlsParametersJson, callback, errback in
    // Send dtlsParametersJson to your backend's transport-connect endpoint.
    // Call callback() when the backend acknowledges, or errback(error) on failure.
    callback()
}

sendTransport.setProduceHandler { kind, rtpParametersJson, appDataJson, callback, errback in
    // Send kind, rtpParametersJson, and appDataJson to your backend's produce endpoint.
    // Pass the producer id returned by the backend into callback(serverProducerId).
    callback("server-producer-id")
}

let producer = try sendTransport.produce(
    track: localTrack,
    appDataJson: "{\"source\":\"screen\",\"mediaTag\":\"screen-video\"}"
)
```

The exact transport signaling payloads come from your MediaSFU/mediasoup backend. This package handles the native device and transport surface; it does not replace your room API or socket signaling layer.

## Backend Selection

By default, the package uses a safe backend surface. To install a concrete native backend in an app or bridge package, use the registry/provider surface exposed by `MSCNativeBindingRegistry`.

Use `MSCNativeBinaryStatus` and `MSCNativeIntegrationStatus` to report what is actually active at runtime:

```swift
let hasBundledNativeStack = MSCNativeBinaryStatus.hasBundledNativeStack
let binarySummary = MSCNativeBinaryStatus.summary
let integrationMode = MSCNativeIntegrationStatus.currentMode
let integrationSummary = MSCNativeIntegrationStatus.summary
```

Do not claim real native media unless the integration mode confirms it and your app has passed a runtime media gate.

## Codec Support

The current iOS native factory surface covers:

- Audio: Opus, PCMU, PCMA, DTMF/`telephone-event`, and comfort noise where WebRTC exposes it.
- Video: VP8, VP9, H264.
- RTP support codecs: RTX, RED, ULPFEC/FlexFEC where WebRTC exposes them.

VP9 is enabled by the WebRTC build script. PCMU, PCMA, and `telephone-event` are covered at source/capability level; keep live PSTN/DTMF negotiation proof as a release-strength follow-up until that room path is available.

## Platform Status

- iOS and iPadOS: primary target, build-proven with the real binding and validated through the KMP iOS sample on a physical iPhone.
- macOS: safe Swift package build/test passes. Real macOS media is pending a WebRTC artifact that exports the required ObjC classes plus a runtime validation gate.
- tvOS, watchOS, visionOS: not first-release targets.

## Validation Commands

Safe package mode:

```sh
swift build
swift test
```

Real-binding package mode with staged artifacts:

```sh
MEDIA_SFU_ENABLE_REAL_LIBMEDIASOUPCLIENT_BINDING=1 swift build
MEDIA_SFU_ENABLE_REAL_LIBMEDIASOUPCLIENT_BINDING=1 swift test
```

Generic iOS app build through the KMP sample (run from the `ios-sample-app` directory inside the MediaSFU Kotlin SDK):

```sh
MEDIA_SFU_ENABLE_IOS_NATIVE_BRIDGE_PACKAGE=1 \
MEDIA_SFU_ENABLE_REAL_LIBMEDIASOUPCLIENT_BINDING=1 \
xcodebuild -workspace MediaSFUSampleApp.xcworkspace \
  -scheme MediaSFUSampleApp \
  -configuration Debug \
  -sdk iphoneos \
  -destination 'generic/platform=iOS' \
  build CODE_SIGNING_ALLOWED=NO
```

## Publishing Notes

Start private. Keep the standalone repository limited to the SwiftPM package, native artifact notes, scripts, tests, and docs. Do not publish sample app logs, signing files, local probe output, or workspace-only helper folders.

For the first public tag, include checksums or documented rebuild steps for the XCFrameworks, then publish a validation matrix that separates iOS real media proof from macOS safe package proof.
