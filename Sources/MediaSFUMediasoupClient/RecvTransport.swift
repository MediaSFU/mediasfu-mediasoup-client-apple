import Foundation

public final class MSCRecvTransport: MSCRecvTransportProtocol {
    private let backend: MSCNativeRecvTransportBackend
    public let id: String
    public var connectionState: String { backend.connectionState }
    public let iceParametersJson: String
    public let iceCandidatesJson: String
    public let dtlsParametersJson: String
    public let sctpParametersJson: String?
    public let appDataJson: String?

    init(
        backend: MSCNativeRecvTransportBackend,
        configuration: MSCTransportConfiguration
    ) {
        self.backend = backend
        self.id = backend.id
        self.iceParametersJson = configuration.iceParametersJson
        self.iceCandidatesJson = configuration.iceCandidatesJson
        self.dtlsParametersJson = configuration.dtlsParametersJson
        self.sctpParametersJson = configuration.sctpParametersJson
        self.appDataJson = configuration.appDataJson
    }

    public var isClosed: Bool { backend.isClosed }

    public func close() {
        backend.close()
    }

    public func getStatsJson() throws -> String {
        try backend.getStatsJson()
    }

    public func restartIce(iceParametersJson: String) throws {
        try backend.restartIce(iceParametersJson: iceParametersJson)
    }

    public func updateIceServers(iceServersJson: String) throws {
        try backend.updateIceServers(iceServersJson: iceServersJson)
    }

    public func setConnectionStateHandler(_ handler: ((String) -> Void)?) {
        backend.setConnectionStateHandler(handler)
    }

    public func setConnectHandler(_ handler: MSCConnectHandler?) {
        backend.setConnectHandler(handler)
    }

    public func consume(id: String, producerId: String, kind: String, rtpParametersJson: String, appDataJson: String? = nil) throws -> MSCConsumer {
        let consumerBackend = try backend.consume(
            config: MSCConsumeConfiguration(
                id: id,
                producerId: producerId,
                kind: kind,
                rtpParametersJson: rtpParametersJson,
                appDataJson: appDataJson
            )
        )
        return MSCConsumer(backend: consumerBackend)
    }

    public func consumeData(
        id: String,
        dataProducerId: String,
        streamId: Int,
        label: String,
        protocolName: String = "",
        appDataJson: String? = nil
    ) throws -> MSCDataConsumer {
        let backend = try backend.consumeData(
            config: MSCConsumeDataConfiguration(
                id: id,
                dataProducerId: dataProducerId,
                streamId: streamId,
                label: label,
                protocolName: protocolName,
                appDataJson: appDataJson
            )
        )
        return MSCDataConsumer(backend: backend)
    }

    public func simulateStateChange(_ newState: String) {
        if let backend = backend as? MSCDefaultRecvTransportTesting {
            backend.simulateStateChange(newState)
        }
    }
}

protocol MSCDefaultRecvTransportTesting {
    func simulateStateChange(_ newState: String)
}
