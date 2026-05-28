import Foundation

#if canImport(WebRTC) && os(iOS) && MSC_HAVE_REAL_LIBMEDIASOUPCLIENT_BINDING
import WebRTC

public extension RTCMediaStreamTrack {
    var mscKind: String {
        kind
    }
}
#endif
