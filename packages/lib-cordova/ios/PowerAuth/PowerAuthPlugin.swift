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

import Cordova
import Foundation

/// Connects the shared bridge to Cordova.
@objc(PowerAuthPlugin)
public final class PowerAuthPlugin: CDVPlugin {

    private let bridge = PowerAuthBridge()

    public override func dispose() {
        bridge.invalidate()
        super.dispose()
    }

    /// Arguments of the command are the module name, the method name and an array with the method's arguments.
    /// `NativeBridge.ts` unwraps the result and creates the error.
    @objc(call:)
    func call(_ command: CDVInvokedUrlCommand) {
        let promise = PAJSPromise(
            resolve: { value in
                self.send(.ok, ["result": PAJS.nullable(value)], command)
            },
            reject: { code, message, error in
                var response = ["code": PAJS.nullable(code), "message": PAJS.nullable(message)]
                if let userInfo = (error as NSError?)?.userInfo, JSONSerialization.isValidJSONObject(userInfo) {
                    response["userInfo"] = userInfo
                }
                self.send(.error, response, command)
            }
        )
        bridge.call(command.argument(at: 0) as? String ?? "",
                    command.argument(at: 1) as? String ?? "",
                    command.argument(at: 2) as? [Any] ?? [],
                    promise)
    }

    private func send(_ status: CDVCommandStatus, _ response: [String: Any], _ command: CDVInvokedUrlCommand) {
        // The delegate is gone if the web view controller was released while the operation was running.
        commandDelegate?.send(CDVPluginResult(status: status, messageAs: response), callbackId: command.callbackId)
    }
}
