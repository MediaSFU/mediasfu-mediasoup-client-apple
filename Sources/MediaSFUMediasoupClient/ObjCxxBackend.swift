import Foundation
import CLibmediasoupclient

#if canImport(WebRTC) && os(iOS) && MSC_HAVE_REAL_LIBMEDIASOUPCLIENT_BINDING
import WebRTC
#endif

final class MSCObjCxxNativeDeviceBackend: MSCNativeDeviceBackend {
    private let deviceHandle: MSCMediasoupDeviceHandle

    init(deviceHandle: MSCMediasoupDeviceHandle = MSCMediasoupDeviceHandle()) {
        self.deviceHandle = deviceHandle
    }

    var libraryVersion: String { deviceHandle.libraryVersion }

    func load(routerRtpCapabilitiesJson: String) throws {
        try deviceHandle.load(withRouterRtpCapabilitiesJson: routerRtpCapabilitiesJson)
    }

    func rtpCapabilitiesJson() throws -> String {
        try deviceHandle.rtpCapabilitiesJson()
    }

    func sctpCapabilitiesJson() throws -> String {
        try deviceHandle.sctpCapabilitiesJson()
    }

    func canProduce(kind: String) throws -> Bool {
        try deviceHandle.validateCanProduceKind(kind)
        return deviceHandle.canProduceValue(forKind: kind)
    }

    func createSendTransport(config: MSCTransportConfiguration) throws -> MSCNativeSendTransportBackend {
        let handle = try deviceHandle.createSendTransport(with: makeTransportConfiguration(config))
        return MSCObjCxxSendTransportBackend(handle: handle)
    }

    func createRecvTransport(config: MSCTransportConfiguration) throws -> MSCNativeRecvTransportBackend {
        let handle = try deviceHandle.createRecvTransport(with: makeTransportConfiguration(config))
        return MSCObjCxxRecvTransportBackend(handle: handle)
    }

#if canImport(WebRTC) && os(iOS) && MSC_HAVE_REAL_LIBMEDIASOUPCLIENT_BINDING
    func peerConnectionFactory() -> RTCPeerConnectionFactory? {
        deviceHandle.peerConnectionFactory()
    }
#endif

    private func makeTransportConfiguration(_ config: MSCTransportConfiguration) -> MSCMediasoupTransportConfiguration {
        MSCMediasoupTransportConfiguration(
            identifier: config.id,
            iceParametersJson: config.iceParametersJson,
            iceCandidatesJson: config.iceCandidatesJson,
            dtlsParametersJson: config.dtlsParametersJson,
            sctpParametersJson: config.sctpParametersJson,
            appDataJson: config.appDataJson
        )
    }
}

#if canImport(WebRTC) && os(iOS) && MSC_HAVE_REAL_LIBMEDIASOUPCLIENT_BINDING
extension MSCObjCxxNativeDeviceBackend: MSCPeerConnectionFactoryProvider {}
#endif

private final class MSCObjCxxSendTransportBackend: MSCNativeSendTransportBackend, MSCDefaultSendTransportTesting {
    private let handle: MSCSendTransportHandle

    init(handle: MSCSendTransportHandle) {
        self.handle = handle
    }

    var id: String { handle.identifier }
    var connectionState: String { handle.connectionState }
    var isClosed: Bool { handle.isClosed() }

    func close() {
        handle.close()
    }

    func getStatsJson() throws -> String {
        try handle.statsJson()
    }

    func restartIce(iceParametersJson: String) throws {
        try handle.restartIce(withIceParametersJson: iceParametersJson)
    }

    func updateIceServers(iceServersJson: String) throws {
        try handle.updateIceServers(withIceServersJson: iceServersJson)
    }

    func setConnectionStateHandler(_ handler: ((String) -> Void)?) {
        handle.setConnectionStateHandler(handler)
    }

    func setConnectHandler(_ handler: MSCConnectHandler?) {
        handle.setConnectHandler(handler)
    }

    func setProduceHandler(_ handler: MSCProduceHandler?) {
        handle.setProduceHandler(handler)
    }

    func setProduceDataHandler(_ handler: MSCProduceDataHandler?) {
        handle.setProduceDataHandler { sctpStreamParametersJson, label, protocolName, appDataJson, callback, errback in
            handler?(sctpStreamParametersJson, label, protocolName, appDataJson, callback, errback)
        }
    }

    func produce(track: MSCNativeTrack, config: MSCProduceConfiguration) throws -> MSCNativeProducerBackend {
        #if canImport(WebRTC) && os(iOS) && MSC_HAVE_REAL_LIBMEDIASOUPCLIENT_BINDING
        guard let rtcTrack = track as? RTCMediaStreamTrack else {
            throw MSCError.unsupportedTrackType
        }
        let nativeTrack: Any = rtcTrack
        #else
        let nativeTrack: Any = track
        #endif
        let producer = try handle.produce(
            withTrack: nativeTrack,
            options: MSCMediasoupProduceOptions(
                encodingsJson: config.encodingsJson,
                codecOptionsJson: config.codecOptionsJson,
                codecJson: config.codecJson,
                appDataJson: config.appDataJson
            )
        )
        return MSCObjCxxProducerBackend(handle: producer)
    }

    func produceData(config: MSCProduceDataConfiguration) throws -> MSCNativeDataProducerBackend {
        let handle = try handle.produceData(
            with: MSCMediasoupProduceDataOptions(
                label: config.label,
                protocol: config.protocolName,
                ordered: config.ordered,
                maxRetransmits: config.maxRetransmits.map(NSNumber.init(value:)),
                maxPacketLifeTime: config.maxPacketLifeTime.map(NSNumber.init(value:)),
                appDataJson: config.appDataJson
            )
        )
        return MSCObjCxxDataProducerBackend(handle: handle)
    }

    func simulateStateChange(_ newState: String) {
        handle.simulateStateChange(newState)
    }
}

private final class MSCObjCxxRecvTransportBackend: MSCNativeRecvTransportBackend, MSCDefaultRecvTransportTesting {
    private let handle: MSCRecvTransportHandle

    init(handle: MSCRecvTransportHandle) {
        self.handle = handle
    }

    var id: String { handle.identifier }
    var connectionState: String { handle.connectionState }
    var isClosed: Bool { handle.isClosed() }

    func close() {
        handle.close()
    }

    func getStatsJson() throws -> String {
        try handle.statsJson()
    }

    func restartIce(iceParametersJson: String) throws {
        try handle.restartIce(withIceParametersJson: iceParametersJson)
    }

    func updateIceServers(iceServersJson: String) throws {
        try handle.updateIceServers(withIceServersJson: iceServersJson)
    }

    func setConnectionStateHandler(_ handler: ((String) -> Void)?) {
        handle.setConnectionStateHandler(handler)
    }

    func setConnectHandler(_ handler: MSCConnectHandler?) {
        handle.setConnectHandler(handler)
    }

    func consume(config: MSCConsumeConfiguration) throws -> MSCNativeConsumerBackend {
        let consumer = try handle.consume(
            with: MSCMediasoupConsumeOptions(
                identifier: config.id,
                producerId: config.producerId,
                kind: config.kind,
                rtpParametersJson: config.rtpParametersJson,
                appDataJson: config.appDataJson
            )
        )
        return MSCObjCxxConsumerBackend(handle: consumer)
    }

    func consumeData(config: MSCConsumeDataConfiguration) throws -> MSCNativeDataConsumerBackend {
        let consumer = try handle.consumeData(
            with: MSCMediasoupConsumeDataOptions(
                identifier: config.id,
                dataProducerId: config.dataProducerId,
                streamId: UInt16(config.streamId),
                label: config.label,
                protocol: config.protocolName,
                appDataJson: config.appDataJson
            )
        )
        return MSCObjCxxDataConsumerBackend(handle: consumer)
    }

    func simulateStateChange(_ newState: String) {
        handle.simulateStateChange(newState)
    }
}

private final class MSCObjCxxProducerBackend: MSCNativeProducerBackend {
    private let handle: MSCMediasoupProducerHandle

    init(handle: MSCMediasoupProducerHandle) {
        self.handle = handle
    }

    var id: String { handle.identifier }
    var localId: String { handle.localId }
    var kind: String { handle.kind }
    var paused: Bool { handle.isPaused }
    var isClosed: Bool { handle.isClosed }
    var appDataJson: String { handle.appDataJson }
    var rtpParametersJson: String { handle.rtpParametersJson }
    var maxSpatialLayer: Int { Int(handle.maxSpatialLayer) }
    var track: MSCNativeTrack? { handle.track as? MSCNativeTrack }

    func close() {
        handle.close()
    }

    func pause() {
        handle.pause()
    }

    func resume() {
        handle.resume()
    }

    func getStatsJson() throws -> String {
        try handle.statsJson()
    }

    func replaceTrack(_ track: MSCNativeTrack) throws {
        #if canImport(WebRTC) && os(iOS) && MSC_HAVE_REAL_LIBMEDIASOUPCLIENT_BINDING
        guard let rtcTrack = track as? RTCMediaStreamTrack else {
            throw MSCError.unsupportedTrackType
        }
        let nativeTrack: Any = rtcTrack
        #else
        let nativeTrack: Any = track
        #endif
        try handle.replaceTrack(nativeTrack)
    }

    func setMaxSpatialLayer(_ spatialLayer: Int) throws {
        try handle.setMaxSpatialLayer(UInt(spatialLayer))
    }

    func setTransportCloseHandler(_ handler: (() -> Void)?) {
        handle.setTransportCloseHandler(handler)
    }
}

private final class MSCObjCxxConsumerBackend: MSCNativeConsumerBackend {
    private let handle: MSCMediasoupConsumerHandle

    init(handle: MSCMediasoupConsumerHandle) {
        self.handle = handle
    }

    var id: String { handle.identifier }
    var localId: String { handle.localId }
    var producerId: String { handle.producerId }
    var kind: String { handle.kind }
    var paused: Bool { handle.isPaused }
    var isClosed: Bool { handle.isClosed }
    var appDataJson: String { handle.appDataJson }
    var rtpParametersJson: String { handle.rtpParametersJson }
    var track: MSCNativeTrack? { handle.track as? MSCNativeTrack }

    func close() {
        handle.close()
    }

    func pause() {
        handle.pause()
    }

    func resume() {
        handle.resume()
    }

    func getStatsJson() throws -> String {
        try handle.statsJson()
    }

    func setTransportCloseHandler(_ handler: (() -> Void)?) {
        handle.setTransportCloseHandler(handler)
    }
}

private final class MSCObjCxxDataProducerBackend: MSCNativeDataProducerBackend {
    private let handle: MSCMediasoupDataProducerHandle

    init(handle: MSCMediasoupDataProducerHandle) {
        self.handle = handle
    }

    var id: String { handle.identifier }
    var localId: String { handle.localId }
    var sctpStreamParametersJson: String { handle.sctpStreamParametersJson }
    var readyState: String { handle.readyState }
    var label: String { handle.label }
    var protocolName: String { handle.protocolName }
    var bufferedAmount: UInt64 { handle.bufferedAmount }
    var appDataJson: String { handle.appDataJson }
    var isClosed: Bool { handle.isClosed }

    func close() {
        handle.close()
    }

    func send(data: Data, binary: Bool) {
        handle.send(data, binary: binary)
    }

    func setOpenHandler(_ handler: (() -> Void)?) {
        handle.setOpenHandler(handler)
    }

    func setCloseHandler(_ handler: (() -> Void)?) {
        handle.setCloseHandler(handler)
    }

    func setBufferedAmountChangeHandler(_ handler: ((UInt64) -> Void)?) {
        handle.setBufferedAmountChangeHandler { sentDataSize in
            handler?(sentDataSize)
        }
    }

    func setTransportCloseHandler(_ handler: (() -> Void)?) {
        handle.setTransportCloseHandler(handler)
    }
}

private final class MSCObjCxxDataConsumerBackend: MSCNativeDataConsumerBackend {
    private let handle: MSCMediasoupDataConsumerHandle

    init(handle: MSCMediasoupDataConsumerHandle) {
        self.handle = handle
    }

    var id: String { handle.identifier }
    var localId: String { handle.localId }
    var dataProducerId: String { handle.dataProducerId }
    var sctpStreamParametersJson: String { handle.sctpStreamParametersJson }
    var readyState: String { handle.readyState }
    var label: String { handle.label }
    var protocolName: String { handle.protocolName }
    var appDataJson: String { handle.appDataJson }
    var isClosed: Bool { handle.isClosed }

    func close() {
        handle.close()
    }

    func setStateHandler(_ handler: ((String) -> Void)?) {
        handle.setStateHandler(handler)
    }

    func setConnectingHandler(_ handler: (() -> Void)?) {
        handle.setConnectingHandler(handler)
    }

    func setOpenHandler(_ handler: (() -> Void)?) {
        handle.setOpenHandler(handler)
    }

    func setClosingHandler(_ handler: (() -> Void)?) {
        handle.setClosingHandler(handler)
    }

    func setCloseHandler(_ handler: (() -> Void)?) {
        handle.setCloseHandler(handler)
    }

    func setTransportCloseHandler(_ handler: (() -> Void)?) {
        handle.setTransportCloseHandler(handler)
    }

    func setMessageHandler(_ handler: ((Data, Bool) -> Void)?) {
        handle.setMessageHandler { data, binary in
            handler?(data, binary)
        }
    }
}