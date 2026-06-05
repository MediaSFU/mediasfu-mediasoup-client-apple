import Foundation

public enum MSCJSON {
    public static func string(from value: Any) throws -> String {
        let object = try JSONSerialization.data(withJSONObject: value, options: [.sortedKeys])
        guard let string = String(data: object, encoding: .utf8) else {
            throw MSCError.invalidState("Failed to encode JSON string.")
        }
        return string
    }
}
