import Foundation

public struct MSCNativeStackSnapshot: Sendable {
    public let hasBundledWebRTC: Bool
    public let hasBundledLibmediasoupclient: Bool
    public let hasBundledNativeStack: Bool
    public let hasCompileTimeNativeBinding: Bool
    public let hasInstalledNativeBindingProvider: Bool
    public let hasConcreteNativeBinding: Bool
    public let integrationMode: MSCNativeIntegrationMode
    public let binarySummary: String
    public let integrationSummary: String
    public let libraryVersion: String?

    public init(
        hasBundledWebRTC: Bool,
        hasBundledLibmediasoupclient: Bool,
        hasBundledNativeStack: Bool,
        hasCompileTimeNativeBinding: Bool,
        hasInstalledNativeBindingProvider: Bool,
        hasConcreteNativeBinding: Bool,
        integrationMode: MSCNativeIntegrationMode,
        binarySummary: String,
        integrationSummary: String,
        libraryVersion: String?
    ) {
        self.hasBundledWebRTC = hasBundledWebRTC
        self.hasBundledLibmediasoupclient = hasBundledLibmediasoupclient
        self.hasBundledNativeStack = hasBundledNativeStack
        self.hasCompileTimeNativeBinding = hasCompileTimeNativeBinding
        self.hasInstalledNativeBindingProvider = hasInstalledNativeBindingProvider
        self.hasConcreteNativeBinding = hasConcreteNativeBinding
        self.integrationMode = integrationMode
        self.binarySummary = binarySummary
        self.integrationSummary = integrationSummary
        self.libraryVersion = libraryVersion
    }

    public static func current(libraryVersion: String? = nil) -> MSCNativeStackSnapshot {
        MSCNativeStackSnapshot(
            hasBundledWebRTC: MSCNativeBinaryStatus.hasBundledWebRTC,
            hasBundledLibmediasoupclient: MSCNativeBinaryStatus.hasBundledLibmediasoupclient,
            hasBundledNativeStack: MSCNativeBinaryStatus.hasBundledNativeStack,
            hasCompileTimeNativeBinding: MSCNativeIntegrationStatus.hasCompileTimeNativeBinding,
            hasInstalledNativeBindingProvider: MSCNativeIntegrationStatus.hasInstalledNativeBindingProvider,
            hasConcreteNativeBinding: MSCNativeIntegrationStatus.hasConcreteNativeBinding,
            integrationMode: MSCNativeIntegrationStatus.currentMode,
            binarySummary: MSCNativeBinaryStatus.summary,
            integrationSummary: MSCNativeIntegrationStatus.summary,
            libraryVersion: libraryVersion
        )
    }
}