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

/// Entry point for all calls from JavaScript, shared by React Native and Cordova.
final class PowerAuthBridge {

    let objectRegister = PowerAuthObjectRegister()
    private let modules: [String: PAJSModule]

    init() {
        modules = [
            "PowerAuth": PowerAuthModule(objectRegister: objectRegister),
            "PowerAuthPassword": PowerAuthPasswordModule(objectRegister: objectRegister),
            "PowerAuthEncryptor": PowerAuthEncryptorModule(objectRegister: objectRegister),
            "PowerAuthPassphraseMeter": PowerAuthPassphraseMeterModule(objectRegister: objectRegister),
            "PowerAuthObjectRegister": PowerAuthObjectRegisterModule(objectRegister: objectRegister),
            "PowerAuthCryptoUtils": PowerAuthCryptoUtilsModule(),
            "PowerAuthStorageUtils": PowerAuthStorageUtilsModule(),
        ]
    }

    /// Calls the method of the module. Every error thrown on the way is reported to JavaScript here.
    func call(_ module: String, _ method: String, _ args: [Any], _ promise: PAJSPromise) {
        do {
            guard let target = modules[module] else {
                throw PAJSError(PAJSErrorCode.reactNativeError, "Unknown native module: \(module)")
            }
            try target.call(method, PAJSArguments(args), promise)
        } catch {
            promise.reject(error)
        }
    }

    /// Releases all native objects. Called when JavaScript is reloaded or disposed.
    func invalidate() {
        objectRegister.invalidate()
    }
}

/// Group of native methods available to JavaScript under one name.
protocol PAJSModule {
    /// Calls the method. The method finishes the promise, or throws an error that rejects it.
    func call(_ method: String, _ args: PAJSArguments, _ promise: PAJSPromise) throws
}

/// Positional arguments of a JavaScript call. Missing arguments, `undefined` and `null` are `nil`.
struct PAJSArguments {

    private let values: [Any]

    init(_ values: [Any]) {
        self.values = values
    }

    subscript(index: Int) -> Any? {
        guard index < values.count, !(values[index] is NSNull) else {
            return nil
        }
        return values[index]
    }

    /// Returns the argument, or `nil` if it's missing. Throws if the argument has a different type.
    func optional<T>(_ index: Int) throws -> T? {
        guard let value = self[index] else {
            return nil
        }
        // Swift converts JavaScript booleans to numbers and back, for example `true` to `1`.
        let isBoolean = CFGetTypeID(value as CFTypeRef) == CFBooleanGetTypeID()
        guard isBoolean == (T.self == Bool.self), let result = value as? T else {
            throw PAJSError.wrongParameter("Argument \(index) must be \(T.self)")
        }
        return result
    }

    /// Returns the argument. Throws if the argument is missing or has a different type.
    func required<T>(_ index: Int) throws -> T {
        guard let result: T = try optional(index) else {
            throw PAJSError.wrongParameter("Argument \(index) is missing")
        }
        return result
    }
}

/// Promise of a JavaScript call.
struct PAJSPromise {

    private let resolveBlock: (Any?) -> Void
    private let rejectBlock: (String?, String?, Error?) -> Void

    init(resolve: @escaping (Any?) -> Void, reject: @escaping (String?, String?, Error?) -> Void) {
        resolveBlock = resolve
        rejectBlock = reject
    }

    func resolve(_ value: Any?) {
        resolveBlock(value)
    }

    func reject(_ error: Error?) {
        let error = PAJSError.from(error)
        rejectBlock(error.code, error.message, error.cause)
    }

    /// Finishes an asynchronous operation that reports only an optional error.
    /// - Parameter keeping: Object that must stay alive until the operation completes.
    func complete(_ error: Error?, result: Any? = nil, keeping: Any? = nil) {
        withExtendedLifetime(keeping) {
            if let error = error {
                reject(error)
            } else {
                resolve(result)
            }
        }
    }

    /// Finishes an asynchronous operation that reports a value or an error.
    /// - Parameters:
    ///   - keeping: Object that must stay alive until the operation completes.
    ///   - transform: Converts the value for JavaScript.
    func complete<T>(_ value: T?, _ error: Error?, keeping: Any? = nil, transform: (T) throws -> Any? = { $0 }) {
        withExtendedLifetime(keeping) {
            guard error == nil, let value = value else {
                reject(error)
                return
            }
            do {
                resolve(try transform(value))
            } catch {
                reject(error)
            }
        }
    }
}
