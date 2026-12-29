package com.wultra.android.powerauth.bridge

import org.json.JSONArray
import org.json.JSONObject

/** Convert the JSON object, including all nested values, into Kotlin collections. */
fun JSONObject.toMap(): Map<String, Any?> = keys().asSequence().associateWith { fromJson(get(it)) }

/** Convert the JSON array, including all nested values, into Kotlin collections. */
fun JSONArray.toList(): List<Any?> = (0 until length()).map { fromJson(get(it)) }

private fun fromJson(value: Any?): Any? = when (value) {
    is JSONArray -> value.toList()
    is JSONObject -> value.toMap()
    JSONObject.NULL -> null
    else -> value
}

fun Any?.toReadableType(): ReadableType = when (this) {
    is Boolean -> ReadableType.Boolean
    is Number -> ReadableType.Number
    is String -> ReadableType.String
    is List<*> -> ReadableType.Array
    is Map<*, *> -> ReadableType.Map
    else -> ReadableType.Null
}
