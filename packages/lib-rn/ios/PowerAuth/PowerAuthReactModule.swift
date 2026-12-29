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
import React

/// Connects the shared bridge to React Native. The class is exported to JavaScript by `PowerAuthReactModule.m`.
/// It must be public, because Release builds hide internal classes from other targets.
@objc(PowerAuthReactModule)
public final class PowerAuthReactModule: NSObject, RCTInvalidating {

    fileprivate let bridge = PowerAuthBridge()

    @objc public static func requiresMainQueueSetup() -> Bool {
        return false
    }

    public func invalidate() {
        bridge.invalidate()
    }

    @objc(call:method:args:resolve:reject:)
    func call(_ module: String, method: String, args: [Any], resolve: @escaping RCTPromiseResolveBlock, reject: @escaping RCTPromiseRejectBlock) {
        bridge.call(module, method, args, PAJSPromise(resolve: resolve, reject: reject))
    }
}

/// Returns the native `PowerAuthSDK` instance configured from JavaScript, or `nil` if there's no such instance.
/// - Parameters:
///   - instanceId: Identifier of the instance used in JavaScript.
///   - moduleRegistry: Module registry that React Native injects into your native module.
public func liftPowerAuthSdk(_ instanceId: String, _ moduleRegistry: RCTModuleRegistry?) -> PowerAuthSDK? {
    let module = moduleRegistry?.module(forName: "PowerAuth") as? PowerAuthReactModule
    return module?.bridge.objectRegister.findObject(withId: instanceId, as: PowerAuthSDK.self)
}
