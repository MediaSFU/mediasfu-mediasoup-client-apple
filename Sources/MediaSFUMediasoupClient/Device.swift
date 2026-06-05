import Foundation
import CLibmediasoupclient

#if canImport(WebRTC) && os(iOS)
import WebRTC

// MSCNativeTrack is always a protocol so that both production RTCMediaStreamTrack
// objects and test fakes (e.g. FakeTrack) can conform without subclassing issues.
public protocol MSCNativeTrack: AnyObject {}
extension RTCMediaStreamTrack: MSCNativeTrack {}

#if MSC_HAVE_REAL_LIBMEDIASOUPCLIENT_BINDING
public protocol MSCPeerConnectionFactoryProvider: AnyObject {
    func peerConnectionFactory() -> RTCPeerConnectionFactory?
}
#endif

#else
public protocol MSCNativeTrack: AnyObject {}
#endif

public protocol MSCNativeTransport: AnyObject {
    var id: String { get }
    var connectionState: String { get }
    var isClosed: Bool { get }
    func close()
    func getStatsJson() throws -> String
    func restartIce(iceParametersJson: String) throws
    func updateIceServers(iceServersJson: String) throws
    func setConnectionStateHandler(_ handler: ((String) -> Void)?)
}

public protocol MSCSendTransportProtocol: MSCNativeTransport {
    func setConnectHandler(_ handler: MSCConnectHandler?)
    func setProduceHandler(_ handler: MSCProduceHandler?)
    func setProduceDataHandler(_ handler: MSCProduceDataHandler?)
    func produce(
        track: MSCNativeTrack,
        encodingsJson: String?,
        codecOptionsJson: String?,
        codecJson: String?,
        appDataJson: String?
    ) throws -> MSCProducer
    func produceData(
        label: String,
        protocolName: String,
        ordered: Bool,
        maxRetransmits: Int?,
        maxPacketLifeTime: Int?,
        appDataJson: String?
    ) throws -> MSCDataProducer
}

public protocol MSCRecvTransportProtocol: MSCNativeTransport {
    func setConnectHandler(_ handler: MSCConnectHandler?)
    func consume(id: String, producerId: String, kind: String, rtpParametersJson: String, appDataJson: String?) throws -> MSCConsumer
    func consumeData(
        id: String,
        dataProducerId: String,
        streamId: Int,
        label: String,
        protocolName: String,
        appDataJson: String?
    ) throws -> MSCDataConsumer
}

public typealias MSCConnectHandler = (_ dtlsParametersJson: String, _ callback: @escaping () -> Void, _ errback: @escaping (Error) -> Void) -> Void
public typealias MSCProduceHandler = (_ kind: String, _ rtpParametersJson: String, _ appDataJson: String?, _ callback: @escaping (String?) -> Void, _ errback: @escaping (Error) -> Void) -> Void
public typealias MSCProduceDataHandler = (_ sctpStreamParametersJson: String, _ label: String, _ protocolName: String, _ appDataJson: String?, _ callback: @escaping (String?) -> Void, _ errback: @escaping (Error) -> Void) -> Void

public final class MSCDevice {
    private let backend: MSCNativeDeviceBackend
    public let nativeIntegrationMode: MSCNativeIntegrationMode
    public private(set) var isLoaded = false
    public private(set) var routerRtpCapabilitiesJson: String?

    public init(backend: MSCNativeDeviceBackend = MSCDefaultNativeDeviceBackend()) {
        self.backend = backend
        self.nativeIntegrationMode = (backend as? MSCNativeBackendModeProviding)?.integrationMode ?? MSCNativeIntegrationStatus.currentMode
    }

    public func load(routerRtpCapabilitiesJson: String) throws {
        try backend.load(routerRtpCapabilitiesJson: routerRtpCapabilitiesJson)
        self.routerRtpCapabilitiesJson = routerRtpCapabilitiesJson
        isLoaded = true
    }

    public func createSendTransport(
        id: String,
        iceParametersJson: String,
        iceCandidatesJson: String,
        dtlsParametersJson: String,
        sctpParametersJson: String? = nil,
        appDataJson: String? = nil
    ) throws -> MSCSendTransport {
        try ensureLoaded()
        let config = MSCTransportConfiguration(
            id: id,
            iceParametersJson: iceParametersJson,
            iceCandidatesJson: iceCandidatesJson,
            dtlsParametersJson: dtlsParametersJson,
            sctpParametersJson: sctpParametersJson,
            appDataJson: appDataJson
        )
        return MSCSendTransport(
            backend: try backend.createSendTransport(config: config),
            configuration: config
        )
    }

    public func createRecvTransport(
        id: String,
        iceParametersJson: String,
        iceCandidatesJson: String,
        dtlsParametersJson: String,
        sctpParametersJson: String? = nil,
        appDataJson: String? = nil
    ) throws -> MSCRecvTransport {
        try ensureLoaded()
        let config = MSCTransportConfiguration(
            id: id,
            iceParametersJson: iceParametersJson,
            iceCandidatesJson: iceCandidatesJson,
            dtlsParametersJson: dtlsParametersJson,
            sctpParametersJson: sctpParametersJson,
            appDataJson: appDataJson
        )
        return MSCRecvTransport(
            backend: try backend.createRecvTransport(config: config),
            configuration: config
        )
    }

    public func rtpCapabilitiesJson() throws -> String {
        try ensureLoaded()
        return try backend.rtpCapabilitiesJson()
    }

    public func sctpCapabilitiesJson() throws -> String {
        try ensureLoaded()
        return try backend.sctpCapabilitiesJson()
    }

    public func canProduce(kind: String) throws -> Bool {
        try ensureLoaded()
        return try backend.canProduce(kind: kind)
    }

    public func nativeLibraryVersion() -> String {
        backend.libraryVersion
    }

    public func nativeStackSnapshot() -> MSCNativeStackSnapshot {
        MSCNativeStackSnapshot.current(libraryVersion: nativeLibraryVersion())
    }

    public static func currentNativeStackSnapshot() -> MSCNativeStackSnapshot {
        MSCNativeStackSnapshot.current()
    }

#if canImport(WebRTC) && os(iOS) && MSC_HAVE_REAL_LIBMEDIASOUPCLIENT_BINDING
    public func peerConnectionFactory() -> RTCPeerConnectionFactory? {
        (backend as? MSCPeerConnectionFactoryProvider)?.peerConnectionFactory()
    }
#endif

    private func ensureLoaded() throws {
        guard isLoaded else {
            throw MSCError.notLoaded
        }
    }
}
