import Foundation

public enum MSCNativeIntegrationMode: String, Sendable {
    case stubBacked
    case bundledArtifactsPendingBinding
    case fullyBundledNative
}

public enum MSCNativeIntegrationStatus {
    public static let hasCompileTimeNativeBinding: Bool = {
        #if os(iOS) && MSC_HAVE_REAL_LIBMEDIASOUPCLIENT_BINDING
        true
        #else
        false
        #endif
    }()

    public static var hasInstalledNativeBindingProvider: Bool {
        MSCNativeBindingRegistry.hasInstalledProvider
    }

    public static var hasConcreteNativeBinding: Bool {
        hasCompileTimeNativeBinding || hasInstalledNativeBindingProvider
    }

    public static var currentMode: MSCNativeIntegrationMode {
        if MSCNativeBinaryStatus.hasBundledNativeStack {
            return hasConcreteNativeBinding ? .fullyBundledNative : .bundledArtifactsPendingBinding
        }
        return hasConcreteNativeBinding ? .fullyBundledNative : .stubBacked
    }

    public static var summary: String {
        switch currentMode {
        case .stubBacked:
            return "Stub-backed Objective-C++ bridge is active because no complete bundled native stack is available."
        case .bundledArtifactsPendingBinding:
            return "Bundled native artifacts are present, but the concrete libmediasoupclient/WebRTC binding layer is not active for the current platform or build configuration."
        case .fullyBundledNative:
            return "Bundled native artifacts and the concrete libmediasoupclient/WebRTC binding layer are active."
        }
    }
}

protocol MSCNativeBackendModeProviding {
    var integrationMode: MSCNativeIntegrationMode { get }
}
