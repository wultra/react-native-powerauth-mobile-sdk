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

declare const cordova: {
    exec<T>(onSuccess: (response: { result: T }) => void, onError: (error: unknown) => void, service: string, action: string, args: unknown[]): void;
};

/**
 * Call a native method. Every call to the native code goes through this function.
 * The native code returns `{ result: value }`, so that every type of value, including null, is returned the same way.
 * @param module Name of the native module.
 * @param method Name of the method in the module.
 * @param args Arguments in the order defined by the native method.
 */
export function callNative<T>(module: string, method: string, args: unknown[]): Promise<T> {
    return new Promise<T>((resolve, reject) => {
        cordova.exec<T>(response => resolve(response.result), reject, "PowerAuth", "call", [module, method, args]);
    });
}
