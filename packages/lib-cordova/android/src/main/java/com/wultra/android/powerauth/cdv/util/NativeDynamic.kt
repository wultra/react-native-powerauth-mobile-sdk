package com.wultra.android.powerauth.cdv.util

import com.wultra.android.powerauth.bridge.toReadableType

/**
 * Implementation of dynamic type, based on Kotlin collections.
 */
class NativeDynamic(private val data: Any?) : Dynamic {

    override val type: ReadableType = data.toReadableType()

    override val isNull: Boolean = data == null

    @Suppress("UNCHECKED_CAST")
    override fun asArray(): ReadableArray = ReadableNativeArray(data as List<Any?>)

    override fun asBoolean(): Boolean = data as Boolean

    override fun asDouble(): Double = (data as Number).toDouble()

    override fun asInt(): Int = (data as Number).toInt()

    @Suppress("UNCHECKED_CAST")
    override fun asMap(): ReadableMap = ReadableNativeMap(data as Map<String, Any?>)

    override fun asString(): String = data as String

    override fun recycle() {
        // no op
    }
}
