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

import { NativeModules } from "react-native"
import { expect } from "mobile-testbed";
import { TestWithActivation } from "./helpers/TestWithActivation";

/**
 * Tests access to the native `PowerAuthSDK` object from a native module of the application. Not available on Cordova.
 */
export class LiftPowerAuthSdkTests extends TestWithActivation {

    shouldCreateActivationBeforeTest(): boolean {
        return false
    }

    async testLiftConfiguredInstance() {
        const { instanceId } = this.sdk
        expect(await NativeModules.LiftPowerAuthSdkModule.liftedInstanceId(instanceId)).toBe(instanceId)

        await this.sdk.deconfigure()
        expect(await NativeModules.LiftPowerAuthSdkModule.liftedInstanceId(instanceId)).toBeNullish()
    }
}
