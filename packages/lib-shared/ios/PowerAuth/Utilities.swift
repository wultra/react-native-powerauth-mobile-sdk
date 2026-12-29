/*
 * Copyright 2026 Wultra s.r.o.
 *
 * Licensed under the Apache License, Version 2.0 (the "License");
 * you may not use this file except in compliance with the License.
 * You may obtain a copy of the License at
 *
 * http://www.apache.org/licenses/LICENSE-2.0
 *
 * Unless required by applicable law or agreed to in writing, software
 * distributed under the License is distributed on an "AS IS" BASIS,
 * WITHOUT WARRANTIES OR CONDITIONS OF ANY KIND, either express or implied.
 * See the License for the specific language governing permissions and
 * limitations under the License.
 */

import Foundation
import PowerAuth2

/// Data format requested by the application.
enum PAJSDataFormat {
    /// Plain string
    case utf8
    /// Base64 encoded string
    case base64
}

/// Namespace for helper functions shared by all bridge modules.
enum PAJS {

    /// Converts an optional value into a value that is `null` in JavaScript when missing.
    static func nullable(_ value: Any?) -> Any {
        return value ?? NSNull()
    }

    /// Decodes a Base64 string. Returns `nil` if the string is malformed.
    static func decodeBase64(_ value: String, options: NSData.Base64DecodingOptions = []) -> Data? {
        // Swift `Data` accepts some malformed strings, or drops everything after the first padding. `NSData` doesn't.
        return NSData(base64Encoded: value, options: options) as Data?
    }

    /// Removes `NSNull` values from the object and from all nested dictionaries.
    static func patchNull(_ object: Any) -> Any? {
        if object is NSNull {
            return nil
        }
        if let dictionary = object as? [String: Any] {
            return dictionary.compactMapValues { patchNull($0) }
        }
        return object
    }
}

extension PAJSArguments {

    /// Returns the string argument converted to data. Throws if the argument is missing or the conversion failed.
    func requiredData(_ index: Int, _ format: PAJSDataFormat) throws -> Data {
        // NSString conversion fails on unpaired surrogates instead of replacing them.
        let value: NSString = try required(index)
        switch format {
        case .utf8:
            guard let result = value.data(using: String.Encoding.utf8.rawValue) else {
                throw PAJSError.wrongParameter("Failed to convert string into UTF8 encoded data")
            }
            return result
        case .base64:
            guard let result = PAJS.decodeBase64(value as String, options: .ignoreUnknownCharacters) else {
                throw PAJSError.wrongParameter("Failed to decode Base64 encoded data.")
            }
            return result
        }
    }

    /// Returns the string argument converted to data, or empty data if the argument is missing.
    func optionalData(_ index: Int, _ format: PAJSDataFormat) throws -> Data {
        return self[index] == nil ? Data() : try requiredData(index, format)
    }
}

extension PowerAuthObjectRegister {

    /// Returns the configured `PowerAuthSDK` instance.
    func powerAuthSdk(_ instanceId: String) throws -> PowerAuthSDK {
        guard !instanceId.isEmpty else {
            throw PAJSError.wrongParameter("PowerAuth instance identifier is an empty string")
        }
        guard let sdk = findObject(withId: instanceId, as: PowerAuthSDK.self) else {
            throw PAJSError(PAJSErrorCode.instanceNotConfigured, "PowerAuth instance is not configured.")
        }
        return sdk
    }

    /// Converts a JavaScript string or `{ objectId }` into `PowerAuthPassword` and marks the registered password as used.
    func usePassword(_ value: Any?) throws -> PowerAuthPassword {
        return try findPassword(value) { useObject(withId: $0, as: PowerAuthPassword.self) }
    }

    /// Converts a JavaScript string or `{ objectId }` into `PowerAuthPassword` and prolongs the registered password's lifetime.
    func touchPassword(_ value: Any?) throws -> PowerAuthPassword {
        return try findPassword(value) { touchObject(withId: $0, as: PowerAuthPassword.self) }
    }

    private func findPassword(_ value: Any?, access: (String) -> PowerAuthPassword?) throws -> PowerAuthPassword {
        if let password = value as? String {
            return PowerAuthPassword(string: password)
        }
        guard let objectId = (value as? [String: Any])?["objectId"] as? String else {
            throw PAJSError.wrongParameter("PowerAuthPassword or string is required")
        }
        guard let password = access(objectId) else {
            throw PAJSError(PAJSErrorCode.invalidNativeObject, "PowerAuthPassword object is no longer valid")
        }
        return password
    }
}
