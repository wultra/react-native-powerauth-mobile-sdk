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

package com.wultra.android.powerauth.reactnative

import com.facebook.react.bridge.Promise
import com.facebook.react.bridge.ReactApplicationContext
import com.facebook.react.bridge.ReactContextBaseJavaModule
import com.facebook.react.bridge.ReactMethod
import com.facebook.react.bridge.ReadableArray
import com.facebook.react.module.annotations.ReactModule
import com.wultra.android.powerauth.js.PowerAuthBridge
import io.getlime.security.powerauth.sdk.PowerAuthSDK

/**
 * Connects the shared bridge to React Native.
 */
@ReactModule(name = PowerAuthModule.NAME)
class PowerAuthModule(context: ReactApplicationContext) : ReactContextBaseJavaModule(context) {

    private val bridge = PowerAuthBridge(context) { context.currentActivity }

    override fun getName(): String = NAME

    override fun invalidate() {
        bridge.invalidate()
        super.invalidate()
    }

    @ReactMethod
    fun call(module: String, method: String, args: ReadableArray, promise: Promise) {
        bridge.call(module, method, args, promise)
    }

    internal fun findPowerAuthSdk(instanceId: String): PowerAuthSDK? {
        return bridge.objectRegister.findObject(instanceId, PowerAuthSDK::class.java)
    }

    companion object {
        const val NAME = "PowerAuth"
    }
}
