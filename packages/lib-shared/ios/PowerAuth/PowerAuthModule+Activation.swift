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

    func externalPendingOperation(of sdk: PowerAuthSDK) -> [String: Any]? {
        guard let pendingOperation = sdk.externalPendingOperation else {
            return nil
        }
        return [
            "externalOperationType": pendingOperation.externalOperationType == .activation ? "ACTIVATION" : "PROTOCOL_UPGRADE",
            "externalApplicationId": pendingOperation.externalApplicationId,
        ]
    }

    func fetchActivationStatus(_ args: PAJSArguments, _ promise: PAJSPromise) throws {
        _ = try sdk(args).fetchActivationStatus { status, error in
            promise.complete(status, error) { status in
                [
                    "state": Self.activationStateToString(status.state),
                    "failCount": status.failCount,
                    "maxFailCount": status.maxFailCount,
                    "remainingAttempts": status.remainingAttempts,
                    "blockExpirationTime": PAJS.nullable(status.blockExpirationTime.map { Self.milliseconds($0.timeIntervalSince1970) }),
                    "customObject": PAJS.nullable(status.customObject),
                ]
            }
        }
    }

    func createActivation(_ args: PAJSArguments, _ promise: PAJSPromise) throws {
        let sdk = try sdk(args)
        _ = sdk.createActivation(try nativeActivation(args.required(1))) { result, error in
            promise.complete(result, error) { result in
                var response: [String: Any] = ["activationFingerprint": result.activationFingerprint]
                response["customAttributes"] = result.customAttributes
                response["userInfo"] = result.userInfo.map { ["allClaims": $0.allClaims] }
                return PAJS.patchNull(response)
            }
        }
    }

    func persistActivation(_ args: PAJSArguments, _ promise: PAJSPromise) throws {
        let sdk = try sdk(args)
        let auth = try authentication(args.required(1))
        _ = sdk.persistActivation(with: auth) { error in
            promise.complete(error, keeping: auth)
        }
    }

    func removeActivationWithAuthentication(_ args: PAJSArguments, _ promise: PAJSPromise) throws {
        let sdk = try sdk(args)
        let auth = try authentication(args.required(1))
        _ = sdk.removeActivation(with: auth) { error in
            promise.complete(error, result: true, keeping: auth)
        }
    }

    /// Apple platforms preserve the biometric factor automatically, so the `upgradeBiometry` argument is ignored.
    func startProtocolUpgrade(_ args: PAJSArguments, _ promise: PAJSPromise) throws {
        let sdk = try sdk(args)
        let password = try objectRegister.usePassword(args[1]).copyToImmutable()
        _ = sdk.startProtocolUpgrade(password: password) { result, error in
            promise.complete(result, error, keeping: password) { result in
                [
                    "activationStatusFetchRequired": result.activationStatusFetchRequired,
                    "activationFingerprint": PAJS.nullable(result.activationFingerprint),
                    "biometryFactorRemoved": false,
                ]
            }
        }
    }

    private func nativeActivation(_ object: [String: Any]) throws -> PowerAuthActivation {
        let activation: PowerAuthActivation
        do {
            activation = try activationWithCredentials(object)
        } catch where !(error is PAJSError) {
            throw PAJSError(PAJSErrorCode.invalidActivationObject, "Activation object is invalid.", cause: error)
        }
        if let name = object["activationName"] as? String {
            _ = activation.with(activationName: name)
        }
        if let extras = object["extras"] as? String {
            _ = activation.with(extras: extras)
        }
        if let customAttributes = object["customAttributes"] as? [String: Any] {
            _ = activation.with(customAttributes: customAttributes)
        }
        if let additionalActivationOtp = object["additionalActivationOtp"] as? String {
            _ = activation.with(additionalActivationOtp: additionalActivationOtp)
        }
        return activation
    }

    private func activationWithCredentials(_ object: [String: Any]) throws -> PowerAuthActivation {
        if let activationCode = object["activationCode"] as? String {
            return try PowerAuthActivation(activationCode: activationCode, name: nil)
        }
        if let identityAttributes = object["identityAttributes"] as? [String: String] {
            return try PowerAuthActivation(identityAttributes: identityAttributes, name: nil)
        }
        if let oidcParameters = object["oidcParameters"] as? [String: Any],
           let providerId = oidcParameters["providerId"] as? String,
           let code = oidcParameters["code"] as? String,
           let nonce = oidcParameters["nonce"] as? String {
            return try PowerAuthActivation(oidcProviderId: providerId, code: code, nonce: nonce, codeVerifier: oidcParameters["codeVerifier"] as? String)
        }
        throw PAJSError(PAJSErrorCode.invalidActivationObject, "Activation code, identity attributes or OIDC parameters are missing or invalid.")
    }

    private static func activationStateToString(_ state: PowerAuthActivationState) -> String {
        switch state {
        case .pendingCommit: return "PENDING_COMMIT"
        case .active: return "ACTIVE"
        case .blocked: return "BLOCKED"
        case .removed: return "REMOVED"
        case .deadlock: return "DEADLOCK"
        default: return "UNKNOWN"
        }
    }
}
