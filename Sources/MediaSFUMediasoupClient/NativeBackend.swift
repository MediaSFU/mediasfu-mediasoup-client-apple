import Foundation
import CLibmediasoupclient

#if canImport(WebRTC) && os(iOS) && MSC_HAVE_REAL_LIBMEDIASOUPCLIENT_BINDING
import WebRTC
#endif

public struct MSCTransportConfiguration: Sendable {
    public let id: String
    public let iceParametersJson: String
    public let iceCandidatesJson: String
    public let dtlsParametersJson: String
    public let sctpParametersJson: String?
    public let appDataJson: String?

    public init(
        id: String,
        iceParametersJson: String,
        iceCandidatesJson: String,
        dtlsParametersJson: String,
        sctpParametersJson: String? = nil,
        appDataJson: String? = nil
    ) {
        self.id = id
        self.iceParametersJson = iceParametersJson
        self.iceCandidatesJson = iceCandidatesJson
        self.dtlsParametersJson = dtlsParametersJson
        self.sctpParametersJson = sctpParametersJson
        self.appDataJson = appDataJson
    }
}

public struct MSCProduceConfiguration: Sendable {
    public let encodingsJson: String?
    public let codecOptionsJson: String?
    public let codecJson: String?
    public let appDataJson: String?

    public init(
        encodingsJson: String? = nil,
        codecOptionsJson: String? = nil,
        codecJson: String? = nil,
        appDataJson: String? = nil
    ) {
        self.encodingsJson = encodingsJson
        self.codecOptionsJson = codecOptionsJson
        self.codecJson = codecJson
        self.appDataJson = appDataJson
    }
}

public struct MSCConsumeConfiguration: Sendable {
    public let id: String
    public let producerId: String
    public let kind: String
    public let rtpParametersJson: String
    public let appDataJson: String?

    public init(id: String, producerId: String, kind: String, rtpParametersJson: String, appDataJson: String? = nil) {
        self.id = id
        self.producerId = producerId
        self.kind = kind
        self.rtpParametersJson = rtpParametersJson
        self.appDataJson = appDataJson
    }
}

public struct MSCProduceDataConfiguration: Sendable {
    public let label: String
    public let protocolName: String
    public let ordered: Bool
    public let maxRetransmits: Int?
    public let maxPacketLifeTime: Int?
    public let appDataJson: String?

    public init(
        label: String = "",
        protocolName: String = "",
        ordered: Bool = true,
        maxRetransmits: Int? = nil,
        maxPacketLifeTime: Int? = nil,
        appDataJson: String? = nil
    ) {
        self.label = label
        self.protocolName = protocolName
        self.ordered = ordered
        self.maxRetransmits = maxRetransmits
        self.maxPacketLifeTime = maxPacketLifeTime
        self.appDataJson = appDataJson
    }
}

public struct MSCConsumeDataConfiguration: Sendable {
    public let id: String
    public let dataProducerId: String
    public let streamId: Int
    public let label: String
    public let protocolName: String
    public let appDataJson: String?

    public init(
        id: String,
        dataProducerId: String,
        streamId: Int,
        label: String,
        protocolName: String = "",
        appDataJson: String? = nil
    ) {
        self.id = id
        self.dataProducerId = dataProducerId
        self.streamId = streamId
        self.label = label
        self.protocolName = protocolName
        self.appDataJson = appDataJson
    }
}

public protocol MSCNativeDeviceBackend: AnyObject {
    var libraryVersion: String { get }
    func load(routerRtpCapabilitiesJson: String) throws
    func rtpCapabilitiesJson() throws -> String
    func sctpCapabilitiesJson() throws -> String
    func canProduce(kind: String) throws -> Bool
    func createSendTransport(config: MSCTransportConfiguration) throws -> MSCNativeSendTransportBackend
    func createRecvTransport(config: MSCTransportConfiguration) throws -> MSCNativeRecvTransportBackend
}

public protocol MSCNativeTransportBackend: AnyObject {
    var id: String { get }
    var connectionState: String { get }
    var isClosed: Bool { get }
    func close()
    func getStatsJson() throws -> String
    func restartIce(iceParametersJson: String) throws
    func updateIceServers(iceServersJson: String) throws
    func setConnectionStateHandler(_ handler: ((String) -> Void)?)
}

public protocol MSCNativeSendTransportBackend: MSCNativeTransportBackend {
    func setConnectHandler(_ handler: MSCConnectHandler?)
    func setProduceHandler(_ handler: MSCProduceHandler?)
    func setProduceDataHandler(_ handler: MSCProduceDataHandler?)
    func produce(track: MSCNativeTrack, config: MSCProduceConfiguration) throws -> MSCNativeProducerBackend
    func produceData(config: MSCProduceDataConfiguration) throws -> MSCNativeDataProducerBackend
}

public protocol MSCNativeRecvTransportBackend: MSCNativeTransportBackend {
    func setConnectHandler(_ handler: MSCConnectHandler?)
    func consume(config: MSCConsumeConfiguration) throws -> MSCNativeConsumerBackend
    func consumeData(config: MSCConsumeDataConfiguration) throws -> MSCNativeDataConsumerBackend
}

public protocol MSCNativeProducerBackend: AnyObject {
    var id: String { get }
    var localId: String { get }
    var kind: String { get }
    var paused: Bool { get }
    var isClosed: Bool { get }
    var appDataJson: String { get }
    var rtpParametersJson: String { get }
    var maxSpatialLayer: Int { get }
    var track: MSCNativeTrack? { get }
    func close()
    func pause()
    func resume()
    func getStatsJson() throws -> String
    func replaceTrack(_ track: MSCNativeTrack) throws
    func setMaxSpatialLayer(_ spatialLayer: Int) throws
    func setTransportCloseHandler(_ handler: (() -> Void)?)
}

public protocol MSCNativeConsumerBackend: AnyObject {
    var id: String { get }
    var localId: String { get }
    var producerId: String { get }
    var kind: String { get }
    var paused: Bool { get }
    var isClosed: Bool { get }
    var appDataJson: String { get }
    var rtpParametersJson: String { get }
    var track: MSCNativeTrack? { get }
    func close()
    func pause()
    func resume()
    func getStatsJson() throws -> String
    func setTransportCloseHandler(_ handler: (() -> Void)?)
}

public protocol MSCNativeDataProducerBackend: AnyObject {
    var id: String { get }
    var localId: String { get }
    var sctpStreamParametersJson: String { get }
    var readyState: String { get }
    var label: String { get }
    var protocolName: String { get }
    var bufferedAmount: UInt64 { get }
    var appDataJson: String { get }
    var isClosed: Bool { get }
    func close()
    func send(data: Data, binary: Bool)
    func setOpenHandler(_ handler: (() -> Void)?)
    func setCloseHandler(_ handler: (() -> Void)?)
    func setBufferedAmountChangeHandler(_ handler: ((UInt64) -> Void)?)
    func setTransportCloseHandler(_ handler: (() -> Void)?)
}

public protocol MSCNativeDataConsumerBackend: AnyObject {
    var id: String { get }
    var localId: String { get }
    var dataProducerId: String { get }
    var sctpStreamParametersJson: String { get }
    var readyState: String { get }
    var label: String { get }
    var protocolName: String { get }
    var appDataJson: String { get }
    var isClosed: Bool { get }
    func close()
    func setStateHandler(_ handler: ((String) -> Void)?)
    func setConnectingHandler(_ handler: (() -> Void)?)
    func setOpenHandler(_ handler: (() -> Void)?)
    func setClosingHandler(_ handler: (() -> Void)?)
    func setCloseHandler(_ handler: (() -> Void)?)
    func setTransportCloseHandler(_ handler: (() -> Void)?)
    func setMessageHandler(_ handler: ((Data, Bool) -> Void)?)
}

public final class MSCDefaultNativeDeviceBackend: MSCNativeDeviceBackend {
    private let backend: MSCNativeDeviceBackend
    public let integrationMode: MSCNativeIntegrationMode

    public init(deviceHandle: MSCMediasoupDeviceHandle = MSCMediasoupDeviceHandle()) {
        let resolved = MSCNativeBackendFactory.makeDefaultDeviceBackend(deviceHandle: deviceHandle)
        self.backend = resolved.backend
        self.integrationMode = resolved.mode
    }

    public func load(routerRtpCapabilitiesJson: String) throws {
        try backend.load(routerRtpCapabilitiesJson: routerRtpCapabilitiesJson)
    }

    public func rtpCapabilitiesJson() throws -> String {
        try backend.rtpCapabilitiesJson()
    }

    public func sctpCapabilitiesJson() throws -> String {
        try backend.sctpCapabilitiesJson()
    }

    public func canProduce(kind: String) throws -> Bool {
        try backend.canProduce(kind: kind)
    }

    public func createSendTransport(config: MSCTransportConfiguration) throws -> MSCNativeSendTransportBackend {
        try backend.createSendTransport(config: config)
    }

    public func createRecvTransport(config: MSCTransportConfiguration) throws -> MSCNativeRecvTransportBackend {
        try backend.createRecvTransport(config: config)
    }

    public var libraryVersion: String { backend.libraryVersion }
}

extension MSCDefaultNativeDeviceBackend: MSCNativeBackendModeProviding {}

#if canImport(WebRTC) && os(iOS) && MSC_HAVE_REAL_LIBMEDIASOUPCLIENT_BINDING
extension MSCDefaultNativeDeviceBackend: MSCPeerConnectionFactoryProvider {
    public func peerConnectionFactory() -> RTCPeerConnectionFactory? {
        (backend as? MSCPeerConnectionFactoryProvider)?.peerConnectionFactory()
    }
}
#endif

enum MSCNativeBackendFactory {
    struct Resolution {
        let backend: MSCNativeDeviceBackend
        let mode: MSCNativeIntegrationMode
    }

    static func makeDefaultDeviceBackend(deviceHandle: MSCMediasoupDeviceHandle) -> Resolution {
        if let provider = MSCNativeBindingRegistry.provider {
            return Resolution(
                backend: provider.makeDeviceBackend(deviceHandle: deviceHandle),
                mode: .fullyBundledNative
            )
        }

        switch MSCNativeIntegrationStatus.currentMode {
        case .stubBacked:
            return Resolution(
                backend: MSCObjCxxNativeDeviceBackend(deviceHandle: deviceHandle),
                mode: .stubBacked
            )
        case .bundledArtifactsPendingBinding:
            return Resolution(
                backend: MSCObjCxxNativeDeviceBackend(deviceHandle: deviceHandle),
                mode: .bundledArtifactsPendingBinding
            )
        case .fullyBundledNative:
            return Resolution(
                backend: MSCObjCxxNativeDeviceBackend(deviceHandle: deviceHandle),
                mode: .fullyBundledNative
            )
        }
    }
}