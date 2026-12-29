//
// Copyright 2022 Wultra s.r.o.
//
// Licensed under the Apache License, Version 2.0 (the "License");
// you may not use this file except in compliance with the License.
// You may obtain a copy of the License at
//
// http://www.apache.org/licenses/LICENSE-2.0
//
// Unless required by applicable law or agreed to in writing, software
// distributed under the License is distributed on an "AS IS" BASIS,
// WITHOUT WARRANTIES OR CONDITIONS OF ANY KIND, either express or implied.
// See the License for the specific language governing permissions and
// limitations under the License.
//

import { expect } from "mobile-testbed";
import { Platform } from "react-native";
import { TestWithActivation } from "./helpers/TestWithActivation";
import { isBiometryEnrolledForTests } from "../src/IntegrationUtils";
import { PowerAuthActivation, PowerAuthActivationState, PowerAuthAlgorithm, PowerAuthAuthentication, PowerAuthErrorCode } from "react-native-powerauth-mobile-sdk";

function withTimeout<T>(operation: Promise<T>, timeoutMs: number = 10_000): Promise<T> {
    return new Promise((resolve, reject) => {
        const timeout = setTimeout(() => reject(new Error(`Operation did not complete within ${timeoutMs} ms`)), timeoutMs)
        operation.then(
            value => {
                clearTimeout(timeout)
                resolve(value)
            },
            error => {
                clearTimeout(timeout)
                reject(error)
            }
        )
    })
}

export class PowerAuth_ActivationTests extends TestWithActivation {

    async beforeAll(): Promise<void> {
        await super.beforeAll()
        this.printDebugMessages = false
    }

    shouldCreateActivationBeforeTest(): boolean {
        const n = this.currentTestName
        return n !== 'testCreateActivationWithBareCode' &&
               n !== 'testCreateActivationWithSignedCode'
    }

    async createActivationTest(useSignature: boolean) {
        const sdk = this.helper.sdk
        const persistence = PowerAuthAuthentication.persistWithPassword(this.credentials.validPassword)
        const invalidPersistence = PowerAuthAuthentication.persistWithPassword(this.credentials.invalidPassword)
        expect(sdk).toBeDefined()

        expect(await sdk.canStartActivation()).toBe(true)
        expect(await sdk.hasPendingActivation()).toBe(false)
        expect(await sdk.hasValidActivation()).toBe(false)
        expect(await sdk.getActivationIdentifier()).toBeUndefined()
        expect(await sdk.getActivationFingerprint()).toBeUndefined()
        expect(await sdk.getExternalPendingOperation()).toBeUndefined()
        expect(await sdk.hasProtocolUpgradeAvailable()).toBe(false)
        expect(await sdk.hasPendingProtocolUpgrade()).toBe(false)

        await this.runFailingMethodsDuringActivation('BEGIN', PowerAuthErrorCode.MISSING_ACTIVATION, PowerAuthErrorCode.MISSING_ACTIVATION)
        await expect(async () => await sdk.persistActivation(this.credentials.invalidKnowledge))
            .toThrow({errorCode: PowerAuthErrorCode.WRONG_PARAMETER})
        await expect(async () => await sdk.persistActivation(invalidPersistence)).toThrow({errorCode: PowerAuthErrorCode.INVALID_ACTIVATION_STATE})

        // [ 1 ] Prepare activation on the server
        const detail = await this.helper.createActivation()
        expect(detail.activationCode).toBeDefined()
        expect(detail.activationCodeSignature).toBeDefined()
        const code = useSignature
            ? `${detail.activationCode}#${detail.activationCodeSignature}`
            : `${detail.activationCode}`
        // [ 2 ] Create activation locally, don't wait for promise completion, we need to test 
        //       a pending state
        const activation = PowerAuthActivation.createWithActivationCode(code, 'RN')
        const result = await sdk.createActivation(activation)
        expect(result).toBeDefined()
        expect(result.activationFingerprint).toBeDefined()

        const expectedFetchError = Platform.OS === 'android'
            ? PowerAuthErrorCode.MISSING_ACTIVATION
            : PowerAuthErrorCode.PENDING_ACTIVATION
        await this.runFailingMethodsDuringActivation('AFTER_CREATE', expectedFetchError, PowerAuthErrorCode.MISSING_ACTIVATION)
        await expect(async () => await sdk.createActivation(activation)).toThrow({errorCode: PowerAuthErrorCode.INVALID_ACTIVATION_STATE})
        
        // Key-exchange should be completed now, so activation Id and fingerprint is now available.
        expect(await sdk.canStartActivation()).toBe(false)
        expect(await sdk.hasPendingActivation()).toBe(true)
        expect(await sdk.hasValidActivation()).toBe(false)

        let activationId = await sdk.getActivationIdentifier()
        let activationFingerprint = await sdk.getActivationFingerprint()
        expect(activationId).toBeDefined()
        expect(activationFingerprint).toBeDefined()

        let activationDetail = await this.helper.getRegistrationDetail()

        expect(activationId).toBe(activationDetail.registrationId)

        // [ 3 ] Now persist activation locally
        await expect(async () => await sdk.persistActivation(this.credentials.knowledge))
            .toThrow({errorCode: PowerAuthErrorCode.WRONG_PARAMETER})
        await sdk.persistActivation(persistence)

        activationId = await sdk.getActivationIdentifier()
        activationFingerprint = await sdk.getActivationFingerprint()
        expect(activationId).toBeDefined()
        expect(activationFingerprint).toBeDefined()

        expect(await sdk.canStartActivation()).toBe(false)
        expect(await sdk.hasPendingActivation()).toBe(false)
        expect(await sdk.hasValidActivation()).toBe(true)
        expect(await sdk.hasProtocolUpgradeAvailable()).toBe(false)
        expect(await sdk.hasPendingProtocolUpgrade()).toBe(false)

        activationDetail = await this.helper.getRegistrationDetail()
        expect(activationId).toBe(activationDetail.registrationId)
        expect(result.activationFingerprint).toBe(activationFingerprint)

        // Fetch status now

        let state = (await sdk.fetchActivationStatus()).state

        // Validate status

        if (state !== PowerAuthActivationState.PENDING_COMMIT) {
            if (state === PowerAuthActivationState.ACTIVE) {
                this.reportWarning(`State should be PENDING_COMMIT but is ACTIVE`)
            } else {
                this.reportFailure(`State should be PENDING_COMMIT but is ${state}`)
            }
        }
        // [ 4 ] Commit activation on the server, if required
        
        await this.helper.commitActivation()
        state = (await sdk.fetchActivationStatus()).state
        expect(state).toBe(PowerAuthActivationState.ACTIVE)
        

        expect(await sdk.canStartActivation()).toBe(false)
        expect(await sdk.hasPendingActivation()).toBe(false)
        expect(await sdk.hasValidActivation()).toBe(true)

        await expect(async () => await sdk.createActivation(activation)).toThrow({errorCode: PowerAuthErrorCode.INVALID_ACTIVATION_STATE})
        await expect(async () => await sdk.persistActivation(invalidPersistence)).toThrow({errorCode: PowerAuthErrorCode.INVALID_ACTIVATION_STATE})

        expect(await sdk.canStartActivation()).toBe(false)
        expect(await sdk.hasPendingActivation()).toBe(false)
        expect(await sdk.hasValidActivation()).toBe(true)
    }

    async runFailingMethodsDuringActivation(stage: string, expectedFetchError: PowerAuthErrorCode, expectedError: PowerAuthErrorCode) {
        const sdk = this.sdk
        this.debugInfo(`Evaluating wrong API usage in ${stage}`)
        const deviceSigningError =
            await sdk.currentAlgorithm !== PowerAuthAlgorithm.LEGACY && await sdk.hasPendingActivation()
                ? PowerAuthErrorCode.INVALID_ACTIVATION_STATE
                : expectedError
        // Fetch has a slightly different error handling, so it needs a different error code than other API functions.
        // TODO: This should be unified in future versions
        await expect(async () => await sdk.fetchActivationStatus()).toThrow({errorCode: expectedFetchError})
        await expect(async () => await sdk.removeActivationWithAuthentication(this.credentials.invalidKnowledge))
            .toThrow({errorCode: expectedError})
        // Native SDKs use different error codes for invalid transitional activation states.
        await expect(async () => await sdk.authenticationHeaderForRequestWithParams(this.credentials.knowledge, 'GET', '/some/uriid')).toThrow()
        await expect(async () => await sdk.authenticationHeaderForRequestWithBody(this.credentials.knowledge, 'POST', '/some/uriid', undefined)).toThrow()
        await expect(async () => await withTimeout(
            sdk.offlineAuthenticationCode(this.credentials.knowledge, '/some/uriid', 'MDEyMzQ1Njc4OWFiY2RlZg==', undefined)
        )).toThrow()
        await expect(async () => await sdk.changePassword(this.credentials.validPassword, this.credentials.invalidPassword))
            .toThrow({errorCode: expectedError})
        // On Android without enrolled biometry, addBiometryFactor opens the system enrollment UI
        // instead of failing in-process. Only exercise this negative path when biometry is ready.
        if (await isBiometryEnrolledForTests(sdk)) {
            await expect(async () => await sdk.addBiometryFactor(this.credentials.validPassword)).toThrow()
        } else {
            this.debugInfo(`Skipping addBiometryFactor invalid-state check in ${stage} - biometry not enrolled`)
        }
        if (await sdk.currentAlgorithm === PowerAuthAlgorithm.LEGACY) {
            await expect(async () => await sdk.fetchEncryptionKey(this.credentials.knowledge, 99)).toThrow({errorCode: expectedError})
        }
        await expect(async () => await sdk.signDataWithDevicePrivateKey(this.credentials.knowledge, 'Data', 'UTF8'))
            .toThrow({errorCode: deviceSigningError})
        await expect(async () => await sdk.validatePassword(this.credentials.validPassword))
            .toThrow({errorCode: expectedError})

        // TODO: following functions should fail and not return false or some different error
        expect(await sdk.verifyServerSignedData('c2lnbmF0dXJl', 'c2lnbmF0dXJl', false)).toBe(false)
        expect(await sdk.unsafeChangePassword(this.credentials.validPassword, this.credentials.invalidPassword)).toBe(false)
        await expect(async () => await sdk.removeBiometryFactor()).toThrow({errorCode: expectedError})
    }

    async testPersistenceAuthenticationCannotAuthorizeRequests() {
        const expectedError = { errorCode: PowerAuthErrorCode.WRONG_PARAMETER }
        await expect(async () =>
            await this.sdk.removeActivationWithAuthentication(this.credentials.persistence)
        ).toThrow(expectedError)
        if (await this.sdk.currentAlgorithm === PowerAuthAlgorithm.LEGACY) {
            await expect(async () =>
                await this.sdk.fetchEncryptionKey(this.credentials.persistence, 1)
            ).toThrow(expectedError)
        }
        await expect(async () =>
            await this.sdk.signDataWithDevicePrivateKey(this.credentials.persistence, 'Data', 'UTF8')
        ).toThrow(expectedError)
    }

    // Actual tests starts here

    async testCreateActivationWithBareCode() {
        return await this.createActivationTest(false)
    }
    
    async testCreateActivationWithSignedCode() {
        return await this.createActivationTest(true)
    }
    
    async testFetchActivationStatus() {
        expect(await this.sdk.hasValidActivation()).toBe(true)

        let status = await this.sdk.fetchActivationStatus()
        expect(status.state).toBe(PowerAuthActivationState.ACTIVE)
        expect(status.blockExpirationTime).toBeNull()
        await this.helper.changeActivation("BLOCK")

        status = await this.sdk.fetchActivationStatus()
        expect(status.state).toBe(PowerAuthActivationState.BLOCKED)
        // Only a temporary block has an expiration time, in milliseconds since the Unix epoch.
        if (status.blockExpirationTime !== null) {
            const now = await this.sdk.timeSynchronizationService.currentTime()
            expect(Math.abs(status.blockExpirationTime - now) < 365 * 24 * 60 * 60 * 1000).toBe(true)
        }

        await this.helper.changeActivation("UNBLOCK")
        status = await this.sdk.fetchActivationStatus()
        expect(status.state).toBe(PowerAuthActivationState.ACTIVE)
        expect(status.blockExpirationTime).toBeNull()

        await this.helper.removeRegistration()
        status = await this.sdk.fetchActivationStatus()
        expect(status.state).toBe(PowerAuthActivationState.REMOVED)
        expect(await this.sdk.hasValidActivation()).toBe(true)

        await this.sdk.removeActivationLocal()
        expect(await this.sdk.hasValidActivation()).toBe(false)
    }

    async testActivationRemove() {
        await this.sdk.removeActivationWithAuthentication(this.credentials.knowledge)
        expect(await this.sdk.hasValidActivation()).toBe(false)
    }

    async testIdentityAttributesWithNonStringValue() {
        // Android ignores attributes that are not strings.
        if (Platform.OS !== 'ios') {
            return
        }
        await this.sdk.removeActivationLocal()
        const activation = PowerAuthActivation.createWithIdentityAttributes({ username: 'john', pin: 1234 }, 'RN')
        await expect(async () => await this.sdk.createActivation(activation))
            .toThrow({ errorCode: PowerAuthErrorCode.INVALID_ACTIVATION_OBJECT })
        expect(await this.sdk.canStartActivation()).toBe(true)
    }

    async testOidcActivationData() {
        const sdk = this.helper.sdk
        expect(sdk).toBeDefined()
        if (await sdk.hasValidActivation()) {
            await sdk.removeActivationLocal()
        }

        // Same initial assertions as createActivationTest()
        expect(await sdk.canStartActivation()).toBe(true)
        expect(await sdk.hasPendingActivation()).toBe(false)
        expect(await sdk.hasValidActivation()).toBe(false)
        expect(await sdk.getActivationIdentifier()).toBeUndefined()
        expect(await sdk.getActivationFingerprint()).toBeUndefined()
        expect(await sdk.getExternalPendingOperation()).toBeUndefined()

        // OIDC activation with codeVerifier (made up -> expect server/response error)
        const oidcParameters1 = {
            providerId: 'exampleProvider',
            code: 'ABCDEFG1234567890',
            nonce: 'K1mP3rT9bQ8lV6zN7sW2xY4dJ5oU0fA1gH29o',
            codeVerifier: 'G3hsI1KZX1o~K0p-5lT3F7yZ4bC8dE2jX9aQ6nO2rP3uS7wT5mV8jW1oY6xB3sD09tR4vU3qM1nG7kL6hV5wY2pJ0aF3eK9dQ8xN4mS2zB7oU5tL1cJ3vX6yP8rE2wO9n'
        };

        const activation1 = PowerAuthActivation.createWithOIDCParameters(
            oidcParameters1,
            'RN OIDC Test'
        )
        activation1.extras = 'Some extras'
        activation1.customAttributes = { key1: 'value1', key2: 2 }

        await expect(async () => await sdk.createActivation(activation1))
            .toThrow({ errorCode: PowerAuthErrorCode.NETWORK_ERROR })

        // After failure, state should remain unchanged
        expect(await sdk.canStartActivation()).toBe(true)
        expect(await sdk.hasPendingActivation()).toBe(false)
        expect(await sdk.hasValidActivation()).toBe(false)
        expect(await sdk.getActivationIdentifier()).toBeUndefined()
        expect(await sdk.getActivationFingerprint()).toBeUndefined()

        // OIDC activation without codeVerifier (still made up -> expect server/response error)
        const oidcParameters2 = {
            providerId: 'exampleProvider',
            code: 'ABCDEFG1234567890',
            nonce: 'K1mP3rT9bQ8lV6zN7sW2xY4dJ5oU0fA1gH29o'
        };

        const activation2 = PowerAuthActivation.createWithOIDCParameters(
            oidcParameters2,
            'RN OIDC Test'
            // no codeVerifier
        )

        await expect(async () => await sdk.createActivation(activation2))
            .toThrow({ errorCode: PowerAuthErrorCode.NETWORK_ERROR })
            
        // Still unchanged
        expect(await sdk.canStartActivation()).toBe(true)
        expect(await sdk.hasPendingActivation()).toBe(false)
        expect(await sdk.hasValidActivation()).toBe(false)
        expect(await sdk.getActivationIdentifier()).toBeUndefined()
        expect(await sdk.getActivationFingerprint()).toBeUndefined()

        // Invalid OIDC parameters: empty code -> expect invalid activation object
        const oidcParameters3 = {
            providerId: 'exampleProvider',
            code: '',
            nonce: 'K1mP3rT9bQ8lV6zN7sW2xY4dJ5oU0fA1gH29o'
        };

        const activation3 = PowerAuthActivation.createWithOIDCParameters(
            oidcParameters3,
            'RN OIDC Test',
        )

        await expect(async () => await sdk.createActivation(activation3))
            .toThrow({ errorCode: PowerAuthErrorCode.INVALID_ACTIVATION_OBJECT })

        // Final sanity: still no activation created
        expect(await sdk.canStartActivation()).toBe(true)
        expect(await sdk.hasPendingActivation()).toBe(false)
        expect(await sdk.hasValidActivation()).toBe(false)
        expect(await sdk.getActivationIdentifier()).toBeUndefined()
        expect(await sdk.getActivationFingerprint()).toBeUndefined()
    }
}
