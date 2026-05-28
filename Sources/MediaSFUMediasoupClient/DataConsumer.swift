import Foundation

public final class MSCDataConsumer {
    private let backend: MSCNativeDataConsumerBackend

    init(backend: MSCNativeDataConsumerBackend) {
        self.backend = backend
    }

    public var id: String { backend.id }
    public var localId: String { backend.localId }
    public var dataProducerId: String { backend.dataProducerId }
    public var sctpStreamParametersJson: String { backend.sctpStreamParametersJson }
    public var readyState: String { backend.readyState }
    public var label: String { backend.label }
    public var protocolName: String { backend.protocolName }
    public var appDataJson: String { backend.appDataJson }
    public var isClosed: Bool { backend.isClosed }

    public func close() {
        backend.close()
    }

    public func setStateHandler(_ handler: ((String) -> Void)?) {
        backend.setStateHandler(handler)
    }

    public func setConnectingHandler(_ handler: (() -> Void)?) {
        backend.setConnectingHandler(handler)
    }

    public func setOpenHandler(_ handler: (() -> Void)?) {
        backend.setOpenHandler(handler)
    }

    public func setClosingHandler(_ handler: (() -> Void)?) {
        backend.setClosingHandler(handler)
    }

    public func setCloseHandler(_ handler: (() -> Void)?) {
        backend.setCloseHandler(handler)
    }

    public func setTransportCloseHandler(_ handler: (() -> Void)?) {
        backend.setTransportCloseHandler(handler)
    }

    public func setMessageHandler(_ handler: ((Data, Bool) -> Void)?) {
        backend.setMessageHandler(handler)
    }
}
