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

import PowerAuth2
import React
import ReactNativePowerauthMobileSdk

/// Tests that a native module of an application can access `PowerAuthSDK` configured from JavaScript.
@objc(LiftPowerAuthSdkModule)
final class LiftPowerAuthSdkModule: NSObject {

  /// Injected by React Native.
  @objc weak var moduleRegistry: RCTModuleRegistry?

  @objc static func requiresMainQueueSetup() -> Bool {
    false
  }

  /// Resolves the instance identifier read from the native object, or `null` if there's no such object.
  @objc(liftedInstanceId:resolve:reject:)
  func liftedInstanceId(_ instanceId: String, resolve: RCTPromiseResolveBlock, reject: RCTPromiseRejectBlock) {
    let sdk: PowerAuthSDK? = liftPowerAuthSdk(instanceId, moduleRegistry)
    resolve(sdk?.configuration.instanceId)
  }
}
