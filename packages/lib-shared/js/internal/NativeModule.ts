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

import { callNative } from "./NativeBridge";

/**
 * Create an object that forwards every method defined in the interface to the native module.
 * @param name Name of the native module.
 */
export function nativeModule<Interface extends object>(name: string): Interface {
    return new Proxy({} as Interface, {
        get(_target, method) {
            // `await` looks for the `then` method and `JSON.stringify` for `toJSON`. They are not native methods.
            if (typeof method !== "string" || method === "then" || method === "toJSON") {
                return undefined;
            }
            return (...args: unknown[]) => callNative(name, method, args);
        }
    });
}
