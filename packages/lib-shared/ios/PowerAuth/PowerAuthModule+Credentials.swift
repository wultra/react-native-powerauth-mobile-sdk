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
import LocalAuthentication
import PowerAuth2

/// Keeps password-change data registered in the object register and clears it when released.
@objc(PA2PasswordChangeDataHandle)
private final class PasswordChangeDataHandle: NSObject {

    let changeData: PowerAuthPasswordChangeData

    init(changeData: PowerAuthPasswordChangeData) {
        self.changeData = changeData
        super.init()
    }

    deinit {
        changeData.secureClear()
    }
}

/// Passwords, biometry and encryption keys.
extension PowerAuthModule {

    // MARK: - Passwords

    func validatePassword(_ args: PAJSArguments, _ promise: PAJSPromise) throws {
        try verifyOldPassword(args, promise) { changeData, _, _ in
            changeData.secureClear()
            return nil
        }
    }

    func beginPasswordChange(_ args: PAJSArguments, _ promise: PAJSPromise) throws {
        try verifyOldPassword(args, promise) { changeData, sdk, instanceId in
            try self.objectRegister.register(PasswordChangeDataHandle(changeData: changeData),
                                             ifOwnerMatches: sdk,
                                             ownerId: instanceId,
                                             policies: [.expire(PAJSConstants.passwordChangeDataExpireTime)])
        }
    }

    /// Verifies the old password on the server and converts the received change data for JavaScript.
    private func verifyOldPassword(_ args: PAJSArguments, _ promise: PAJSPromise, transform: @escaping (PowerAuthPasswordChangeData, PowerAuthSDK, String) throws -> Any?) throws {
        let instanceId: String = try args.required(0)
        let sdk = try sdk(args)
        let oldPassword = try objectRegister.usePassword(args[1]).copyToImmutable()
        _ = sdk.beginPasswordChange(oldPassword: oldPassword) { changeData, error in
            // After success, the password belongs to the change data.
            if changeData == nil {
                oldPassword.secureClear()
            }
            promise.complete(changeData, error) { try transform($0, sdk, instanceId) }
        }
    }

    func finishPasswordChange(_ args: PAJSArguments, _ promise: PAJSPromise) throws {
        let sdk = try sdk(args)
        // The change data can be used only once, so they are released even if the new password is invalid.
        let handle = try objectRegister.takeObject(withId: args.required(2), as: PasswordChangeDataHandle.self, ifOwnerMatches: sdk, ownerId: args.required(0))
        guard let handle = handle else {
            throw PAJSError(PAJSErrorCode.invalidNativeObject, "Password-change data object is no longer valid.")
        }
        let newPassword = try objectRegister.usePassword(args[1]).copyToImmutable()
        _ = sdk.finishPasswordChange(newPassword: newPassword, changeData: handle.changeData) { error in
            newPassword.secureClear()
            handle.changeData.secureClear()
            promise.complete(error)
        }
    }

    // MARK: - Biometry

    func addBiometryFactor(_ args: PAJSArguments, _ promise: PAJSPromise) throws {
        let sdk = try sdk(args)
        let password = try objectRegister.usePassword(args[1]).copyToImmutable()
        _ = sdk.addBiometryFactor(password: password) { error in
            promise.complete(error, keeping: password)
        }
    }

    func biometricStatus(of sdk: PowerAuthSDK) -> [String: Any] {
        let status = sdk.biometricStatus
        return [
            "isAuthenticationWithBiometricsAvailable": status.isAuthenticationWithBiometricsAvailable,
            "isBiometricFactorConfigured": status.isBiometricFactorConfigured,
            "systemStatus": Self.biometryStatusToString(status.systemStatus),
            "biometryType": Self.biometryTypeToString(status.biometryType),
        ]
    }

    func biometryInfo() -> [String: Any] {
        let info = PowerAuthKeychain.biometricAuthenticationInfo
        return [
            "isAvailable": PowerAuthKeychain.canUseBiometricAuthentication,
            "biometryType": Self.biometryTypeToString(info.biometryType),
            "canAuthenticate": Self.biometryStatusToString(info.currentStatus),
        ]
    }

    func authenticateWithBiometry(_ args: PAJSArguments, _ promise: PAJSPromise) throws {
        let instanceId: String = try args.required(0)
        let sdk = try sdk(args)
        let prompt: [String: Any] = try args.optional(1) ?? [:]
        // If reusable authentication is going to be created, then "keep alive" release policy is applied.
        // Basically, the data will be available up to 10 seconds from the last access.
        // If authentication is not reusable, then dispose biometric key after its 1st use. We still need
        // to combine it with "expire" policy to make sure that key don't remain in memory forever.
        let releasePolicies: [PAJSReleasePolicy] = try args.required(2)
            ? [.keepAlive(PAJSConstants.biometryKeyKeepAliveTime)]
            : [.afterUse(1), .expire(PAJSConstants.biometryKeyKeepAliveTime)]

        guard let promptMessage = prompt["promptMessage"] as? String, !promptMessage.isEmpty else {
            throw PAJSError.wrongParameter("Biometric prompt message is required on iOS.")
        }
        let context = LAContext()
        context.localizedReason = promptMessage
        context.localizedCancelTitle = prompt["cancelButtonTitle"] as? String ?? prompt["cancelButton"] as? String
        // Empty string hides the fallback button.
        context.localizedFallbackTitle = prompt["fallbackButtonTitle"] as? String ?? prompt["fallbackButton"] as? String ?? ""

        _ = sdk.authenticateUsingBiometry(withContext: context) { authentication, error in
            promise.complete(authentication, error) { authentication in
                guard let customBiometryKey = authentication.customBiometryKey else {
                    throw PAJSError(PAJSErrorCode.reactNativeError, "Biometric key is missing after successful authentication.")
                }
                // Own an independent secure-data copy beyond the callback authentication lifetime. Reading `sensitiveData`
                // would leave another copy of the key in memory.
                let biometryKey = PowerAuthData(secureData: customBiometryKey.copy() as! PowerAuthSecureData)
                return try self.objectRegister.register(biometryKey, ifOwnerMatches: sdk, ownerId: instanceId, policies: releasePolicies)
            }
        }
    }

    private static func biometryTypeToString(_ type: PowerAuthBiometricAuthenticationType) -> String {
        switch type {
        case .touchID: return "FINGERPRINT"
        case .faceID: return "FACE"
        default: return "NONE"
        }
    }

    private static func biometryStatusToString(_ status: PowerAuthBiometricAuthenticationStatus) -> String {
        switch status {
        case .available: return "OK"
        case .notEnrolled: return "NOT_ENROLLED"
        case .notSupported: return "NOT_SUPPORTED"
        case .lockout: return "LOCKOUT"
        default: return "NOT_AVAILABLE"
        }
    }

    // MARK: - Encryption keys

    func fetchEncryptionKey(_ args: PAJSArguments, _ promise: PAJSPromise) throws {
        let sdk = try sdk(args)
        let auth = try authentication(args.required(1))
        _ = sdk.fetchEncryptionKey(auth, index: try args.required(2)) { encryptionKey, error in
            promise.complete(encryptionKey, error, keeping: auth) { $0.sensitiveData.base64EncodedString() }
        }
    }

    func fetchSecureVaultKey(_ args: PAJSArguments, _ promise: PAJSPromise) throws {
        let instanceId: String = try args.required(0)
        let sdk = try sdk(args)
        let keyIdentifier: PowerAuthSecureVaultKeyId
        switch try args.required(2) as String {
        case "knowledge": keyIdentifier = .knowledge
        case "knowledgeOrBiometry": keyIdentifier = .knowledgeOrBiometry
        default: throw PAJSError.wrongParameter("Unknown Secure Vault key identifier")
        }
        let auth = try authentication(args.required(1))
        _ = sdk.fetchSecureVaultKey(authentication: auth, keyIdentifier: keyIdentifier) { vaultKey, error in
            promise.complete(vaultKey, error, keeping: auth) {
                try self.objectRegister.register($0, ifOwnerMatches: sdk, ownerId: instanceId, policies: [.keepAlive(PAJSConstants.secureVaultKeyKeepAliveTime)])
            }
        }
    }

    /// Index and key size bounds are validated in `PowerAuthSecureVaultKey.deriveKey()` in JavaScript.
    func deriveSecureVaultKey(_ args: PAJSArguments, _ promise: PAJSPromise) throws {
        guard let vaultKey = objectRegister.touchObject(withId: try args.required(0), as: PowerAuthSecureVaultKey.self) else {
            throw PAJSError(PAJSErrorCode.invalidNativeObject, "Secure Vault key object is no longer valid.")
        }
        let derivedKey = try vaultKey.deriveKey(withIndex: args.required(1), keySize: args.required(2))
        promise.resolve(derivedKey.sensitiveData.base64EncodedString())
    }
}
