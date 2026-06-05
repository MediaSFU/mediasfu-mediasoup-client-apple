import XCTest
@testable import MediaSFUMediasoupClient
import CLibmediasoupclient
#if canImport(WebRTC) && os(iOS) && MSC_HAVE_REAL_LIBMEDIASOUPCLIENT_BINDING
import WebRTC
#endif

final class DeviceTests: XCTestCase {
    override func tearDown() {
        MSCNativeBindingRegistry.reset()
        super.tearDown()
    }

    func testDefaultDeviceReportsIntegrationMode() {
        let device = MSCDevice()

        XCTAssertEqual(device.nativeIntegrationMode, MSCNativeIntegrationStatus.currentMode)
    }

    func testInstalledProviderPromotesIntegrationMode() throws {
        let provider = FakeBindingProvider()
        MSCNativeBindingRegistry.install(provider)

        let device = MSCDevice()
        try device.load(routerRtpCapabilitiesJson: "{}")

        XCTAssertEqual(device.nativeIntegrationMode, .fullyBundledNative)
        XCTAssertEqual(MSCNativeIntegrationStatus.currentMode, .fullyBundledNative)

        let send = try device.createSendTransport(
            id: "provider-send",
            iceParametersJson: "{}",
            iceCandidatesJson: "[]",
            dtlsParametersJson: "{}"
        )

        XCTAssertEqual(send.id, "provider-send")
        XCTAssertEqual(provider.makeBackendCallCount, 1)
    }

    func testDeviceLoadsAndCreatesTransports() throws {
        let device = MSCDevice()
        try device.load(routerRtpCapabilitiesJson: "{}")

        let send = try device.createSendTransport(
            id: "send-1",
            iceParametersJson: "{}",
            iceCandidatesJson: "[]",
            dtlsParametersJson: "{}"
        )
        let recv = try device.createRecvTransport(
            id: "recv-1",
            iceParametersJson: "{}",
            iceCandidatesJson: "[]",
            dtlsParametersJson: "{}"
        )

        XCTAssertEqual(send.id, "send-1")
        XCTAssertEqual(recv.id, "recv-1")
        XCTAssertEqual(device.nativeLibraryVersion(), "stub-0.1")
    }

    func testCapabilityQueriesForwardToBackend() throws {
        let backend = FakeDeviceBackend()
        let device = MSCDevice(backend: backend)

        try device.load(routerRtpCapabilitiesJson: "{\"codecs\":[]}")

        XCTAssertEqual(try device.rtpCapabilitiesJson(), "{\"caps\":true}")
        XCTAssertEqual(try device.sctpCapabilitiesJson(), "{\"numStreams\":{}}")
        XCTAssertTrue(try device.canProduce(kind: "audio"))
        XCTAssertFalse(try device.canProduce(kind: "video"))
    }

    func testProducerAndConsumerMetadataForwardFromBackend() throws {
        let backend = FakeDeviceBackend()
        let device = MSCDevice(backend: backend)
        try device.load(routerRtpCapabilitiesJson: "{}")

        let sendTransport = try device.createSendTransport(
            id: "send-meta",
            iceParametersJson: "{}",
            iceCandidatesJson: "[]",
            dtlsParametersJson: "{}"
        )
        let recvTransport = try device.createRecvTransport(
            id: "recv-meta",
            iceParametersJson: "{}",
            iceCandidatesJson: "[]",
            dtlsParametersJson: "{}"
        )

        let producer = try sendTransport.produce(track: FakeTrack(), encodingsJson: "[]", appDataJson: "{\"role\":\"cam\"}")
        let consumer = try recvTransport.consume(id: "consumer-123", producerId: "producer-123", kind: "video", rtpParametersJson: "{}", appDataJson: "{\"sink\":true}")

        XCTAssertEqual(producer.localId, "producer-local")
        XCTAssertEqual(producer.appDataJson, "{\"source\":true}")
        XCTAssertEqual(producer.rtpParametersJson, "{\"codecs\":[]}")
        XCTAssertEqual(producer.maxSpatialLayer, 2)
        XCTAssertEqual(try producer.getStatsJson(), "{\"type\":\"producer\"}")

        XCTAssertEqual(consumer.localId, "consumer-local")
        XCTAssertEqual(consumer.producerId, "producer-remote")
        XCTAssertEqual(consumer.appDataJson, "{\"sink\":true}")
        XCTAssertEqual(consumer.rtpParametersJson, "{\"encodings\":[]}")
        XCTAssertEqual(try consumer.getStatsJson(), "{\"type\":\"consumer\"}")
    }

    func testDataProducerAndConsumerForwardFromBackend() throws {
        let backend = FakeDeviceBackend()
        let device = MSCDevice(backend: backend)
        try device.load(routerRtpCapabilitiesJson: "{}")

        let sendTransport = try device.createSendTransport(
            id: "send-data",
            iceParametersJson: "{}",
            iceCandidatesJson: "[]",
            dtlsParametersJson: "{}"
        )
        let recvTransport = try device.createRecvTransport(
            id: "recv-data",
            iceParametersJson: "{}",
            iceCandidatesJson: "[]",
            dtlsParametersJson: "{}"
        )

        let dataProducer = try sendTransport.produceData(label: "chat", protocolName: "json", ordered: true, maxRetransmits: nil, maxPacketLifeTime: nil, appDataJson: "{\"channel\":1}")
        let dataConsumer = try recvTransport.consumeData(id: "dc-1", dataProducerId: "dp-1", streamId: 7, label: "chat", protocolName: "json", appDataJson: "{\"channel\":1}")

        XCTAssertEqual(dataProducer.localId, "data-producer-local")
        XCTAssertEqual(dataProducer.protocolName, "json")
        XCTAssertEqual(dataProducer.appDataJson, "{\"channel\":1}")

        XCTAssertEqual(dataConsumer.localId, "data-consumer-local")
        XCTAssertEqual(dataConsumer.dataProducerId, "dp-1")
        XCTAssertEqual(dataConsumer.protocolName, "json")
        XCTAssertEqual(dataConsumer.appDataJson, "{\"channel\":1}")
    }

    func testLoadRejectsEmptyCapabilities() {
        let device = MSCDevice()

        XCTAssertThrowsError(try device.load(routerRtpCapabilitiesJson: "   "))
    }

    func testNativeStatusSummaryIsConsistent() {
        switch MSCNativeIntegrationStatus.currentMode {
        case .stubBacked:
            XCTAssertFalse(MSCNativeBinaryStatus.hasBundledNativeStack)
            XCTAssertTrue(MSCNativeIntegrationStatus.summary.contains("Stub-backed"))
        case .bundledArtifactsPendingBinding:
            XCTAssertTrue(MSCNativeBinaryStatus.hasBundledNativeStack)
            XCTAssertFalse(MSCNativeIntegrationStatus.hasConcreteNativeBinding)
            XCTAssertTrue(MSCNativeIntegrationStatus.summary.contains("not active"))
        case .fullyBundledNative:
            XCTAssertTrue(MSCNativeBinaryStatus.hasBundledNativeStack)
            XCTAssertTrue(MSCNativeIntegrationStatus.hasConcreteNativeBinding)
            XCTAssertTrue(MSCNativeIntegrationStatus.summary.contains("active"))
        }
    }

    func testCompileTimeNativeBindingIsPlatformScoped() {
        // The ObjC++ backend compiles for both iOS and macOS.
        // When MSC_HAVE_REAL_LIBMEDIASOUPCLIENT_BINDING is defined and the native
        // binaries are bundled, hasCompileTimeNativeBinding will be true on macOS
        // as well (used for macOS-hosted test runs with the full stack).
        // Verify that the value is consistent with the binary presence and integration mode.
        if MSCNativeIntegrationStatus.hasCompileTimeNativeBinding {
            // If compile-time binding is active, the mode should not be stub-backed.
            XCTAssertNotEqual(MSCNativeIntegrationStatus.currentMode, .stubBacked)
        } else {
            // If compile-time binding is not active, concrete binding requires an
            // installed runtime provider.
            if !MSCNativeIntegrationStatus.hasInstalledNativeBindingProvider {
                XCTAssertFalse(MSCNativeIntegrationStatus.hasConcreteNativeBinding)
            }
        }
    }

    func testCurrentNativeStackSnapshotReflectsStaticStatus() {
        let snapshot = MSCDevice.currentNativeStackSnapshot()

        XCTAssertEqual(snapshot.hasBundledWebRTC, MSCNativeBinaryStatus.hasBundledWebRTC)
        XCTAssertEqual(snapshot.hasBundledLibmediasoupclient, MSCNativeBinaryStatus.hasBundledLibmediasoupclient)
        XCTAssertEqual(snapshot.hasBundledNativeStack, MSCNativeBinaryStatus.hasBundledNativeStack)
        XCTAssertEqual(snapshot.hasCompileTimeNativeBinding, MSCNativeIntegrationStatus.hasCompileTimeNativeBinding)
        XCTAssertEqual(snapshot.hasInstalledNativeBindingProvider, MSCNativeIntegrationStatus.hasInstalledNativeBindingProvider)
        XCTAssertEqual(snapshot.hasConcreteNativeBinding, MSCNativeIntegrationStatus.hasConcreteNativeBinding)
        XCTAssertEqual(snapshot.integrationMode, MSCNativeIntegrationStatus.currentMode)
        XCTAssertEqual(snapshot.binarySummary, MSCNativeBinaryStatus.summary)
        XCTAssertEqual(snapshot.integrationSummary, MSCNativeIntegrationStatus.summary)
        XCTAssertNil(snapshot.libraryVersion)
    }

    func testDeviceNativeStackSnapshotIncludesLibraryVersion() throws {
        let device = MSCDevice()
        try device.load(routerRtpCapabilitiesJson: "{}")

        let snapshot = device.nativeStackSnapshot()

        XCTAssertEqual(snapshot.integrationMode, device.nativeIntegrationMode)
        XCTAssertEqual(snapshot.libraryVersion, device.nativeLibraryVersion())
        XCTAssertFalse((snapshot.libraryVersion ?? "").isEmpty)
    }

#if canImport(WebRTC) && os(iOS) && MSC_HAVE_REAL_LIBMEDIASOUPCLIENT_BINDING
    func testPeerConnectionFactoryAdvertisesVP9WhenRuntimeSupportsIt() throws {
        guard MSCNativeIntegrationStatus.hasCompileTimeNativeBinding else {
            throw XCTSkip("Compile-time native binding is not active in this test environment.")
        }

        let handle = MSCMediasoupDeviceHandle()
        guard let peerConnectionFactory = handle.peerConnectionFactory() else {
            XCTFail("Expected a peer connection factory from the native device handle.")
            return
        }

        let senderCodecs = Set(peerConnectionFactory
            .rtpSenderCapabilities(forKind: "video")
            .codecs
            .map { $0.name.uppercased() })
        let receiverCodecs = Set(peerConnectionFactory
            .rtpReceiverCapabilities(forKind: "video")
            .codecs
            .map { $0.name.uppercased() })

        if RTCVideoEncoderVP9.isSupported() {
            XCTAssertTrue(senderCodecs.contains("VP9"))
        }
        if RTCVideoDecoderVP9.isSupported() {
            XCTAssertTrue(receiverCodecs.contains("VP9"))
        }
    }
#endif
}

private final class FakeBindingProvider: MSCNativeBindingProvider {
    private(set) var makeBackendCallCount = 0

    func makeDeviceBackend(deviceHandle: MSCMediasoupDeviceHandle) -> MSCNativeDeviceBackend {
        makeBackendCallCount += 1
        return FakeDeviceBackend()
    }
}

private final class FakeDeviceBackend: MSCNativeDeviceBackend {
    private var loaded = false

    var libraryVersion: String { "fake-provider-1.0" }

    func load(routerRtpCapabilitiesJson: String) throws {
        loaded = true
    }

    func rtpCapabilitiesJson() throws -> String {
        "{\"caps\":true}"
    }

    func sctpCapabilitiesJson() throws -> String {
        "{\"numStreams\":{}}"
    }

    func canProduce(kind: String) throws -> Bool {
        kind == "audio"
    }

    func createSendTransport(config: MSCTransportConfiguration) throws -> MSCNativeSendTransportBackend {
        FakeSendTransportBackend(id: config.id)
    }

    func createRecvTransport(config: MSCTransportConfiguration) throws -> MSCNativeRecvTransportBackend {
        FakeRecvTransportBackend(id: config.id)
    }
}

private final class FakeSendTransportBackend: MSCNativeSendTransportBackend {
    let id: String
    var connectionState: String = "new"
    var isClosed: Bool = false
    private(set) var lastRestartIceJson: String?
    private(set) var lastIceServersJson: String?

    init(id: String) {
        self.id = id
    }

    func close() {
        connectionState = "closed"
        isClosed = true
    }

    func getStatsJson() throws -> String {
        "{\"type\":\"transport\"}"
    }

    func restartIce(iceParametersJson: String) throws {
        lastRestartIceJson = iceParametersJson
    }

    func updateIceServers(iceServersJson: String) throws {
        lastIceServersJson = iceServersJson
    }

    func setConnectionStateHandler(_ handler: ((String) -> Void)?) {
        handler?(connectionState)
    }

    func setConnectHandler(_ handler: MSCConnectHandler?) {}

    func setProduceHandler(_ handler: MSCProduceHandler?) {}

    func setProduceDataHandler(_ handler: MSCProduceDataHandler?) {}

    func produce(track: MSCNativeTrack, config: MSCProduceConfiguration) throws -> MSCNativeProducerBackend {
        FakeProducerBackend(track: track)
    }

    func produceData(config: MSCProduceDataConfiguration) throws -> MSCNativeDataProducerBackend {
        FakeDataProducerBackend(label: config.label, protocolName: config.protocolName, appDataJson: config.appDataJson ?? "{}")
    }
}

private final class FakeRecvTransportBackend: MSCNativeRecvTransportBackend {
    let id: String
    var connectionState: String = "new"
    var isClosed: Bool = false
    private(set) var lastRestartIceJson: String?
    private(set) var lastIceServersJson: String?

    init(id: String) {
        self.id = id
    }

    func close() {
        connectionState = "closed"
        isClosed = true
    }

    func getStatsJson() throws -> String {
        "{\"type\":\"transport\"}"
    }

    func restartIce(iceParametersJson: String) throws {
        lastRestartIceJson = iceParametersJson
    }

    func updateIceServers(iceServersJson: String) throws {
        lastIceServersJson = iceServersJson
    }

    func setConnectionStateHandler(_ handler: ((String) -> Void)?) {
        handler?(connectionState)
    }

    func setConnectHandler(_ handler: MSCConnectHandler?) {}

    func consume(config: MSCConsumeConfiguration) throws -> MSCNativeConsumerBackend {
        FakeConsumerBackend(id: config.id, kind: config.kind, appDataJson: config.appDataJson ?? "{}")
    }

    func consumeData(config: MSCConsumeDataConfiguration) throws -> MSCNativeDataConsumerBackend {
        FakeDataConsumerBackend(id: config.id, dataProducerId: config.dataProducerId, label: config.label, protocolName: config.protocolName, appDataJson: config.appDataJson ?? "{}")
    }
}

private final class FakeProducerBackend: MSCNativeProducerBackend {
    let id: String = "fake-producer"
    let localId: String = "producer-local"
    let kind: String = "video"
    var paused: Bool = false
    var isClosed: Bool = false
    var appDataJson: String = "{\"source\":true}"
    var rtpParametersJson: String = "{\"codecs\":[]}"
    var maxSpatialLayer: Int = 2
    var track: MSCNativeTrack?

    init(track: MSCNativeTrack?) {
        self.track = track
    }

    func close() {
        isClosed = true
        paused = true
        track = nil
    }

    func pause() {
        paused = true
    }

    func resume() {
        paused = false
    }

    func getStatsJson() throws -> String {
        "{\"type\":\"producer\"}"
    }

    func replaceTrack(_ track: MSCNativeTrack) throws {
        self.track = track
    }

    func setMaxSpatialLayer(_ spatialLayer: Int) throws {
        maxSpatialLayer = spatialLayer
    }

    func setTransportCloseHandler(_ handler: (() -> Void)?) {}
}

private final class FakeConsumerBackend: MSCNativeConsumerBackend {
    let id: String
    let localId: String = "consumer-local"
    let producerId: String = "producer-remote"
    let kind: String
    var paused: Bool = false
    var isClosed: Bool = false
    let appDataJson: String
    var rtpParametersJson: String = "{\"encodings\":[]}"
    var track: MSCNativeTrack? = nil

    init(id: String, kind: String, appDataJson: String) {
        self.id = id
        self.kind = kind
        self.appDataJson = appDataJson
    }

    func close() {
        isClosed = true
        paused = true
    }

    func pause() {
        paused = true
    }

    func resume() {
        paused = false
    }

    func getStatsJson() throws -> String {
        "{\"type\":\"consumer\"}"
    }

    func setTransportCloseHandler(_ handler: (() -> Void)?) {}
}

private final class FakeDataProducerBackend: MSCNativeDataProducerBackend {
    let id: String = "data-producer-1"
    let localId: String = "data-producer-local"
    let sctpStreamParametersJson: String = "{\"streamId\":7}"
    var readyState: String = "open"
    let label: String
    let protocolName: String
    var bufferedAmount: UInt64 = 0
    let appDataJson: String
    var isClosed: Bool = false

    init(label: String, protocolName: String, appDataJson: String) {
        self.label = label
        self.protocolName = protocolName
        self.appDataJson = appDataJson
    }

    func close() {
        isClosed = true
        readyState = "closed"
    }

    func send(data: Data, binary: Bool) {
        bufferedAmount += UInt64(data.count)
    }

    func setOpenHandler(_ handler: (() -> Void)?) {}
    func setCloseHandler(_ handler: (() -> Void)?) {}
    func setBufferedAmountChangeHandler(_ handler: ((UInt64) -> Void)?) {}
    func setTransportCloseHandler(_ handler: (() -> Void)?) {}
}

private final class FakeDataConsumerBackend: MSCNativeDataConsumerBackend {
    let id: String
    let localId: String = "data-consumer-local"
    let dataProducerId: String
    let sctpStreamParametersJson: String = "{\"streamId\":7}"
    var readyState: String = "open"
    let label: String
    let protocolName: String
    let appDataJson: String
    var isClosed: Bool = false

    init(id: String, dataProducerId: String, label: String, protocolName: String, appDataJson: String) {
        self.id = id
        self.dataProducerId = dataProducerId
        self.label = label
        self.protocolName = protocolName
        self.appDataJson = appDataJson
    }

    func close() {
        isClosed = true
        readyState = "closed"
    }

    func setStateHandler(_ handler: ((String) -> Void)?) {}
    func setConnectingHandler(_ handler: (() -> Void)?) {}
    func setOpenHandler(_ handler: (() -> Void)?) {}
    func setClosingHandler(_ handler: (() -> Void)?) {}
    func setCloseHandler(_ handler: (() -> Void)?) {}
    func setTransportCloseHandler(_ handler: (() -> Void)?) {}
    func setMessageHandler(_ handler: ((Data, Bool) -> Void)?) {}
}

private final class FakeTrack: MSCNativeTrack {}
