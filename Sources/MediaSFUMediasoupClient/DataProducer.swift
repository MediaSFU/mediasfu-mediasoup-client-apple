import Foundation

public final class MSCDataProducer {
    private let backend: MSCNativeDataProducerBackend

    init(backend: MSCNativeDataProducerBackend) {
        self.backend = backend
    }

    public var id: String { backend.id }
    public var localId: String { backend.localId }
    public var sctpStreamParametersJson: String { backend.sctpStreamParametersJson }
    public var readyState: String { backend.readyState }
    public var label: String { backend.label }
    public var protocolName: String { backend.protocolName }
    public var bufferedAmount: UInt64 { backend.bufferedAmount }
    public var appDataJson: String { backend.appDataJson }
    public var isClosed: Bool { backend.isClosed }

    public func close() {
        backend.close()
    }

    public func send(data: Data, binary: Bool = true) {
        backend.send(data: data, binary: binary)
    }

    public func setOpenHandler(_ handler: (() -> Void)?) {
        backend.setOpenHandler(handler)
    }

    public func setCloseHandler(_ handler: (() -> Void)?) {
        backend.setCloseHandler(handler)
    }

    public func setBufferedAmountChangeHandler(_ handler: ((UInt64) -> Void)?) {
        backend.setBufferedAmountChangeHandler(handler)
    }

    public func setTransportCloseHandler(_ handler: (() -> Void)?) {
        backend.setTransportCloseHandler(handler)
    }
}
