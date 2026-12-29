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
import UIKit

/// Native part of the JavaScript `PowerAuth` class and its helpers. The longer methods are in the extensions.
final class PowerAuthModule: PAJSModule {

    let objectRegister: PowerAuthObjectRegister

    init(objectRegister: PowerAuthObjectRegister) {
        self.objectRegister = objectRegister
    }

    func call(_ method: String, _ args: PAJSArguments, _ promise: PAJSPromise) throws {
        switch method {
        // Configuration
        case "isConfigured": promise.resolve(try isConfigured(args.required(0)))
        case "configure": try configure(args, promise)
        case "deconfigure": try deconfigure(args, promise)
        case "cleanupInstanceData": try cleanupInstanceData(args, promise)
        case "getConfiguration": promise.resolve(try configuration(of: sdk(args)))
        case "getCurrentAlgorithm": promise.resolve(try Self.algorithmName(sdk(args).currentAlgorithm))
        case "getClientConfiguration": promise.resolve(clientConfiguration(of: try sdk(args)))
        case "getBiometryConfiguration": promise.resolve(biometryConfiguration(of: try sdk(args)))
        case "getKeychainConfiguration":
            _ = try sdk(args)
            promise.resolve(nil)
        case "getSharingConfiguration": promise.resolve(sharingConfiguration(of: try sdk(args)))

        // Activation
        case "hasValidActivation": promise.resolve(try sdk(args).hasValidActivation())
        case "canStartActivation": promise.resolve(try sdk(args).canStartActivation())
        case "hasPendingActivation": promise.resolve(try sdk(args).hasPendingActivation())
        case "getExternalPendingOperation": promise.resolve(externalPendingOperation(of: try sdk(args)))
        case "fetchActivationStatus": try fetchActivationStatus(args, promise)
        case "createActivation": try createActivation(args, promise)
        case "persistActivation": try persistActivation(args, promise)
        case "activationIdentifier": promise.resolve(try sdk(args).activationIdentifier)
        case "activationFingerprint": promise.resolve(try sdk(args).activationFingerprint)
        case "removeActivationWithAuthentication": try removeActivationWithAuthentication(args, promise)
        case "removeActivationLocal":
            try sdk(args).removeActivationLocal()
            promise.resolve(nil)
        case "hasProtocolUpgradeAvailable": promise.resolve(try sdk(args).hasProtocolUpgradeAvailable())
        case "hasPendingProtocolUpgrade": promise.resolve(try sdk(args).hasPendingProtocolUpgrade())
        case "startProtocolUpgrade": try startProtocolUpgrade(args, promise)

        // Authentication codes and signatures
        case "authenticationHeaderForRequestWithParams": try authenticationHeaderForRequestWithParams(args, promise)
        case "authenticationHeaderForRequestWithBody": try authenticationHeaderForRequestWithBody(args, promise)
        case "offlineAuthenticationCode": try offlineAuthenticationCode(args, promise)
        case "verifyDigitalSignature": try verifyDigitalSignature(args, promise)
        case "calculateDigitalSignature": try calculateDigitalSignature(args, promise)
        case "verifyServerSignedData": try verifyServerSignedData(args, promise)
        case "signDataWithDevicePrivateKey": try signDataWithDevicePrivateKey(args, promise)
        case "verifyJwsSignature": try verifyJwsSignature(args, promise)
        case "calculateJwsSignature": try calculateJwsSignature(args, promise)
        case "createCertificateSigningRequest": try createCertificateSigningRequest(args, promise)
        case "exportDevicePublicKeys": try exportDevicePublicKeys(args, promise)

        // Passwords
        case "validatePassword": try validatePassword(args, promise)
        case "beginPasswordChange": try beginPasswordChange(args, promise)
        case "finishPasswordChange": try finishPasswordChange(args, promise)
        case "unsafeChangePassword":
            let sdk = try sdk(args)
            promise.resolve(sdk.unsafeChangePassword(from: try objectRegister.usePassword(args[1]), to: try objectRegister.usePassword(args[2])))

        // Biometry
        case "addBiometryFactor": try addBiometryFactor(args, promise)
        case "hasBiometryFactor": promise.resolve(try sdk(args).hasBiometryFactor())
        case "removeBiometryFactor": _ = try sdk(args).removeBiometryFactor { promise.complete($0) }
        case "getBiometryInfo": promise.resolve(biometryInfo())
        case "getBiometricStatus": promise.resolve(biometricStatus(of: try sdk(args)))
        case "isAuthenticationWithBiometricsAvailable": promise.resolve(try sdk(args).isAuthenticationWithBiometricsAvailable)
        case "authenticateWithBiometry": try authenticateWithBiometry(args, promise)

        // Encryption keys
        case "fetchEncryptionKey": try fetchEncryptionKey(args, promise)
        case "fetchSecureVaultKey": try fetchSecureVaultKey(args, promise)
        case "deriveSecureVaultKey": try deriveSecureVaultKey(args, promise)

        // Tokens
        case "requestAccessToken":
            let sdk = try sdk(args)
            let auth = try authentication(args.required(2))
            _ = sdk.tokenStore.requestAccessToken(withName: try args.required(1), authentication: auth) { token, error in
                promise.complete(token, error, keeping: auth, transform: Self.tokenToDictionary)
            }
        case "removeAccessToken":
            _ = try sdk(args).tokenStore.removeAccessToken(withName: args.required(1)) { removed, error in
                removed ? promise.resolve(nil) : promise.reject(error)
            }
        case "hasLocalToken": promise.resolve(try sdk(args).tokenStore.hasLocalToken(withName: args.required(1)))
        case "getLocalToken":
            guard let token = try sdk(args).tokenStore.localToken(withName: args.required(1)) else {
                throw PAJSError(PAJSErrorCode.localTokenNotAvailable, "Token with this name is not in the local store.")
            }
            promise.resolve(Self.tokenToDictionary(token))
        case "removeLocalToken":
            try sdk(args).tokenStore.removeLocalToken(withName: args.required(1))
            promise.resolve(nil)
        case "removeAllLocalTokens":
            try sdk(args).tokenStore.removeAllLocalTokens()
            promise.resolve(nil)
        case "generateAuthenticationHeaderForToken":
            _ = try sdk(args).tokenStore.generateAuthenticationHeader(withName: args.required(1)) { header, error in
                promise.complete(header, error, transform: Self.headerToDictionary)
            }

        // User info
        case "fetchUserInfo":
            _ = try sdk(args).fetchUserInfo { userInfo, error in
                promise.complete(error, result: ["allClaims": userInfo?.allClaims ?? [:]])
            }
        case "getLastFetchedUserInfo": promise.resolve(try sdk(args).lastFetchedUserInfo.map { ["allClaims": $0.allClaims] })

        // Time synchronization
        case "isTimeSynchronized": promise.resolve(try sdk(args).timeSynchronizationService.isTimeSynchronized)
        case "currentTime": promise.resolve(Self.milliseconds(try sdk(args).timeSynchronizationService.currentTime()))
        case "localTimeAdjustment": promise.resolve(Self.milliseconds(try sdk(args).timeSynchronizationService.localTimeAdjustment))
        case "localTimeAdjustmentPrecision": promise.resolve(Self.milliseconds(try sdk(args).timeSynchronizationService.localTimeAdjustmentPrecision))
        case "synchronizeTime":
            _ = try sdk(args).timeSynchronizationService.synchronizeTime(callback: { promise.complete($0) }, callbackQueue: nil)
        case "resetTimeSynchronization":
            try sdk(args).timeSynchronizationService.resetTimeSynchronization()
            promise.resolve(nil)

        // Activation code
        case "parseActivationCode":
            guard let code = PowerAuthActivationCodeUtil.parse(fromActivationCode: try args.required(0)) else {
                throw PAJSError(PAJSErrorCode.invalidActivationCode, "Invalid activation code.")
            }
            promise.resolve(["activationCode": code.activationCode, "activationSignature": code.activationSignature].compactMapValues { $0 })
        case "validateActivationCode": promise.resolve(PowerAuthActivationCodeUtil.validateActivationCode(try args.required(0)))
        case "validateTypedCharacter": promise.resolve(PowerAuthActivationCodeUtil.validateTypedCharacter(try args.required(0)))
        case "correctTypedCharacter":
            let corrected = PowerAuthActivationCodeUtil.validateAndCorrectTypedCharacter(try args.required(0))
            guard corrected != 0 else {
                throw PAJSError(PAJSErrorCode.invalidCharacter, "Invalid character cannot be corrected.")
            }
            promise.resolve(corrected)

        case "getEnvironmentInfo": promise.resolve(environmentInfo())
        default: throw PAJSError.unknownMethod(method)
        }
    }

    // MARK: - Helper methods

    /// Returns the `PowerAuthSDK` instance identified by the first argument.
    func sdk(_ args: PAJSArguments) throws -> PowerAuthSDK {
        return try objectRegister.powerAuthSdk(args.required(0))
    }

    /// Translates a dictionary into `PowerAuthAuthentication` object.
    func authentication(_ dictionary: [String: Any]) throws -> PowerAuthAuthentication {
        guard let isPersist = dictionary["isPersist"] as? Bool else {
            throw PAJSError.wrongParameter("Missing or invalid isPersist in authentication object.")
        }
        let useBiometry = dictionary["isBiometry"] as? Bool ?? false
        let userPassword = dictionary["password"]
        if isPersist {
            // All factors need to be established in activation.
            let password = try objectRegister.usePassword(userPassword).copyToImmutable()
            return useBiometry
                ? PowerAuthAuthentication.persistWithPasswordAndBiometry(password: password)
                : PowerAuthAuthentication.persistWithPassword(password: password)
        }
        // Data signing
        if userPassword != nil {
            return PowerAuthAuthentication.possessionWithPassword(password: try objectRegister.usePassword(userPassword).copyToImmutable())
        }
        guard useBiometry else {
            return PowerAuthAuthentication.possession()
        }
        guard let biometryKeyId = dictionary["biometryKeyId"] as? String else {
            throw PAJSError.wrongParameter("Biometric signing requires a pre-authorized biometry key.")
        }
        let biometryKey = objectRegister.useObject(withId: biometryKeyId, as: PowerAuthData.self) { data in
            data.secureData?.copy() as? PowerAuthSecureData
        }
        guard let biometryKey = biometryKey else {
            throw PAJSError(PAJSErrorCode.invalidNativeObject, "Biometric key in PowerAuthAuthentication object is no longer valid.")
        }
        return PowerAuthAuthentication.possessionWithBiometry(customBiometryKey: biometryKey)
    }

    private func environmentInfo() -> [String: Any] {
        let currentDevice = UIDevice.current
        let infoDictionary = Bundle.main.infoDictionary
        return [
            "systemName": currentDevice.systemName,
            "systemVersion": currentDevice.systemVersion,
            "applicationVersion": PAJS.nullable(infoDictionary?["CFBundleShortVersionString"]),
            "applicationIdentifier": PAJS.nullable(infoDictionary?["CFBundleIdentifier"]),
            "deviceManufacturer": "apple",
            "deviceId": currentDevice.model,
        ]
    }

    static func headerToDictionary(_ header: PowerAuthHttpHeader) -> [String: Any] {
        return ["name": header.key, "value": header.value]
    }

    private static func tokenToDictionary(_ token: PowerAuthToken) -> [String: Any] {
        return ["tokenName": token.tokenName, "tokenIdentifier": token.tokenIdentifier]
    }

    /// PowerAuth provides timestamp in seconds, but JS expects milliseconds without the decimal part.
    static func milliseconds(_ timestamp: TimeInterval) -> Int64 {
        return Int64(exactly: (timestamp * 1000).rounded(.towardZero)) ?? 0
    }
}
