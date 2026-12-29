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

package com.wultra.android.powerauth.js

import android.content.Context
import com.wultra.android.powerauth.bridge.Promise
import com.wultra.android.powerauth.bridge.ReadableArray

/**
 * Entry point for all calls from JavaScript, shared by React Native and Cordova.
 */
class PowerAuthBridge(context: Context, activityProvider: ActivityProvider) {

    val objectRegister = ObjectRegisterJs(context.applicationContext)

    private val password = PowerAuthPasswordJsModule(objectRegister)
    private val powerAuth = PowerAuthJsModule(context, activityProvider, objectRegister, password)
    private val encryptor = PowerAuthEncryptorJsModule(context, objectRegister)
    private val passphraseMeter = PowerAuthPassphraseMeterJsModule(password)
    private val cryptoUtils = PowerAuthCryptoUtilsJsModule()
    private val storageUtils = PowerAuthStorageUtilsJsModule(context)

    /**
     * Call the method of the module. Every exception thrown on the way is reported to JavaScript here.
     */
    fun call(module: String, method: String, args: ReadableArray, promise: Promise) {
        try {
            val arguments = JsArguments(args)
            when (module) {
                "PowerAuth" -> callPowerAuth(method, arguments, promise)
                "PowerAuthPassword" -> callPassword(method, arguments, promise)
                "PowerAuthEncryptor" -> callEncryptor(method, arguments, promise)
                "PowerAuthPassphraseMeter" -> callPassphraseMeter(method, arguments, promise)
                "PowerAuthObjectRegister" -> callObjectRegister(method, arguments, promise)
                "PowerAuthCryptoUtils" -> callCryptoUtils(method, arguments, promise)
                "PowerAuthStorageUtils" -> callStorageUtils(method, arguments, promise)
                else -> throw WrapperException(Errors.EC_REACT_NATIVE_ERROR, "Unknown native module: $module")
            }
        } catch (t: Throwable) {
            Errors.rejectPromise(promise, t)
        }
    }

    /**
     * Release all native objects. Called when JavaScript is reloaded or destroyed.
     */
    fun invalidate() {
        objectRegister.invalidate()
    }

    private fun callPowerAuth(method: String, args: JsArguments, promise: Promise) {
        when (method) {
            // Configuration
            "isConfigured" -> powerAuth.isConfigured(args.string(0), promise)
            "configure" -> powerAuth.configure(args.string(0), args.map(1), args.map(2), args.map(3), args.map(4), args.map(5), promise)
            "deconfigure" -> powerAuth.deconfigure(args.string(0), promise)
            "cleanupInstanceData" -> powerAuth.cleanupInstanceData(args.string(0), args.map(1), args.map(2), args.map(3), promise)
            "getConfiguration" -> powerAuth.getConfiguration(args.string(0), promise)
            "getCurrentAlgorithm" -> powerAuth.getCurrentAlgorithm(args.string(0), promise)
            "getClientConfiguration" -> powerAuth.getClientConfiguration(args.string(0), promise)
            "getBiometryConfiguration" -> powerAuth.getBiometryConfiguration(args.string(0), promise)
            "getKeychainConfiguration" -> powerAuth.getKeychainConfiguration(args.string(0), promise)
            "getSharingConfiguration" -> powerAuth.getSharingConfiguration(args.string(0), promise)
            // Activation
            "hasValidActivation" -> powerAuth.hasValidActivation(args.string(0), promise)
            "canStartActivation" -> powerAuth.canStartActivation(args.string(0), promise)
            "hasPendingActivation" -> powerAuth.hasPendingActivation(args.string(0), promise)
            "getExternalPendingOperation" -> powerAuth.getExternalPendingOperation(args.string(0), promise)
            "fetchActivationStatus" -> powerAuth.fetchActivationStatus(args.string(0), promise)
            "createActivation" -> powerAuth.createActivation(args.string(0), args.map(1), promise)
            "persistActivation" -> powerAuth.persistActivation(args.string(0), args.map(1), promise)
            "activationIdentifier" -> powerAuth.activationIdentifier(args.string(0), promise)
            "activationFingerprint" -> powerAuth.activationFingerprint(args.string(0), promise)
            "removeActivationWithAuthentication" -> powerAuth.removeActivationWithAuthentication(args.string(0), args.map(1), promise)
            "removeActivationLocal" -> powerAuth.removeActivationLocal(args.string(0), promise)
            "hasProtocolUpgradeAvailable" -> powerAuth.hasProtocolUpgradeAvailable(args.string(0), promise)
            "hasPendingProtocolUpgrade" -> powerAuth.hasPendingProtocolUpgrade(args.string(0), promise)
            "startProtocolUpgrade" -> powerAuth.startProtocolUpgrade(args.string(0), args.password(1), args.boolean(2), promise)
            // Authentication codes and signatures
            "authenticationHeaderForRequestWithParams" -> powerAuth.authenticationHeaderForRequestWithParams(args.string(0), args.map(1), args.string(2), args.string(3), args.optMap(4), promise)
            "authenticationHeaderForRequestWithBody" -> powerAuth.authenticationHeaderForRequestWithBody(args.string(0), args.map(1), args.string(2), args.string(3), args.optString(4), promise)
            "offlineAuthenticationCode" -> powerAuth.offlineAuthenticationCode(args.string(0), args.map(1), args.string(2), args.optString(3), args.string(4), promise)
            "verifyDigitalSignature" -> powerAuth.verifyDigitalSignature(args.string(0), args.string(1), args.string(2), args.string(3), promise)
            "calculateDigitalSignature" -> powerAuth.calculateDigitalSignature(args.string(0), args.map(1), args.string(2), args.string(3), promise)
            "verifyServerSignedData" -> powerAuth.verifyServerSignedData(args.string(0), args.string(1), args.optString(2), args.boolean(3), promise)
            "signDataWithDevicePrivateKey" -> powerAuth.signDataWithDevicePrivateKey(args.string(0), args.map(1), args.string(2), args.string(3), promise)
            "verifyJwsSignature" -> powerAuth.verifyJwsSignature(args.string(0), args.string(1), args.boolean(2), args.boolean(3), args.string(4), promise)
            "calculateJwsSignature" -> powerAuth.calculateJwsSignature(args.string(0), args.map(1), args.string(2), args.optString(3), args.boolean(4), args.string(5), promise)
            "createCertificateSigningRequest" -> powerAuth.createCertificateSigningRequest(args.string(0), args.map(1), args.map(2), args.optArray(3), args.string(4), promise)
            "exportDevicePublicKeys" -> powerAuth.exportDevicePublicKeys(args.string(0), args.string(1), promise)
            // Passwords
            "validatePassword" -> powerAuth.validatePassword(args.string(0), args.password(1), promise)
            "beginPasswordChange" -> powerAuth.beginPasswordChange(args.string(0), args.password(1), promise)
            "finishPasswordChange" -> powerAuth.finishPasswordChange(args.string(0), args.password(1), args.string(2), promise)
            "unsafeChangePassword" -> powerAuth.unsafeChangePassword(args.string(0), args.password(1), args.password(2), promise)
            // Biometry
            "addBiometryFactor" -> powerAuth.addBiometryFactor(args.string(0), args.password(1), args.optMap(2), promise)
            "hasBiometryFactor" -> powerAuth.hasBiometryFactor(args.string(0), promise)
            "removeBiometryFactor" -> powerAuth.removeBiometryFactor(args.string(0), promise)
            "getBiometryInfo" -> powerAuth.getBiometryInfo(args.optString(0), promise)
            "getBiometricStatus" -> powerAuth.getBiometricStatus(args.string(0), promise)
            "isAuthenticationWithBiometricsAvailable" -> powerAuth.isAuthenticationWithBiometricsAvailable(args.string(0), promise)
            "authenticateWithBiometry" -> powerAuth.authenticateWithBiometry(args.string(0), args.optMap(1), args.boolean(2), promise)
            // Encryption keys
            "fetchEncryptionKey" -> powerAuth.fetchEncryptionKey(args.string(0), args.map(1), args.int(2), promise)
            "fetchSecureVaultKey" -> powerAuth.fetchSecureVaultKey(args.string(0), args.map(1), args.string(2), promise)
            "deriveSecureVaultKey" -> powerAuth.deriveSecureVaultKey(args.string(0), args.double(1), args.int(2), promise)
            // Tokens
            "requestAccessToken" -> powerAuth.requestAccessToken(args.string(0), args.string(1), args.map(2), promise)
            "removeAccessToken" -> powerAuth.removeAccessToken(args.string(0), args.string(1), promise)
            "hasLocalToken" -> powerAuth.hasLocalToken(args.string(0), args.string(1), promise)
            "getLocalToken" -> powerAuth.getLocalToken(args.string(0), args.string(1), promise)
            "removeLocalToken" -> powerAuth.removeLocalToken(args.string(0), args.string(1), promise)
            "removeAllLocalTokens" -> powerAuth.removeAllLocalTokens(args.string(0), promise)
            "generateAuthenticationHeaderForToken" -> powerAuth.generateAuthenticationHeaderForToken(args.string(0), args.string(1), promise)
            // User info
            "fetchUserInfo" -> powerAuth.fetchUserInfo(args.string(0), promise)
            "getLastFetchedUserInfo" -> powerAuth.getLastFetchedUserInfo(args.string(0), promise)
            // Time synchronization
            "isTimeSynchronized" -> powerAuth.isTimeSynchronized(args.string(0), promise)
            "currentTime" -> powerAuth.currentTime(args.string(0), promise)
            "localTimeAdjustment" -> powerAuth.localTimeAdjustment(args.string(0), promise)
            "localTimeAdjustmentPrecision" -> powerAuth.localTimeAdjustmentPrecision(args.string(0), promise)
            "synchronizeTime" -> powerAuth.synchronizeTime(args.string(0), promise)
            "resetTimeSynchronization" -> powerAuth.resetTimeSynchronization(args.string(0), promise)
            // Activation code
            "parseActivationCode" -> powerAuth.parseActivationCode(args.string(0), promise)
            "validateActivationCode" -> powerAuth.validateActivationCode(args.string(0), promise)
            "validateTypedCharacter" -> powerAuth.validateTypedCharacter(args.int(0), promise)
            "correctTypedCharacter" -> powerAuth.correctTypedCharacter(args.int(0), promise)

            "getEnvironmentInfo" -> powerAuth.getEnvironmentInfo(promise)
            else -> throw unknownMethod(method)
        }
    }

    private fun callPassword(method: String, args: JsArguments, promise: Promise) {
        when (method) {
            "initialize" -> password.initialize(args.boolean(0), args.optString(1), args.double(2).toInt(), promise)
            "clear" -> password.clear(args.string(0), promise)
            "length" -> password.length(args.string(0), promise)
            "isEqual" -> password.isEqual(args.string(0), args.string(1), promise)
            "addCharacter" -> password.addCharacter(args.string(0), args.int(1), promise)
            "insertCharacter" -> password.insertCharacter(args.string(0), args.int(1), args.int(2), promise)
            "removeCharacter" -> password.removeCharacter(args.string(0), args.int(1), promise)
            "removeLastCharacter" -> password.removeLastCharacter(args.string(0), promise)
            else -> throw unknownMethod(method)
        }
    }

    private fun callEncryptor(method: String, args: JsArguments, promise: Promise) {
        when (method) {
            "initialize" -> encryptor.initialize(args.string(0), args.string(1), promise)
            "canEncryptRequest" -> encryptor.canEncryptRequest(args.string(0), promise)
            "encryptRequest" -> encryptor.encryptRequest(args.string(0), args.optString(1), promise)
            "canDecryptResponse" -> encryptor.canDecryptResponse(args.string(0), promise)
            "decryptResponse" -> encryptor.decryptResponse(args.string(0), args.string(1), promise)
            else -> throw unknownMethod(method)
        }
    }

    private fun callPassphraseMeter(method: String, args: JsArguments, promise: Promise) {
        when (method) {
            "testPin" -> passphraseMeter.testPin(args.password(0), promise)
            else -> throw unknownMethod(method)
        }
    }

    private fun callObjectRegister(method: String, args: JsArguments, promise: Promise) {
        when (method) {
            "isValidNativeObject" -> objectRegister.isValidNativeObject(args.string(0), promise)
            "releaseNativeObject" -> objectRegister.releaseNativeObject(args.string(0), promise)
            "debugDump" -> objectRegister.debugDump(args.optString(0), promise)
            "debugCommand" -> objectRegister.debugCommand(args.string(0), args.map(1), promise)
            else -> throw unknownMethod(method)
        }
    }

    private fun callCryptoUtils(method: String, args: JsArguments, promise: Promise) {
        when (method) {
            "hashSha256" -> cryptoUtils.hashSha256(args.string(0), promise)
            "randomBytes" -> cryptoUtils.randomBytes(args.int(0), promise)
            else -> throw unknownMethod(method)
        }
    }

    private fun callStorageUtils(method: String, args: JsArguments, promise: Promise) {
        when (method) {
            "setString" -> storageUtils.setString(args.string(0), args.string(1), args.string(2), promise)
            "getString" -> storageUtils.getString(args.string(0), args.string(1), promise)
            "exists" -> storageUtils.exists(args.string(0), args.string(1), promise)
            "remove" -> storageUtils.remove(args.string(0), args.string(1), promise)
            else -> throw unknownMethod(method)
        }
    }

    private fun unknownMethod(method: String) =
        WrapperException(Errors.EC_REACT_NATIVE_ERROR, "Unknown native method: $method")
}
