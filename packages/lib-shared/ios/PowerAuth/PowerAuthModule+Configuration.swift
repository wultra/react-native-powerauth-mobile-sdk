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

    func isConfigured(_ instanceId: String) throws -> Bool {
        return objectRegister.findObject(withId: try nonEmpty(instanceId), as: PowerAuthSDK.self) != nil
    }

    func configure(_ args: PAJSArguments, _ promise: PAJSPromise) throws {
        let instanceId = try nonEmpty(args.required(0))
        let configuration = try nativeConfiguration(instanceId, args.required(1), sharing: args.required(5))
        let clientConfiguration = nativeClientConfiguration(try args.required(2))
        let biometricConfiguration = nativeBiometricConfiguration(try args.required(3))
        let keychainConfiguration = nativeKeychainConfiguration(try args.required(4))
        let registered = try objectRegister.register(withId: instanceId, tag: instanceId, policies: [.manual]) {
            try PowerAuthSDK(configuration: configuration,
                             biometricConfiguration: biometricConfiguration,
                             clientConfiguration: clientConfiguration,
                             keychainConfiguration: keychainConfiguration)
        }
        guard registered else {
            throw PAJSError(PAJSErrorCode.reactNativeError, "PowerAuth object with this instanceId is already configured.")
        }
        promise.resolve(true)
    }

    func deconfigure(_ args: PAJSArguments, _ promise: PAJSPromise) throws {
        objectRegister.removeAllObjects(withTag: try nonEmpty(args.required(0)))
        promise.resolve(true)
    }

    func cleanupInstanceData(_ args: PAJSArguments, _ promise: PAJSPromise) throws {
        let instanceId: String = try args.required(0)
        guard try !isConfigured(instanceId) else {
            throw PAJSError.wrongParameter("Cannot clean up data for a configured PowerAuth instance.")
        }
        let configuration = try nativeConfiguration(instanceId, args.required(1), sharing: args.required(3))
        try PowerAuthSDK.cleanupInstanceData(configuration: configuration, keychainConfiguration: nativeKeychainConfiguration(args.required(2)))
        promise.resolve(nil)
    }

    // MARK: - Native to JavaScript

    func configuration(of sdk: PowerAuthSDK) throws -> [String: Any] {
        let configuration = sdk.configuration
        return [
            "configuration": configuration.configuration,
            "baseEndpointUrl": configuration.baseEndpointUrl,
            "algorithm": try Self.algorithmName(configuration.algorithm),
            "offlineAuthenticationCodeComponentLength": configuration.offlineAuthenticationCodeComponentLength,
        ]
    }

    func clientConfiguration(of sdk: PowerAuthSDK) -> [String: Any] {
        let configuration = sdk.clientConfiguration
        return [
            "enableUnsecureTraffic": configuration.sslValidationStrategy is PowerAuthClientSslNoValidationStrategy,
            "connectionTimeout": configuration.defaultRequestTimeout,
            "readTimeout": configuration.defaultRequestTimeout,
        ]
    }

    func biometryConfiguration(of sdk: PowerAuthSDK) -> [String: Any] {
        let configuration = sdk.biometricConfiguration
        return [
            "invalidateBiometricFactorAfterChange": configuration.invalidateBiometricFactorAfterChange,
            "fallbackToDevicePasscode": configuration.allowFallbackToDevicePasscode,
            "confirmBiometricAuthentication": false,
            "authenticateOnBiometricKeySetup": true,
            "fallbackToSharedBiometryKey": true,
            "useLegacySymmetricKey": false,
        ]
    }

    func sharingConfiguration(of sdk: PowerAuthSDK) -> [String: Any]? {
        guard let configuration = sdk.configuration.sharingConfiguration else {
            return nil
        }
        var result: [String: Any] = [
            "appGroup": configuration.appGroup,
            "appIdentifier": configuration.appIdentifier,
            "keychainAccessGroup": configuration.keychainAccessGroup,
        ]
        result["sharedMemoryIdentifier"] = configuration.sharedMemoryIdentifier
        return result
    }

    static func algorithmName(_ algorithm: PowerAuthAlgorithm) throws -> String {
        guard let name = algorithms.first(where: { $0.value == algorithm })?.key else {
            throw PAJSError.wrongParameter("Native SDK returned an unknown PowerAuth algorithm.")
        }
        return name
    }

    // MARK: - JavaScript to native

    private static let algorithms: [String: PowerAuthAlgorithm] = [
        "legacy": .LEGACY_P256,
        "p384": .EC_P384,
        "p384l3": .EC_P384_ML_L3,
        "p384l5": .EC_P384_ML_L5,
    ]

    private func nonEmpty(_ instanceId: String) throws -> String {
        guard !instanceId.isEmpty else {
            throw PAJSError.wrongParameter("Instance identifier is an empty string")
        }
        return instanceId
    }

    private func nativeConfiguration(_ instanceId: String, _ configuration: [String: Any], sharing: [String: Any]) throws -> PowerAuthConfiguration {
        let baseEndpointUrl = configuration["baseEndpointUrl"] as? String ?? ""
        let configurationString = configuration["configuration"] as? String ?? ""
        let config: PowerAuthConfiguration
        if let algorithmName = configuration["algorithm"] as? String {
            guard let algorithm = Self.algorithms[algorithmName] else {
                throw PAJSError.wrongParameter("Unknown PowerAuth algorithm: \(algorithmName)")
            }
            config = PowerAuthConfiguration(instanceId: instanceId, baseEndpointUrl: baseEndpointUrl, configuration: configurationString, algorithm: algorithm)
        } else {
            config = PowerAuthConfiguration(instanceId: instanceId, baseEndpointUrl: baseEndpointUrl, configuration: configurationString)
        }
        if let componentLength = configuration["offlineAuthenticationCodeComponentLength"] as? NSNumber {
            config.offlineAuthenticationCodeComponentLength = componentLength.uintValue
        }
        if sharing["isProvided"] as? Bool == true {
            let sharingConfig = PowerAuthSharingConfiguration(appGroup: sharing["appGroup"] as? String ?? "",
                                                              appIdentifier: sharing["appIdentifier"] as? String ?? "",
                                                              keychainAccessGroup: sharing["keychainAccessGroup"] as? String ?? "")
            sharingConfig.sharedMemoryIdentifier = sharing["sharedMemoryIdentifier"] as? String
            config.sharingConfiguration = sharingConfig
        }
        do {
            try config.validateConfiguration()
        } catch {
            throw PAJSError(PAJSErrorCode.wrongParameter, error.localizedDescription, cause: error)
        }
        return config
    }

    private func nativeClientConfiguration(_ configuration: [String: Any]) -> PowerAuthClientConfiguration {
        let config = PowerAuthClientConfiguration.sharedInstance().copy() as! PowerAuthClientConfiguration
        config.defaultRequestTimeout = configuration["connectionTimeout"] as? Double ?? 0
        if configuration["enableUnsecureTraffic"] as? Bool == true {
            config.sslValidationStrategy = PowerAuthClientSslNoValidationStrategy()
        }

        var interceptors = [PowerAuthHttpRequestInterceptor]()
        for case let header as [String: Any] in configuration["customHttpHeaders"] as? [Any] ?? [] {
            if let name = header["name"] as? String, let value = header["value"] as? String {
                interceptors.append(PowerAuthCustomHeaderRequestInterceptor(headerKey: name, value: value))
            }
        }
        if let basicAuth = configuration["basicHttpAuthentication"] as? [String: Any],
           let username = basicAuth["username"] as? String,
           let password = basicAuth["password"] as? String {
            interceptors.append(PowerAuthBasicHttpAuthenticationRequestInterceptor(username: username, password: password))
        }
        config.requestInterceptors = interceptors
        return config
    }

    private func nativeBiometricConfiguration(_ configuration: [String: Any]) -> PowerAuthBiometricConfiguration {
        let config = PowerAuthBiometricConfiguration()
        if let invalidateAfterChange = configuration["invalidateBiometricFactorAfterChange"] as? Bool ?? configuration["linkItemsToCurrentSet"] as? Bool {
            config.invalidateBiometricFactorAfterChange = invalidateAfterChange
        }
        if let fallbackToDevicePasscode = configuration["fallbackToDevicePasscode"] as? Bool {
            config.allowFallbackToDevicePasscode = fallbackToDevicePasscode
        }
        return config
    }

    /// Preserves deprecated Apple keychain settings for existing applications. New applications
    /// should use `PowerAuthSharingConfiguration`.
    private func nativeKeychainConfiguration(_ configuration: [String: Any]) -> PowerAuthKeychainConfiguration {
        let config = PowerAuthKeychainConfiguration.sharedInstance().copy() as! PowerAuthKeychainConfiguration
        config.keychainAttribute_AccessGroup = configuration["accessGroupName"] as? String
        config.keychainAttribute_UserDefaultsSuiteName = configuration["userDefaultsSuiteName"] as? String
        return config
    }
}
