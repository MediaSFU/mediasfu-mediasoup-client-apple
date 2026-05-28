import Foundation

public enum MSCNativeBinaryStatus {
    public static let hasBundledWebRTC: Bool = {
        #if MSC_HAVE_WEBRTC_BINARY
        true
        #else
        false
        #endif
    }()

    public static let hasBundledLibmediasoupclient: Bool = {
        #if MSC_HAVE_LIBMEDIASOUPCLIENT_BINARY
        true
        #else
        false
        #endif
    }()

    public static let hasBundledNativeStack: Bool = hasBundledWebRTC && hasBundledLibmediasoupclient

    public static let summary: String = {
        switch (hasBundledWebRTC, hasBundledLibmediasoupclient) {
        case (true, true):
            return "Bundled WebRTC and libmediasoupclient XCFrameworks detected."
        case (true, false):
            return "Bundled WebRTC detected, but libmediasoupclient XCFramework is missing."
        case (false, true):
            return "Bundled libmediasoupclient detected, but WebRTC XCFramework is missing."
        case (false, false):
            return "No bundled native XCFrameworks detected; the package will use the stub-backed bridge path."
        }
    }()
}