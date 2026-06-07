// swift-tools-version: 5.10
import PackageDescription

let package = Package(
    name: "MediaSFUMediasoupClient",
    platforms: [
        .iOS(.v15)
    ],
    products: [
        .library(
            name: "MediaSFUMediasoupClient",
            targets: ["MediaSFUMediasoupClientBinary", "WebRTCBinary"]
        ),
        .library(
            name: "WebRTCBinary",
            targets: ["WebRTCBinary"]
        )
    ],
    targets: [
        .binaryTarget(
            name: "MediaSFUMediasoupClientBinary",
            url: "https://github.com/MediaSFU/mediasfu-mediasoup-client-apple/releases/download/0.1.3/MediaSFUMediasoupClient.xcframework.zip",
            checksum: "bbe639fd35f62dd0e463181da0391d2f9d272a840c226036b64ba40ef9358360"
        ),
        .binaryTarget(
            name: "WebRTCBinary",
            url: "https://github.com/MediaSFU/mediasfu-mediasoup-client-apple/releases/download/0.1.3/WebRTC.xcframework.zip",
            checksum: "9a953753bff1ba833a83df639225ac723ae5e4c7a28b42735dedbdd8471e2946"
        )
    ]
)
