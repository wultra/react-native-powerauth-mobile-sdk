//
// Copyright 2026 Wultra s.r.o.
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
import { NativeObjectRegister, PowerAuth, PowerAuthCryptoUtils, PowerAuthErrorCode, PowerAuthPassword, PowerAuthStorageType, PowerAuthStorageUtils } from "react-native-powerauth-mobile-sdk";
import { TestWithActivation } from "./helpers/TestWithActivation";

/**
 * Tests of the native `call` method that all calls from JavaScript go through.
 */
export class NativeBridgeTests extends TestWithActivation {

    shouldCreateActivationBeforeTest(): boolean {
        return false
    }

    async testMissingArgument() {
        await expect(async () => await PowerAuthCryptoUtils.hashSha256(undefined as any)).toThrow({ errorCode: PowerAuthErrorCode.WRONG_PARAMETER })
        await expect(async () => await PowerAuthCryptoUtils.hashSha256(null as any)).toThrow({ errorCode: PowerAuthErrorCode.WRONG_PARAMETER })
        await expect(async () => await (NativeObjectRegister as any).isValidNativeObject()).toThrow({ errorCode: PowerAuthErrorCode.WRONG_PARAMETER })
    }

    async testWrongArgumentType() {
        await expect(async () => await PowerAuthCryptoUtils.hashSha256(42 as any)).toThrow({ errorCode: PowerAuthErrorCode.WRONG_PARAMETER })
        await expect(async () => await PowerAuthCryptoUtils.randomBytes("16" as any)).toThrow({ errorCode: PowerAuthErrorCode.WRONG_PARAMETER })
        await expect(async () => await PowerAuthCryptoUtils.randomBytes(true as any)).toThrow({ errorCode: PowerAuthErrorCode.WRONG_PARAMETER })
        await expect(async () => await PowerAuthCryptoUtils.randomBytes(16.5)).toThrow({ errorCode: PowerAuthErrorCode.WRONG_PARAMETER })
    }

    async testUnknownMethod() {
        await expect(async () => await (NativeObjectRegister as any).unknownMethod()).toThrow({ errorCode: PowerAuthErrorCode.REACT_NATIVE_ERROR })
    }

    async testObjectIdIsNotAnInstance() {
        const password = new PowerAuthPassword()
        const { objectId } = await password.toRawPassword()
        expect(await new PowerAuth(objectId!).isConfigured()).toBe(false)
        await password.release()
    }

    async testCallsKeepTheirOrder() {
        const key = `test_order_${Date.now()}`
        const writes = Array.from({ length: 50 }, (_, i) => PowerAuthStorageUtils.setString(key, `${i}`, PowerAuthStorageType.STANDARD))
        const lastValue = PowerAuthStorageUtils.getString(key, PowerAuthStorageType.STANDARD)
        await Promise.all(writes)
        expect(await lastValue).toBe("49")
        await PowerAuthStorageUtils.remove(key, PowerAuthStorageType.STANDARD)
    }
}
