import Foundation

public final class MSCSendTransport: MSCSendTransportProtocol {
    private let backend: MSCNativeSendTransportBackend
    public let id: String
    public var connectionState: String { backend.connectionState }
    public let iceParametersJson: String
    public let iceCandidatesJson: String
    public let dtlsParametersJson: String
    public let sctpParametersJson: String?
    public let appDataJson: String?

    init(
        backend: MSCNativeSendTransportBackend,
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

    public func setProduceHandler(_ handler: MSCProduceHandler?) {
        backend.setProduceHandler(handler)
    }

    public func setProduceDataHandler(_ handler: MSCProduceDataHandler?) {
        backend.setProduceDataHandler(handler)
    }

    public func produce(
        track: MSCNativeTrack,
        encodingsJson: String? = nil,
        codecOptionsJson: String? = nil,
        codecJson: String? = nil,
        appDataJson: String? = nil
    ) throws -> MSCProducer {
        let producerBackend = try backend.produce(
            track: track,
            config: MSCProduceConfiguration(
                encodingsJson: encodingsJson,
                codecOptionsJson: codecOptionsJson,
                codecJson: codecJson,
                appDataJson: appDataJson
            )
        )
        return MSCProducer(backend: producerBackend)
    }

    public func produceData(
        label: String = "",
        protocolName: String = "",
        ordered: Bool = true,
        maxRetransmits: Int? = nil,
        maxPacketLifeTime: Int? = nil,
        appDataJson: String? = nil
    ) throws -> MSCDataProducer {
        let backend = try backend.produceData(
            config: MSCProduceDataConfiguration(
                label: label,
                protocolName: protocolName,
                ordered: ordered,
                maxRetransmits: maxRetransmits,
                maxPacketLifeTime: maxPacketLifeTime,
                appDataJson: appDataJson
            )
        )
        return MSCDataProducer(backend: backend)
    }

    public func simulateStateChange(_ newState: String) {
        if let backend = backend as? MSCDefaultSendTransportTesting {
            backend.simulateStateChange(newState)
        }
    }
}

protocol MSCDefaultSendTransportTesting {
    func simulateStateChange(_ newState: String)
}
