import Foundation
import CLibmediasoupclient

public protocol MSCNativeBindingProvider: AnyObject {
    func makeDeviceBackend(deviceHandle: MSCMediasoupDeviceHandle) -> MSCNativeDeviceBackend
}

public enum MSCNativeBindingRegistry {
    private static weak var installedProvider: MSCNativeBindingProvider?

    public static func install(_ provider: MSCNativeBindingProvider) {
        installedProvider = provider
    }

    public static func reset() {
        installedProvider = nil
    }

    static var provider: MSCNativeBindingProvider? {
        installedProvider
    }

    public static var hasInstalledProvider: Bool {
        installedProvider != nil
    }
}
