import Foundation

public final class MSCConsumer {
    private let backend: MSCNativeConsumerBackend
    public var id: String { backend.id }
    public var localId: String { backend.localId }
    public var producerId: String { backend.producerId }
    public var kind: String { backend.kind }
    public var track: MSCNativeTrack? { backend.track }
    public var paused: Bool { backend.paused }
    public var isClosed: Bool { backend.isClosed }
    public var appDataJson: String { backend.appDataJson }
    public var rtpParametersJson: String { backend.rtpParametersJson }

    init(backend: MSCNativeConsumerBackend) {
        self.backend = backend
    }

    public func close() {
        backend.close()
    }

    public func pause() {
        backend.pause()
    }

    public func resume() {
        backend.resume()
    }

    public func getStatsJson() throws -> String {
        try backend.getStatsJson()
    }

    public func setTransportCloseHandler(_ handler: (() -> Void)?) {
        backend.setTransportCloseHandler(handler)
    }
}
