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

final class PowerAuthStorageUtilsModule: PAJSModule {

    private lazy var keychain = PowerAuthKeychain(identifier: "com.wultra.powerauth.jssdk.storageutils.secure")
    private lazy var userDefaults = UserDefaults(suiteName: "com.wultra.powerauth.jssdk.storageutils.standard")

    func call(_ method: String, _ args: PAJSArguments, _ promise: PAJSPromise) throws {
        switch method {
        case "setString":
            let key = try key(args)
            if try isSecure(args.required(2)) {
                try setSecureValue(args.requiredData(1, .utf8), forKey: key)
            } else {
                // NSString keeps the value unchanged, including unpaired surrogates.
                let value: NSString = try args.required(1)
                userDefaults?.set(value, forKey: key)
                userDefaults?.synchronize()
            }
            promise.resolve(nil)
        case "getString":
            let key = try key(args)
            if try isSecure(args.required(1)) {
                promise.resolve(keychain.data(forKey: key, status: nil).flatMap { String(data: $0, encoding: .utf8) })
            } else {
                promise.resolve(userDefaults?.string(forKey: key))
            }
        case "exists":
            let key = try key(args)
            promise.resolve(contains(key, secure: try isSecure(args.required(1))))
        case "remove":
            let key = try key(args)
            let secure = try isSecure(args.required(1))
            let existed = contains(key, secure: secure)
            if secure {
                _ = keychain.deleteData(forKey: key)
            } else {
                userDefaults?.removeObject(forKey: key)
                userDefaults?.synchronize()
            }
            promise.resolve(existed)
        default:
            throw PAJSError.unknownMethod(method)
        }
    }

    /// Returns the key passed in the first argument.
    private func key(_ args: PAJSArguments) throws -> String {
        let key: String = try args.required(0)
        guard !key.isEmpty else {
            throw PAJSError.wrongParameter("Key cannot be empty")
        }
        return key
    }

    private func isSecure(_ storageType: String) throws -> Bool {
        switch storageType {
        case "SECURE": return true
        case "STANDARD": return false
        default: throw PAJSError.wrongParameter("Invalid storage type")
        }
    }

    private func setSecureValue(_ value: Data, forKey key: String) throws {
        var status = keychain.addValue(value, forKey: key)
        if status == .duplicate {
            status = keychain.updateValue(value, forKey: key)
        }
        guard status == .ok else {
            throw PAJSError(PAJSErrorCode.encryptionError, "Failed to store value in Keychain")
        }
    }

    private func contains(_ key: String, secure: Bool) -> Bool {
        return secure ? keychain.containsData(forKey: key) : userDefaults?.object(forKey: key) != nil
    }
}
