package com.wultra.android.powerauth.cdv.util

import com.wultra.android.powerauth.bridge.toReadableType
import java.util.HashMap

/**
 * Cordova implementation of readable map.
 *
 * It's not in fact native, it's based on Kotlin collections.
 */
open class ReadableNativeMap(srcMap: Map<String, Any?>) : ReadableMap {

    protected val _mutableMap = srcMap.toMutableMap()
    protected val map: Map<String, Any?> = _mutableMap

    override val entryIterator: Iterator<Map.Entry<String, Any>>
        get() = map.filter { entry -> entry.value == null }
            .map { 
                @Suppress("UNCHECKED_CAST")
                it as Map.Entry<String, Any> 
            }
            .iterator()

    override fun getArray(name: String): ReadableArray? {
        return map[name]?.let {
            @Suppress("UNCHECKED_CAST")
            ReadableNativeArray(it as List<Any?>)
        }
    }

    override fun getBoolean(name: String): Boolean {
        return map[name] as Boolean
    }

    override fun getDouble(name: String): Double {
        return (map[name] as Number).toDouble()
    }

    override fun getDynamic(name: String): Dynamic {
        return NativeDynamic(map[name])
    }

    override fun getInt(name: String): Int {
        return (map[name] as Number).toInt()
    }

    override fun getLong(name: String): Long {
        return (map[name] as Number).toLong()
    }

    override fun getMap(name: String): ReadableMap? {
        return map[name]?.let {
            @Suppress("UNCHECKED_CAST")
            ReadableNativeMap(it as Map<String, Any?>)
        }
    }

    override fun getString(name: String): String? {
        return map[name] as? String
    }

    override fun getType(name: String): ReadableType {
        return map[name].toReadableType()
    }

    override fun hasKey(name: String): Boolean {
        return map[name] != null
    }

    override fun isNull(name: String): Boolean {
        return map[name] == null
    }

    override fun keySetIterator(): ReadableMapKeySetIterator {
        return ReadableMapKeySetIteratorImpl(map.keys.iterator())
    }

    override fun toHashMap(): HashMap<String, Any> {
        val hm = map.map { (key,value) ->
            when (value) {
                is ReadableMap -> key to value.toHashMap()
                is ReadableArray -> key to value.toArrayList()
                else -> key to value
            }
        }.toMap()
        return HashMap<String, Any>(hm)
    }
}
