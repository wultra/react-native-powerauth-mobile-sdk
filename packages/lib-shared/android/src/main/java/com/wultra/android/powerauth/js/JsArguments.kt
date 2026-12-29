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

import com.wultra.android.powerauth.bridge.Dynamic
import com.wultra.android.powerauth.bridge.ReadableArray
import com.wultra.android.powerauth.bridge.ReadableMap
import com.wultra.android.powerauth.bridge.ReadableType

/**
 * Positional arguments of a JavaScript call. The `opt*` functions return `null` for a missing argument, `undefined`
 * and `null`. A missing argument, or an argument of a different type, is reported as `WRONG_PARAMETER`.
 */
internal class JsArguments(private val values: ReadableArray) {

    fun string(index: Int): String = optString(index) ?: throw missing(index)

    fun optString(index: Int): String? = if (has(index, ReadableType.String)) values.getString(index) else null

    fun map(index: Int): ReadableMap = optMap(index) ?: throw missing(index)

    fun optMap(index: Int): ReadableMap? = if (has(index, ReadableType.Map)) values.getMap(index) else null

    fun optArray(index: Int): ReadableArray? = if (has(index, ReadableType.Array)) values.getArray(index) else null

    fun boolean(index: Int): Boolean {
        return if (has(index, ReadableType.Boolean)) values.getBoolean(index) else throw missing(index)
    }

    fun double(index: Int): Double {
        return if (has(index, ReadableType.Number)) values.getDouble(index) else throw missing(index)
    }

    fun int(index: Int): Int {
        val value = double(index)
        val result = value.toInt()
        if (result.toDouble() != value) {
            throw WrapperException(Errors.EC_WRONG_PARAMETER, "Argument $index must be an integer")
        }
        return result
    }

    /** Password is a string or an object with the identifier of the native password. */
    fun password(index: Int): Dynamic? = if (isMissing(index)) null else values.getDynamic(index)

    private fun isMissing(index: Int): Boolean = index >= values.size() || values.isNull(index)

    private fun has(index: Int, type: ReadableType): Boolean {
        if (isMissing(index)) {
            return false
        }
        if (values.getType(index) != type) {
            throw WrapperException(Errors.EC_WRONG_PARAMETER, "Argument $index must be $type")
        }
        return true
    }

    private fun missing(index: Int) = WrapperException(Errors.EC_WRONG_PARAMETER, "Argument $index is missing")
}
