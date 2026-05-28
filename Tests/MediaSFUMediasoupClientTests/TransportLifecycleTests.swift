import XCTest
@testable import MediaSFUMediasoupClient

final class TransportLifecycleTests: XCTestCase {
    func testStateHandlerReceivesUpdates() {
        let transport = try! MSCDevice().createLoadedSendTransportForTesting()

        var observed: [String] = []
        transport.setConnectionStateHandler { observed.append($0) }

        transport.simulateStateChange("connecting")
        transport.close()

        XCTAssertEqual(observed, ["connecting", "closed"])
    }

    func testProduceInvokesConnectAndProduceHandlers() throws {
        let device = MSCDevice()
        try device.load(routerRtpCapabilitiesJson: "{}")
        let transport = try device.createSendTransport(
            id: "send-produce",
            iceParametersJson: "{}",
            iceCandidatesJson: "[]",
            dtlsParametersJson: "{\"fingerprints\":[]}",
            appDataJson: "{\"source\":\"camera\"}"
        )

        let fakeTrack = FakeTrack()
        var connectDtls = ""
        var produceKind = ""
        var produceAppData: String?

        transport.setConnectHandler { dtlsJson, callback, _ in
            connectDtls = dtlsJson
            callback()
        }
        transport.setProduceHandler { kind, _, appDataJson, callback, _ in
            produceKind = kind
            produceAppData = appDataJson
            callback("producer-123")
        }

        let producer = try transport.produce(track: fakeTrack, encodingsJson: "[]", appDataJson: "{\"source\":\"camera\"}")

        XCTAssertEqual(connectDtls, "{\"fingerprints\":[]}")
        XCTAssertEqual(produceKind, "video")
        XCTAssertEqual(produceAppData, "{\"source\":\"camera\"}")
        XCTAssertEqual(producer.id, "producer-123")
        XCTAssertEqual(transport.connectionState, "connected")
    }

    func testProduceForwardsCodecInputsToBackend() throws {
        let backend = ControllableFakeDeviceBackend()
        let device = MSCDevice(backend: backend)
        try device.load(routerRtpCapabilitiesJson: "{}")

        let transport = try device.createSendTransport(
            id: "send-codec-forward",
            iceParametersJson: "{}",
            iceCandidatesJson: "[]",
            dtlsParametersJson: "{}"
        )

        _ = try transport.produce(
            track: FakeTrack(),
            encodingsJson: "[]",
            codecOptionsJson: "{\"videoGoogleStartBitrate\":1000}",
            codecJson: "{\"mimeType\":\"video/VP8\"}",
            appDataJson: "{\"source\":\"camera\"}"
        )

        XCTAssertEqual(backend.sendBackend.lastProduceConfig?.encodingsJson, "[]")
        XCTAssertEqual(backend.sendBackend.lastProduceConfig?.codecOptionsJson, "{\"videoGoogleStartBitrate\":1000}")
        XCTAssertEqual(backend.sendBackend.lastProduceConfig?.codecJson, "{\"mimeType\":\"video/VP8\"}")
        XCTAssertEqual(backend.sendBackend.lastProduceConfig?.appDataJson, "{\"source\":\"camera\"}")
    }

    func testConsumeTransitionsTransportToConnected() throws {
        let device = MSCDevice()
        try device.load(routerRtpCapabilitiesJson: "{}")
        let transport = try device.createRecvTransport(
            id: "recv-consume",
            iceParametersJson: "{}",
            iceCandidatesJson: "[]",
            dtlsParametersJson: "{\"role\":\"auto\"}"
        )

        var observedStates: [String] = []
        transport.setConnectionStateHandler { observedStates.append($0) }
        transport.setConnectHandler { _, callback, _ in callback() }

        let consumer = try transport.consume(
            id: "consumer-1",
            producerId: "producer-1",
            kind: "audio",
            rtpParametersJson: "{}"
        )

        XCTAssertEqual(consumer.id, "consumer-1")
        XCTAssertEqual(observedStates, ["connecting", "connected"])
        XCTAssertEqual(transport.connectionState, "connected")
    }

    func testTransportStatsAndControlForwardToBackend() throws {
        let backend = ControllableFakeDeviceBackend()
        let device = MSCDevice(backend: backend)
        try device.load(routerRtpCapabilitiesJson: "{}")

        let sendTransport = try device.createSendTransport(
            id: "send-stats",
            iceParametersJson: "{}",
            iceCandidatesJson: "[]",
            dtlsParametersJson: "{}"
        )

        XCTAssertFalse(sendTransport.isClosed)
        XCTAssertEqual(try sendTransport.getStatsJson(), "{\"type\":\"send\"}")

        try sendTransport.restartIce(iceParametersJson: "{\"usernameFragment\":\"u\"}")
        try sendTransport.updateIceServers(iceServersJson: "[{\"urls\":[\"turn:example.com\"]}]")

        XCTAssertEqual(backend.sendBackend.lastRestartIceJson, "{\"usernameFragment\":\"u\"}")
        XCTAssertEqual(backend.sendBackend.lastIceServersJson, "[{\"urls\":[\"turn:example.com\"]}]")

        sendTransport.close()
        XCTAssertTrue(sendTransport.isClosed)
    }

    func testDataProducerAndConsumerHandlersForwardToBackend() throws {
        let backend = ControllableFakeDeviceBackend()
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

        let dataProducer = try sendTransport.produceData(label: "chat", protocolName: "json", ordered: true, maxRetransmits: nil, maxPacketLifeTime: nil, appDataJson: "{}")
        let dataConsumer = try recvTransport.consumeData(id: "dc-1", dataProducerId: "dp-1", streamId: 3, label: "chat", protocolName: "json", appDataJson: "{}")

        var didOpen = false
        var didClose = false
        var bufferedChanges: [UInt64] = []
        var states: [String] = []
        var messages: [(Data, Bool)] = []

        dataProducer.setOpenHandler { didOpen = true }
        dataProducer.setCloseHandler { didClose = true }
        dataProducer.setBufferedAmountChangeHandler { bufferedChanges.append($0) }
        dataConsumer.setStateHandler { states.append($0) }
        dataConsumer.setMessageHandler { data, binary in messages.append((data, binary)) }

        backend.sendDataBackend.fireOpen()
        dataProducer.send(data: Data([1, 2, 3]), binary: true)
        backend.sendDataBackend.fireBufferedAmountChange(3)
        backend.recvDataBackend.fireState("open")
        backend.recvDataBackend.fireMessage(Data([9, 8]), binary: false)
        backend.sendDataBackend.fireClose()

        XCTAssertTrue(didOpen)
        XCTAssertTrue(didClose)
        XCTAssertEqual(bufferedChanges, [3])
        XCTAssertEqual(states, ["open"])
        XCTAssertEqual(messages.first?.0, Data([9, 8]))
        XCTAssertEqual(messages.first?.1, false)
    }

    func testLifecycleHandlersForwardToBackend() throws {
        let backend = ControllableFakeDeviceBackend()
        let device = MSCDevice(backend: backend)
        try device.load(routerRtpCapabilitiesJson: "{}")

        let sendTransport = try device.createSendTransport(
            id: "send-life",
            iceParametersJson: "{}",
            iceCandidatesJson: "[]",
            dtlsParametersJson: "{}"
        )
        let recvTransport = try device.createRecvTransport(
            id: "recv-life",
            iceParametersJson: "{}",
            iceCandidatesJson: "[]",
            dtlsParametersJson: "{}"
        )

        let producer = try sendTransport.produce(track: FakeTrack(), encodingsJson: "[]", appDataJson: "{}")
        let consumer = try recvTransport.consume(id: "consumer-1", producerId: "producer-1", kind: "video", rtpParametersJson: "{}")
        let dataProducer = try sendTransport.produceData(label: "chat", protocolName: "json", ordered: true, maxRetransmits: nil, maxPacketLifeTime: nil, appDataJson: "{}")
        let dataConsumer = try recvTransport.consumeData(id: "dc-1", dataProducerId: "dp-1", streamId: 3, label: "chat", protocolName: "json", appDataJson: "{}")

        var producerTransportClosed = false
        var consumerTransportClosed = false
        var dataProducerTransportClosed = false
        var dataConsumerConnecting = false
        var dataConsumerOpen = false
        var dataConsumerClosing = false
        var dataConsumerClosed = false
        var dataConsumerTransportClosed = false

        producer.setTransportCloseHandler { producerTransportClosed = true }
        consumer.setTransportCloseHandler { consumerTransportClosed = true }
        dataProducer.setTransportCloseHandler { dataProducerTransportClosed = true }
        dataConsumer.setConnectingHandler { dataConsumerConnecting = true }
        dataConsumer.setOpenHandler { dataConsumerOpen = true }
        dataConsumer.setClosingHandler { dataConsumerClosing = true }
        dataConsumer.setCloseHandler { dataConsumerClosed = true }
        dataConsumer.setTransportCloseHandler { dataConsumerTransportClosed = true }

        backend.sendBackend.lastProducerBackend?.fireTransportClose()
        backend.recvBackend.lastConsumerBackend?.fireTransportClose()
        backend.sendDataBackend.fireTransportClose()
        backend.recvDataBackend.fireState("connecting")
        backend.recvDataBackend.fireState("open")
        backend.recvDataBackend.fireState("closing")
        backend.recvDataBackend.fireState("closed")
        backend.recvDataBackend.fireTransportClose()

        XCTAssertTrue(producerTransportClosed)
        XCTAssertTrue(consumerTransportClosed)
        XCTAssertTrue(dataProducerTransportClosed)
        XCTAssertTrue(dataConsumerConnecting)
        XCTAssertTrue(dataConsumerOpen)
        XCTAssertTrue(dataConsumerClosing)
        XCTAssertTrue(dataConsumerClosed)
        XCTAssertTrue(dataConsumerTransportClosed)
    }
}

private extension MSCDevice {
    func createLoadedSendTransportForTesting() throws -> MSCSendTransport {
        try load(routerRtpCapabilitiesJson: "{}")
        return try createSendTransport(
            id: "send-1",
            iceParametersJson: "{}",
            iceCandidatesJson: "[]",
            dtlsParametersJson: "{}"
        )
    }
}

private final class FakeTrack: MSCNativeTrack {}

private final class ControllableFakeDeviceBackend: MSCNativeDeviceBackend {
    let sendDataBackend = ControllableFakeDataProducerBackend()
    let recvDataBackend = ControllableFakeDataConsumerBackend()
    lazy var sendBackend = ControllableFakeSendTransportBackend(id: "send-stats", dataBackend: sendDataBackend)
    lazy var recvBackend = ControllableFakeRecvTransportBackend(id: "recv-stats", dataBackend: recvDataBackend)

    var libraryVersion: String { "controllable-1.0" }

    func load(routerRtpCapabilitiesJson: String) throws {}
    func rtpCapabilitiesJson() throws -> String { "{}" }
    func sctpCapabilitiesJson() throws -> String { "{}" }
    func canProduce(kind: String) throws -> Bool { true }

    func createSendTransport(config: MSCTransportConfiguration) throws -> MSCNativeSendTransportBackend {
        sendBackend.assignedId = config.id
        return sendBackend
    }

    func createRecvTransport(config: MSCTransportConfiguration) throws -> MSCNativeRecvTransportBackend {
        recvBackend.assignedId = config.id
        return recvBackend
    }
}

private final class ControllableFakeSendTransportBackend: MSCNativeSendTransportBackend {
    var assignedId: String
    var connectionState: String = "new"
    var isClosed: Bool = false
    private(set) var lastRestartIceJson: String?
    private(set) var lastIceServersJson: String?
    private(set) var lastProduceConfig: MSCProduceConfiguration?
    private(set) var lastProducerBackend: ControllableFakeProducerBackend?
    private var produceDataHandler: MSCProduceDataHandler?
    private let dataBackend: ControllableFakeDataProducerBackend

    init(id: String, dataBackend: ControllableFakeDataProducerBackend) {
        self.assignedId = id
        self.dataBackend = dataBackend
    }

    var id: String { assignedId }

    func close() {
        isClosed = true
        connectionState = "closed"
    }

    func getStatsJson() throws -> String { "{\"type\":\"send\"}" }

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
    func setProduceDataHandler(_ handler: MSCProduceDataHandler?) { produceDataHandler = handler }
    func produce(track: MSCNativeTrack, config: MSCProduceConfiguration) throws -> MSCNativeProducerBackend {
        lastProduceConfig = config
        let backend = ControllableFakeProducerBackend(track: track)
        lastProducerBackend = backend
        return backend
    }

    func produceData(config: MSCProduceDataConfiguration) throws -> MSCNativeDataProducerBackend {
        dataBackend.configure(label: config.label, protocolName: config.protocolName, appDataJson: config.appDataJson ?? "{}")
        return dataBackend
    }
}

private final class ControllableFakeRecvTransportBackend: MSCNativeRecvTransportBackend {
    var assignedId: String
    var connectionState: String = "new"
    var isClosed: Bool = false
    private(set) var lastRestartIceJson: String?
    private(set) var lastIceServersJson: String?
    private(set) var lastConsumerBackend: ControllableFakeConsumerBackend?
    private let dataBackend: ControllableFakeDataConsumerBackend

    init(id: String, dataBackend: ControllableFakeDataConsumerBackend) {
        self.assignedId = id
        self.dataBackend = dataBackend
    }

    var id: String { assignedId }

    func close() {
        isClosed = true
        connectionState = "closed"
    }

    func getStatsJson() throws -> String { "{\"type\":\"recv\"}" }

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
        let backend = ControllableFakeConsumerBackend(id: config.id, kind: config.kind, producerId: config.producerId, appDataJson: config.appDataJson ?? "{}")
        lastConsumerBackend = backend
        return backend
    }

    func consumeData(config: MSCConsumeDataConfiguration) throws -> MSCNativeDataConsumerBackend {
        dataBackend.configure(id: config.id, dataProducerId: config.dataProducerId, label: config.label, protocolName: config.protocolName, appDataJson: config.appDataJson ?? "{}")
        return dataBackend
    }
}

private final class ControllableFakeProducerBackend: MSCNativeProducerBackend {
    let id: String = "producer-1"
    let localId: String = "producer-local"
    let kind: String = "video"
    var paused: Bool = false
    var isClosed: Bool = false
    var appDataJson: String = "{}"
    var rtpParametersJson: String = "{}"
    var maxSpatialLayer: Int = 0
    var track: MSCNativeTrack?
    private var transportCloseHandler: (() -> Void)?

    init(track: MSCNativeTrack?) {
        self.track = track
    }

    func close() { isClosed = true; paused = true; track = nil }
    func pause() { paused = true }
    func resume() { paused = false }
    func getStatsJson() throws -> String { "{\"type\":\"producer\"}" }
    func replaceTrack(_ track: MSCNativeTrack) throws { self.track = track }
    func setMaxSpatialLayer(_ spatialLayer: Int) throws { maxSpatialLayer = spatialLayer }
    func setTransportCloseHandler(_ handler: (() -> Void)?) { transportCloseHandler = handler }
    func fireTransportClose() { isClosed = true; paused = true; transportCloseHandler?() }
}

private final class ControllableFakeConsumerBackend: MSCNativeConsumerBackend {
    let id: String
    let localId: String = "consumer-local"
    let producerId: String
    let kind: String
    var paused: Bool = false
    var isClosed: Bool = false
    let appDataJson: String
    var rtpParametersJson: String = "{}"
    var track: MSCNativeTrack? = nil
    private var transportCloseHandler: (() -> Void)?

    init(id: String, kind: String, producerId: String, appDataJson: String) {
        self.id = id
        self.kind = kind
        self.producerId = producerId
        self.appDataJson = appDataJson
    }

    func close() { isClosed = true; paused = true }
    func pause() { paused = true }
    func resume() { paused = false }
    func getStatsJson() throws -> String { "{\"type\":\"consumer\"}" }
    func setTransportCloseHandler(_ handler: (() -> Void)?) { transportCloseHandler = handler }
    func fireTransportClose() { isClosed = true; paused = true; transportCloseHandler?() }
}

private final class ControllableFakeDataProducerBackend: MSCNativeDataProducerBackend {
    let id: String = "dp-1"
    let localId: String = "dp-local"
    let sctpStreamParametersJson: String = "{\"streamId\":3}"
    var readyState: String = "connecting"
    private(set) var label: String
    private(set) var protocolName: String
    var bufferedAmount: UInt64 = 0
    private(set) var appDataJson: String
    var isClosed: Bool = false
    private var openHandler: (() -> Void)?
    private var closeHandler: (() -> Void)?
    private var bufferedAmountHandler: ((UInt64) -> Void)?
    private var transportCloseHandler: (() -> Void)?

    init(label: String = "chat", protocolName: String = "json", appDataJson: String = "{}") {
        self.label = label
        self.protocolName = protocolName
        self.appDataJson = appDataJson
    }

    func configure(label: String, protocolName: String, appDataJson: String) {
        self.label = label
        self.protocolName = protocolName
        self.appDataJson = appDataJson
        self.bufferedAmount = 0
        self.readyState = "connecting"
        self.isClosed = false
    }

    func close() { isClosed = true; readyState = "closed" }
    func send(data: Data, binary: Bool) { bufferedAmount += UInt64(data.count) }
    func setOpenHandler(_ handler: (() -> Void)?) { openHandler = handler }
    func setCloseHandler(_ handler: (() -> Void)?) { closeHandler = handler }
    func setBufferedAmountChangeHandler(_ handler: ((UInt64) -> Void)?) { bufferedAmountHandler = handler }
    func setTransportCloseHandler(_ handler: (() -> Void)?) { transportCloseHandler = handler }

    func fireOpen() { readyState = "open"; openHandler?() }
    func fireClose() { readyState = "closed"; isClosed = true; closeHandler?() }
    func fireBufferedAmountChange(_ sentDataSize: UInt64) { bufferedAmount = sentDataSize; bufferedAmountHandler?(sentDataSize) }
    func fireTransportClose() { readyState = "closed"; isClosed = true; transportCloseHandler?() }
}

private final class ControllableFakeDataConsumerBackend: MSCNativeDataConsumerBackend {
    private(set) var id: String
    let localId: String = "dc-local"
    private(set) var dataProducerId: String
    let sctpStreamParametersJson: String = "{\"streamId\":3}"
    var readyState: String = "connecting"
    private(set) var label: String
    private(set) var protocolName: String
    private(set) var appDataJson: String
    var isClosed: Bool = false
    private var stateHandler: ((String) -> Void)?
    private var connectingHandler: (() -> Void)?
    private var openHandler: (() -> Void)?
    private var closingHandler: (() -> Void)?
    private var closeHandler: (() -> Void)?
    private var transportCloseHandler: (() -> Void)?
    private var messageHandler: ((Data, Bool) -> Void)?

    init(id: String = "dc-1", dataProducerId: String = "dp-1", label: String = "chat", protocolName: String = "json", appDataJson: String = "{}") {
        self.id = id
        self.dataProducerId = dataProducerId
        self.label = label
        self.protocolName = protocolName
        self.appDataJson = appDataJson
    }

    func configure(id: String, dataProducerId: String, label: String, protocolName: String, appDataJson: String) {
        self.id = id
        self.dataProducerId = dataProducerId
        self.label = label
        self.protocolName = protocolName
        self.appDataJson = appDataJson
        self.readyState = "connecting"
        self.isClosed = false
    }

    func close() { isClosed = true; readyState = "closed" }
    func setStateHandler(_ handler: ((String) -> Void)?) { stateHandler = handler }
    func setConnectingHandler(_ handler: (() -> Void)?) { connectingHandler = handler }
    func setOpenHandler(_ handler: (() -> Void)?) { openHandler = handler }
    func setClosingHandler(_ handler: (() -> Void)?) { closingHandler = handler }
    func setCloseHandler(_ handler: (() -> Void)?) { closeHandler = handler }
    func setTransportCloseHandler(_ handler: (() -> Void)?) { transportCloseHandler = handler }
    func setMessageHandler(_ handler: ((Data, Bool) -> Void)?) { messageHandler = handler }

    func fireState(_ state: String) {
        readyState = state
        if state == "closed" { isClosed = true }
        stateHandler?(state)
        switch state {
        case "connecting": connectingHandler?()
        case "open": openHandler?()
        case "closing": closingHandler?()
        case "closed": closeHandler?()
        default: break
        }
    }
    func fireMessage(_ data: Data, binary: Bool) { messageHandler?(data, binary) }
    func fireTransportClose() { readyState = "closed"; isClosed = true; stateHandler?("closed"); transportCloseHandler?() }
}
