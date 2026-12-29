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

extension PowerAuthModule {

    // MARK: - Authentication codes

    func authenticationHeaderForRequestWithParams(_ args: PAJSArguments, _ promise: PAJSPromise) throws {
        let sdk = try sdk(args)
        let auth = try authentication(args.required(1))
        let header = try sdk.authenticationHeaderForRequestWithParams(with: auth, method: args.required(2), uriId: args.required(3), params: args.optional(4))
        promise.resolve(Self.headerToDictionary(header))
    }

    func authenticationHeaderForRequestWithBody(_ args: PAJSArguments, _ promise: PAJSPromise) throws {
        let sdk = try sdk(args)
        let auth = try authentication(args.required(1))
        let header = try sdk.authenticationHeaderForRequestWithBody(with: auth, method: args.required(2), uriId: args.required(3), body: args.optionalData(4, .utf8))
        promise.resolve(Self.headerToDictionary(header))
    }

    func offlineAuthenticationCode(_ args: PAJSArguments, _ promise: PAJSPromise) throws {
        let sdk = try sdk(args)
        let auth = try authentication(args.required(1))
        _ = sdk.offlineAuthenticationCode(with: auth, uriId: try args.required(2), body: try args.optionalData(3, .utf8), nonce: try args.required(4)) { code, error in
            promise.complete(code, error, keeping: auth)
        }
    }

    // MARK: - Digital signatures

    func verifyDigitalSignature(_ args: PAJSArguments, _ promise: PAJSPromise) throws {
        try sdk(args).verifyDigitalSignature(signature: args.requiredData(1, .base64), forData: args.requiredData(2, .base64), withKey: signatureKeyId(args.required(3)))
        promise.resolve(nil)
    }

    func calculateDigitalSignature(_ args: PAJSArguments, _ promise: PAJSPromise) throws {
        let sdk = try sdk(args)
        let auth = try authentication(args.required(1))
        _ = sdk.calculateDigitalSignature(authentication: auth, forData: try args.requiredData(2, .base64), withKey: try signatureKeyId(args.required(3))) { signature, error in
            promise.complete(signature, error, keeping: auth) { $0.base64EncodedString() }
        }
    }

    func verifyServerSignedData(_ args: PAJSArguments, _ promise: PAJSPromise) throws {
        let sdk = try sdk(args)
        let data = try args.requiredData(1, .utf8)
        let useMasterKey: Bool = try args.required(3)
        guard let signature = (try args.optional(2)).flatMap({ PAJS.decodeBase64($0) }) else {
            promise.resolve(false)
            return
        }
        do {
            try sdk.verifyDigitalSignature(signature: signature, forData: data, withKey: useMasterKey ? .master_EC : .server_EC)
            promise.resolve(true)
        } catch {
            promise.resolve(false)
        }
    }

    func signDataWithDevicePrivateKey(_ args: PAJSArguments, _ promise: PAJSPromise) throws {
        let sdk = try sdk(args)
        let auth = try authentication(args.required(1))
        let format: PAJSDataFormat
        switch try args.required(3) as String {
        case "UTF8": format = .utf8
        case "BASE64": format = .base64
        default: throw PAJSError.wrongParameter("Invalid data format specified")
        }
        _ = sdk.calculateDigitalSignature(authentication: auth, forData: try args.requiredData(2, format), withKey: .device_EC) { signature, error in
            promise.complete(signature, error, keeping: auth) { $0.base64EncodedString() }
        }
    }

    func verifyJwsSignature(_ args: PAJSArguments, _ promise: PAJSPromise) throws {
        try sdk(args).verifyJwsSignature(signature: args.required(1), compact: args.required(2), strict: args.required(3), withKey: signatureKeyId(args.required(4)))
        promise.resolve(nil)
    }

    func calculateJwsSignature(_ args: PAJSArguments, _ promise: PAJSPromise) throws {
        let sdk = try sdk(args)
        let auth = try authentication(args.required(1))
        _ = sdk.calculateJwsSignature(authentication: auth,
                                      forData: try args.requiredData(2, .base64),
                                      dataType: try args.optional(3),
                                      compact: try args.required(4),
                                      withKey: try signatureKeyId(args.required(5))) { signature, error in
            promise.complete(signature, error, keeping: auth)
        }
    }

    func createCertificateSigningRequest(_ args: PAJSArguments, _ promise: PAJSPromise) throws {
        let sdk = try sdk(args)
        let auth = try authentication(args.required(1))
        _ = sdk.createCertificateSigningRequest(authentication: auth,
                                                distinguishedNames: try args.required(2),
                                                subjectAltNames: try args.optional(3),
                                                keyIdentifier: try signatureKeyId(args.required(4))) { csr, error in
            promise.complete(csr, error, keeping: auth)
        }
    }

    func exportDevicePublicKeys(_ args: PAJSArguments, _ promise: PAJSPromise) throws {
        let sdk = try sdk(args)
        let format: PowerAuthDevicePublicKeyFormat
        switch try args.required(1) as String {
        case "der": format = .der
        case "raw": format = .raw
        default: throw PAJSError.wrongParameter("Unknown device public key format")
        }
        promise.resolve(try sdk.exportDevicePublicKeys(format: format).map { key in
            [
                "keyType": try keyTypeName(key.keyType),
                "keyAlgorithm": key.keyAlgorithm,
                "keyData": key.keyData.base64EncodedString(),
            ]
        })
    }

    // MARK: - Helper methods

    private func signatureKeyId(_ value: String) throws -> PowerAuthSignatureKeyId {
        switch value {
        case "master": return .master
        case "masterEc": return .master_EC
        case "masterMlDsa": return .master_ML_DSA
        case "server": return .server
        case "serverEc": return .server_EC
        case "serverMlDsa": return .server_ML_DSA
        case "device": return .device
        case "deviceEc": return .device_EC
        case "deviceMlDsa": return .device_ML_DSA
        case "macPersonalized": return .macPersonalized
        default: throw PAJSError.wrongParameter("Unknown signature key identifier: \(value)")
        }
    }

    private func keyTypeName(_ keyType: PowerAuthSignatureKeyType) throws -> String {
        switch keyType {
        case .EC: return "ec"
        case .ML_DSA: return "mlDsa"
        default: throw PAJSError(PAJSErrorCode.unknownError, "PowerAuth SDK returned an unknown signature key type.")
        }
    }
}
