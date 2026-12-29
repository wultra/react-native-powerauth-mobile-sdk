package com.wultra.android.powerauth.cdv.util

import com.wultra.android.powerauth.bridge.toList
import com.wultra.android.powerauth.bridge.toReadableType
import org.json.JSONArray


/**
 * Cordova implementation of readable array.
 *
 * It's not in fact native, it's based on Kotlin collections.
 */
open class ReadableNativeArray(srcList: List<Any?>) : ReadableArray {

    protected val _mutableList = srcList.toMutableList()
    protected val list: List<Any?> = _mutableList
    
    constructor(jsonArray: JSONArray) : this(jsonArray.toList())

    override fun getArray(index: Int): ReadableArray {
        @Suppress("UNCHECKED_CAST")
        return ReadableNativeArray(list[index] as List<Any?>)
    }

    override fun getBoolean(index: Int): Boolean {
        return list[index] as Boolean
    }

    override fun getDouble(index: Int): Double {
        return (list[index] as Number).toDouble()
    }

    override fun getDynamic(index: Int): Dynamic {
        return NativeDynamic(list[index])
    }

    override fun getInt(index: Int): Int {
        return (list[index] as Number).toInt()
    }

    override fun getLong(index: Int): Long {
        return (list[index] as Number).toLong()
    }

    override fun getMap(index: Int): ReadableMap {
        @Suppress("UNCHECKED_CAST")
        return ReadableNativeMap(list[index] as Map<String, Any?>)
    }

    override fun getString(index: Int): String? {
        return list[index] as String?
    }

    override fun getType(index: Int): ReadableType {
        return list[index].toReadableType()
    }

    override fun isNull(index: Int): Boolean {
        return list[index] == null
    }

    override fun size(): Int {
        return list.size
    }

    override fun toArrayList(): ArrayList<Any> {
        val l = list.filterNotNull().map {
            when (it) {
                is ReadableMap -> it.toHashMap()
                is ReadableArray -> it.toArrayList()
                else -> it
            }
        }
        return ArrayList(l)
    }
}

