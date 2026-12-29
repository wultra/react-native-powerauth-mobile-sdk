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

final class PowerAuthEncryptorModule: PAJSModule {

    private let objectRegister: PowerAuthObjectRegister

    init(objectRegister: PowerAuthObjectRegister) {
        self.objectRegister = objectRegister
    }

    func call(_ method: String, _ args: PAJSArguments, _ promise: PAJSPromise) throws {
        switch method {
        case "initialize":
            try initialize(args, promise)
        case "canEncryptRequest":
            promise.resolve(try encryptor(args).canEncryptRequest)
        case "canDecryptResponse":
            promise.resolve(try encryptor(args).canDecryptResponse)
        case "encryptRequest":
            try encryptRequest(args, promise)
        case "decryptResponse":
            try decryptResponse(args, promise)
        default:
            throw PAJSError.unknownMethod(method)
        }
    }

    private func initialize(_ args: PAJSArguments, _ promise: PAJSPromise) throws {
        let scope: String = try args.required(0)
        let ownerId: String = try args.required(1)
        let sdk = try objectRegister.powerAuthSdk(ownerId)
        let callback = { (encryptor: PowerAuthEncryptor?, error: Error?) in
            promise.complete(encryptor, error) {
                try self.objectRegister.register($0, ifOwnerMatches: sdk, ownerId: ownerId, policies: [.keepAlive(PAJSConstants.encryptorKeepAliveTime)])
            }
        }
        switch scope {
        case "APPLICATION": _ = sdk.encryptorForApplicationScope(callback: callback)
        case "ACTIVATION": _ = sdk.encryptorForActivationScope(callback: callback)
        default: throw PAJSError.wrongParameter("Invalid encryptor scope: \(scope)")
        }
    }

    private func encryptRequest(_ args: PAJSArguments, _ promise: PAJSPromise) throws {
        var clearBody: Data?
        if let requestBody: String = try args.optional(1) {
            clearBody = PAJS.decodeBase64(requestBody)
            if clearBody == nil {
                throw PAJSError.wrongParameter("Request body is not valid Base64")
            }
        }
        let encryptedRequest = try encryptor(args).encryptRequest(clearBody)
        promise.resolve([
            "requestBody": encryptedRequest.requestBody.base64EncodedString(),
            "requestHeaders": encryptedRequest.requestHeaders.map { ["name": $0.key, "value": $0.value] },
        ])
    }

    private func decryptResponse(_ args: PAJSArguments, _ promise: PAJSPromise) throws {
        let encryptorId: String = try args.required(0)
        let encryptor = try encryptor(args)
        // The encryptor can't be used again, even if the decryption fails.
        defer { objectRegister.releaseObject(withId: encryptorId, as: PowerAuthEncryptor.self) }
        guard let responseBody = PAJS.decodeBase64(try args.required(1)) else {
            throw PAJSError.wrongParameter("Response body is not valid Base64")
        }
        let clearResponse = try encryptor.decryptResponse(PowerAuthEncryptedResponse(responseBody: responseBody))
        promise.resolve(clearResponse.base64EncodedString())
    }

    /// Returns the encryptor identified by the first argument.
    private func encryptor(_ args: PAJSArguments) throws -> PowerAuthEncryptor {
        guard let encryptor = objectRegister.touchObject(withId: try args.required(0), as: PowerAuthEncryptor.self) else {
            throw PAJSError(PAJSErrorCode.invalidNativeObject, "Encryptor object is no longer valid")
        }
        return encryptor
    }
}
