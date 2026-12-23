# MediaSFU Apple Mediasoup Client Usage Guide

This package provides a standalone Swift Package Manager (SwiftPM) library for mediasoup/WebRTC client integration on Apple platforms. It handles native mediasoup device loading, WebRTC transports, producers, consumers, and media tracks.

Most applications should use [`mediasfu-apple-sdk`](https://github.com/MediaSFU/mediasfu-apple-sdk), which includes the hosted MediaSFU UI and wires this native client for you. Use this package directly only for custom native mediasoup integrations.

## Package Layout

* **`MediaSFUMediasoupClient`**: Swift wrapper API exposing class interfaces for devices, transports, producers, and consumers.
* **`CLibmediasoupclient`**: Objective-C++ bridge wrapping `libmediasoupclient` and native WebRTC.
* **`WebRTCBinary`**: SwiftPM product wrapping `WebRTC.xcframework`.
* **`LibMediasoupClientBinary`**: SwiftPM product wrapping the native `libmediasoupclient.xcframework`.

## Installation with Swift Package Manager (SwiftPM)

Add the package dependency to your `Package.swift` file:

```swift
dependencies: [
    .package(url: "https://github.com/MediaSFU/mediasfu-mediasoup-client-apple.git", from: "0.1.4")
]
```

Then link the library product in your target:

```swift
.target(
    name: "YourAppTarget",
    dependencies: [
        .product(name: "MediaSFUMediasoupClient", package: "mediasfu-mediasoup-client-apple")
    ]
)
```

If your application needs direct access to WebRTC symbols, you can also link:

```swift
.product(name: "WebRTCBinary", package: "mediasfu-mediasoup-client-apple")
```

## Native Binaries

The published Swift package uses hosted XCFrameworks. Normal consumers do not need to stage frameworks manually.

Maintainers working from a source checkout can stage local XCFrameworks under `Frameworks/`:

1. Stage the binary frameworks under the `Frameworks/` directory:
   * `Frameworks/WebRTC.xcframework`
   * `Frameworks/libmediasoupclient.xcframework`

2. Use the source manifest and build with the real-binding flag enabled:
   ```sh
   cp Package.source.swift Package.swift
   MEDIA_SFU_ENABLE_REAL_LIBMEDIASOUPCLIENT_BINDING=1 swift build
   ```

3. After making the XCFramework, add its module description, or nobody can `import` it:
   ```sh
   ./scripts/add_module_description.sh .artifacts/MediaSFUMediasoupClient.xcframework
   ```

Without local XCFrameworks, use the published package tag instead of a source checkout.

## Detailed Integration Flow

### 1. Initialize & Load the Device

First, instantiate the `MSCDevice` and load the router capabilities obtained from your mediasoup signaling server:

```swift
import MediaSFUMediasoupClient

let device = MSCDevice()

// Obtain these RTP capabilities from your room server
let routerCapabilitiesJson = "{ ... router RTP capabilities ... }"

do {
    try device.load(routerRtpCapabilitiesJson: routerCapabilitiesJson)
    print("Device loaded successfully.")
    
    // Check if the device is capable of sending video/audio
    let canSendVideo = try device.canProduce(kind: "video")
    let canSendAudio = try device.canProduce(kind: "audio")
    print("Can send video: \(canSendVideo), audio: \(canSendAudio)")
    
    // Retrieve client RTP capabilities to send back to the signaling server
    let clientCapabilities = try device.rtpCapabilitiesJson()
    print("Client capabilities: \(clientCapabilities)")
} catch {
    print("Failed to load device capabilities: \(error)")
}
```

### 2. Send Transport Flow (Produce Media)

Create a sending transport to transmit local media tracks (microphone or camera) to the room:

```swift
// Create transport with parameters received from signaling server's 'createWebRtcTransport' endpoint
let sendTransport = try device.createSendTransport(
    id: "send-transport-id",
    iceParametersJson: "{ ... }",
    iceCandidatesJson: "[ ... ]",
    dtlsParametersJson: "{ ... }",
    sctpParametersJson: nil,
    appDataJson: nil
)

// Define connect handler (signaling communication)
sendTransport.setConnectHandler { dtlsParametersJson, callback, errback in
    // Send dtlsParameters to signaling server to connect transport
    // Call callback() upon success, or errback(error) on failure
    signaling.emit("connect-transport", ["dtlsParameters": dtlsParametersJson]) { success in
        if success {
            callback()
        } else {
            errback(MSCError.connectionFailed)
        }
    }
}

// Define produce handler (request server-side producer creation)
sendTransport.setProduceHandler { kind, rtpParametersJson, appDataJson, callback, errback in
    // Send kind, rtpParameters, and appData to signaling server to start producing
    let payload = [
        "kind": kind,
        "rtpParameters": rtpParametersJson,
        "appData": appDataJson
    ]
    signaling.emit("produce", payload) { serverProducerId in
        if let producerId = serverProducerId {
            callback(producerId)
        } else {
            errback(MSCError.produceFailed)
        }
    }
}

// Produce local track (where localVideoTrack conforms to MSCNativeTrack)
let producer = try sendTransport.produce(
    track: localVideoTrack,
    encodingsJson: nil,
    codecOptionsJson: nil,
    codecJson: nil,
    appDataJson: "{\"source\":\"camera\"}"
)

print("Producer created with ID: \(producer.id)")
```

### 3. Receive Transport Flow (Consume Media)

Create a receiving transport to subscribe to media tracks from other participants in the room:

```swift
// Create transport with parameters received from signaling server
let recvTransport = try device.createRecvTransport(
    id: "recv-transport-id",
    iceParametersJson: "{ ... }",
    iceCandidatesJson: "[ ... ]",
    dtlsParametersJson: "{ ... }",
    sctpParametersJson: nil,
    appDataJson: nil
)

// Define connect handler (signaling communication)
recvTransport.setConnectHandler { dtlsParametersJson, callback, errback in
    // Send dtlsParameters to signaling server to connect transport
    signaling.emit("connect-transport", ["dtlsParameters": dtlsParametersJson]) { success in
        if success {
            callback()
        } else {
            errback(MSCError.connectionFailed)
        }
    }
}

// Start consuming a remote track
let remoteProducerId = "producer-id-to-subscribe-to"
let consumerId = "consumer-id-allocated-by-server"
let rtpParametersJson = "{ ... consumer rtpParameters ... }"

let consumer = try recvTransport.consume(
    id: consumerId,
    producerId: remoteProducerId,
    kind: "video",
    rtpParametersJson: rtpParametersJson,
    appDataJson: nil
)

// Retrieve the native WebRTC track (RTCMediaStreamTrack)
if let remoteTrack = consumer.track as? RTCMediaStreamTrack {
    // Add remoteTrack to your video renderer or UI view hierarchy
    print("Successfully obtained remote track: \(remoteTrack.kind)")
}
```

### 4. Connection State Monitoring

Monitor transport connection state changes:

```swift
sendTransport.setConnectionStateHandler { state in
    print("Send transport connection state changed: \(state)")
    // States: "new", "connecting", "connected", "failed", "disconnected", "closed"
}

recvTransport.setConnectionStateHandler { state in
    print("Receive transport connection state changed: \(state)")
}
```

## Codec Support

The native iOS integration supports the following media formats out of the box:
* **Audio**: Opus, PCMU, PCMA, and DTMF (`telephone-event`).
* **Video**: VP8, VP9, and H.264.
* **Resilience**: RTX, RED, and ULPFEC/FlexFEC.

## Platform Support

* **iOS & iPadOS**: Primary targets supporting full camera/mic capturing, screen-sharing, and background video processing.
* **macOS**: Exposes Swift wrapper interfaces and builds under safe SwiftPM package mode.

## Build and Validation Commands

To build and test the package in **Safe Mock Mode**:
```sh
swift build
swift test
```

To build and test the package in **Real Native Mode** (staged XCFrameworks required):
```sh
MEDIA_SFU_ENABLE_REAL_LIBMEDIASOUPCLIENT_BINDING=1 swift build
MEDIA_SFU_ENABLE_REAL_LIBMEDIASOUPCLIENT_BINDING=1 swift test
```
