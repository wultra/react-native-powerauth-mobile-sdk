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

package com.wultra.android.powerauth.cordova.plugin

import com.wultra.android.powerauth.cdv.util.Promise
import com.wultra.android.powerauth.cdv.util.ReadableNativeArray
import com.wultra.android.powerauth.js.PowerAuthBridge
import org.apache.cordova.CallbackContext
import org.apache.cordova.CordovaInterface
import org.apache.cordova.CordovaPlugin
import org.apache.cordova.CordovaWebView
import org.json.JSONArray
import java.util.concurrent.Executors

/**
 * Connects the shared bridge to Cordova.
 */
class PowerAuthPlugin : CordovaPlugin() {

    /** One thread keeps the order of the calls and doesn't block the web view. */
    private val executor = Executors.newSingleThreadExecutor()
    private lateinit var bridge: PowerAuthBridge

    override fun initialize(cordova: CordovaInterface, webView: CordovaWebView) {
        super.initialize(cordova, webView)
        bridge = PowerAuthBridge(cordova.activity) { cordova.activity }
    }

    /**
     * Arguments of the `call` action are the module name, the method name and an array with the method's arguments.
     * `NativeBridge.ts` unwraps the result and creates the error.
     */
    override fun execute(action: String, args: JSONArray, callbackContext: CallbackContext): Boolean {
        if (action != "call") {
            return false
        }
        val module = args.getString(0)
        val method = args.getString(1)
        val methodArgs = ReadableNativeArray(args.getJSONArray(2))
        executor.execute {
            bridge.call(module, method, methodArgs, Promise(callbackContext))
        }
        return true
    }

    override fun onDestroy() {
        // Release the objects after the calls that are still waiting.
        executor.execute { bridge.invalidate() }
        executor.shutdown()
        super.onDestroy()
    }
}
