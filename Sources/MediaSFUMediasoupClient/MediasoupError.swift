import Foundation

public enum MSCError: LocalizedError {
    case notLoaded
    case unsupportedTrackType
    case nativeOperationUnavailable(String)
    case invalidState(String)

    public var errorDescription: String? {
        switch self {
        case .notLoaded:
            return "The mediasoup device is not loaded yet."
        case .unsupportedTrackType:
            return "The provided media track type is not supported by the current native binding."
        case let .nativeOperationUnavailable(operation):
            return "Native operation unavailable: \(operation)."
        case let .invalidState(message):
            return message
        }
    }
}
