// swift-tools-version: 5.10
import PackageDescription
import Foundation

let fileManager = FileManager.default
let packageRoot = URL(fileURLWithPath: #filePath).deletingLastPathComponent()
let frameworksRoot = packageRoot.appendingPathComponent("Frameworks")

func frameworkExists(_ name: String) -> Bool {
    let frameworkPath = frameworksRoot.appendingPathComponent(name)
    let infoPlistPath = frameworkPath.appendingPathComponent("Info.plist").path
    return fileManager.fileExists(atPath: frameworkPath.path)
        && fileManager.fileExists(atPath: infoPlistPath)
}

func firstHeadersPath(inXCFramework name: String) -> String? {
    let xcframeworkPath = frameworksRoot.appendingPathComponent(name)
    guard let entries = try? fileManager.contentsOfDirectory(at: xcframeworkPath, includingPropertiesForKeys: nil) else {
        return nil
    }

    for entry in entries.sorted(by: { $0.lastPathComponent < $1.lastPathComponent }) {
        let headersPath = entry.appendingPathComponent("Headers").path
        if fileManager.fileExists(atPath: headersPath) {
            return headersPath
        }
    }

    return nil
}

let hasWebRTCBinary = frameworkExists("WebRTC.xcframework")
let hasLibmediasoupClientBinary = frameworkExists("libmediasoupclient.xcframework")
let enableRealLibmediasoupBinding = ProcessInfo.processInfo.environment["MEDIA_SFU_ENABLE_REAL_LIBMEDIASOUPCLIENT_BINDING"] == "1"
let stagedWebRTCSources = packageRoot
    .deletingLastPathComponent()
    .appendingPathComponent(".native-src/webrtc-ios-full/src")
let stagedAbseilSources = stagedWebRTCSources
    .appendingPathComponent("third_party/abseil-cpp")
let stagedLibmediasoupclientSources = packageRoot
    .deletingLastPathComponent()
    .appendingPathComponent("mediasfu-mediasoup-client-android/mediasoup-client/deps/libmediasoupclient")

var clibDependencies: [Target.Dependency] = []
var wrapperDependencies: [Target.Dependency] = ["CLibmediasoupclient"]
var testDependencies: [Target.Dependency] = ["MediaSFUMediasoupClient"]
var targets: [Target] = []
var products: [Product] = []
var clibCSettings: [CSetting] = []
var clibCxxSettings: [CXXSetting] = []
var wrapperSwiftSettings: [SwiftSetting] = []
var wrapperLinkerSettings: [LinkerSetting] = []
var testLinkerSettings: [LinkerSetting] = []
var clibUnsafeCxxFlags: [String] = []

products.append(
    .library(
        name: "MediaSFUMediasoupClient",
        targets: ["MediaSFUMediasoupClient", "CLibmediasoupclient"]
    )
)

if hasWebRTCBinary {
    clibDependencies.append("WebRTCBinary")
    wrapperDependencies.append("WebRTCBinary")
    testDependencies.append("WebRTCBinary")
    wrapperLinkerSettings.append(.linkedFramework("WebRTC"))
    testLinkerSettings.append(.linkedFramework("WebRTC"))
    clibCSettings.append(.define("MSC_HAVE_WEBRTC_BINARY", to: "1"))
    clibCxxSettings.append(.define("MSC_HAVE_WEBRTC_BINARY", to: "1"))
    clibCSettings.append(.define("WEBRTC_POSIX", to: "1"))
    clibCxxSettings.append(.define("WEBRTC_POSIX", to: "1"))
    clibCSettings.append(.define("WEBRTC_MAC", to: "1"))
    clibCxxSettings.append(.define("WEBRTC_MAC", to: "1"))
    wrapperSwiftSettings.append(.define("MSC_HAVE_WEBRTC_BINARY"))

}

if hasLibmediasoupClientBinary {
    clibCSettings.append(.define("MSC_HAVE_LIBMEDIASOUPCLIENT_BINARY", to: "1"))
    clibCxxSettings.append(.define("MSC_HAVE_LIBMEDIASOUPCLIENT_BINARY", to: "1"))
    wrapperSwiftSettings.append(.define("MSC_HAVE_LIBMEDIASOUPCLIENT_BINARY"))

}

if hasWebRTCBinary && hasLibmediasoupClientBinary && enableRealLibmediasoupBinding {
    clibDependencies.append("LibMediasoupClientBinary")
    wrapperDependencies.append("LibMediasoupClientBinary")
    clibCSettings.append(.define("MSC_HAVE_REAL_LIBMEDIASOUPCLIENT_BINDING", to: "1"))
    clibCxxSettings.append(.define("MSC_HAVE_REAL_LIBMEDIASOUPCLIENT_BINDING", to: "1"))
    wrapperSwiftSettings.append(.define("MSC_HAVE_REAL_LIBMEDIASOUPCLIENT_BINDING"))
    wrapperLinkerSettings.append(.linkedLibrary("c++"))
    wrapperLinkerSettings.append(.linkedFramework("VideoToolbox"))

    let webRTCSourceCandidates = [
        ProcessInfo.processInfo.environment["WEBRTC_SRC_ROOT"],
        stagedWebRTCSources.path
    ].compactMap { candidate -> String? in
        guard let candidate else {
            return nil
        }

        return fileManager.fileExists(atPath: candidate) ? candidate : nil
    }

    if let webRTCSourceRoot = webRTCSourceCandidates.first {
        let webRTCSourceURL = URL(fileURLWithPath: webRTCSourceRoot)
        let libcxxConfigRoot = webRTCSourceURL
            .appendingPathComponent("buildtools/third_party/libc++")
            .path
        let libcxxIncludeRoot = webRTCSourceURL
            .appendingPathComponent("third_party/libc++/src/include")
            .path
        let libcxxAbiIncludeRoot = webRTCSourceURL
            .appendingPathComponent("third_party/libc++abi/src/include")
            .path

        if fileManager.fileExists(atPath: libcxxConfigRoot)
            && fileManager.fileExists(atPath: libcxxIncludeRoot)
            && fileManager.fileExists(atPath: libcxxAbiIncludeRoot) {
            clibUnsafeCxxFlags.append(contentsOf: [
                "-nostdinc++",
                "-isystem", libcxxIncludeRoot,
                "-isystem", libcxxAbiIncludeRoot,
                "-I", libcxxConfigRoot,
                "-D_LIBCPP_HARDENING_MODE=_LIBCPP_HARDENING_MODE_EXTENSIVE",
                "-D_LIBCPP_DISABLE_VISIBILITY_ANNOTATIONS",
                "-D_LIBCXXABI_DISABLE_VISIBILITY_ANNOTATIONS",
                "-D_LIBCPP_INSTRUMENTED_WITH_ASAN=0"
            ])
        }

        clibUnsafeCxxFlags.append(contentsOf: ["-I", webRTCSourceRoot])

        let abseilRoot = ProcessInfo.processInfo.environment["WEBRTC_ABSEIL_ROOT"]
            ?? stagedAbseilSources.path
        if fileManager.fileExists(atPath: abseilRoot) {
            clibUnsafeCxxFlags.append(contentsOf: ["-I", abseilRoot])
        }
    }

    let libmediasoupHeaders = firstHeadersPath(inXCFramework: "libmediasoupclient.xcframework")
        ?? frameworksRoot
            .appendingPathComponent("libmediasoupclient.xcframework")
            .appendingPathComponent("ios-arm64")
            .appendingPathComponent("Headers")
            .path
    clibUnsafeCxxFlags.append(contentsOf: ["-I", libmediasoupHeaders])

    let libmediasoupSourceCandidates = [
        ProcessInfo.processInfo.environment["LIBMEDIASOUPCLIENT_SRC_ROOT"],
        stagedLibmediasoupclientSources.path
    ].compactMap { candidate -> String? in
        guard let candidate else {
            return nil
        }

        return fileManager.fileExists(atPath: candidate) ? candidate : nil
    }

    if let libmediasoupSourceRoot = libmediasoupSourceCandidates.first {
        let libsdptransformHeaders = URL(fileURLWithPath: libmediasoupSourceRoot)
            .appendingPathComponent("deps/libsdptransform/include")
            .path
        if fileManager.fileExists(atPath: libsdptransformHeaders) {
            clibUnsafeCxxFlags.append(contentsOf: ["-I", libsdptransformHeaders])
        }
    }
}

targets.append(
    .target(
        name: "CLibmediasoupclient",
        dependencies: clibDependencies,
        path: "Sources/CLibmediasoupclient",
        exclude: ["mediasoupclient_wrapper.m"],
        publicHeadersPath: "include",
        cSettings: clibCSettings,
        cxxSettings: clibCxxSettings + (clibUnsafeCxxFlags.isEmpty ? [] : [.unsafeFlags(clibUnsafeCxxFlags)])
    )
)

targets.append(
    .target(
        name: "MediaSFUMediasoupClient",
        dependencies: wrapperDependencies,
        path: "Sources/MediaSFUMediasoupClient",
        swiftSettings: wrapperSwiftSettings,
        linkerSettings: wrapperLinkerSettings
    )
)

targets.append(
    .testTarget(
        name: "MediaSFUMediasoupClientTests",
        dependencies: testDependencies,
        path: "Tests/MediaSFUMediasoupClientTests",
        linkerSettings: testLinkerSettings
    )
)

if hasWebRTCBinary {
    targets.append(
        .binaryTarget(
            name: "WebRTCBinary",
            path: "Frameworks/WebRTC.xcframework"
        )
    )

    products.append(
        .library(
            name: "WebRTCBinary",
            targets: ["WebRTCBinary"]
        )
    )
}

if hasLibmediasoupClientBinary && enableRealLibmediasoupBinding {
    targets.append(
        .binaryTarget(
            name: "LibMediasoupClientBinary",
            path: "Frameworks/libmediasoupclient.xcframework"
        )
    )
}

let package = Package(
    name: "MediaSFUMediasoupClient",
    platforms: [
        .iOS(.v15),
        .macOS(.v13)
    ],
    products: products,
    targets: targets,
    cxxLanguageStandard: .gnucxx20
)
