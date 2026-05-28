import Foundation

public final class MSCProducer {
    private let backend: MSCNativeProducerBackend
    public var id: String { backend.id }
    public var localId: String { backend.localId }
    public var kind: String { backend.kind }
    public var paused: Bool { backend.paused }
    public var isClosed: Bool { backend.isClosed }
    public var appDataJson: String { backend.appDataJson }
    public var rtpParametersJson: String { backend.rtpParametersJson }
    public var maxSpatialLayer: Int { backend.maxSpatialLayer }
    public var track: MSCNativeTrack? { backend.track }

    init(backend: MSCNativeProducerBackend) {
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

    public func replaceTrack(_ track: MSCNativeTrack) throws {
        try backend.replaceTrack(track)
    }

    public func setMaxSpatialLayer(_ spatialLayer: Int) throws {
        try backend.setMaxSpatialLayer(spatialLayer)
    }

    public func setTransportCloseHandler(_ handler: (() -> Void)?) {
        backend.setTransportCloseHandler(handler)
    }
}
