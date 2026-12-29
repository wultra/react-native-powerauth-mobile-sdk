/*
 * Copyright 2021 Wultra s.r.o.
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

import { PowerAuthError } from '../model/PowerAuthError';
import { PowerAuthDebug } from '../debug/PowerAuthDebug';
import { callNative } from './NativeBridge';

/**
 * The `NativeWrapper` class is a bridge between JS and Native PowerAuth library.
 */
export class NativeWrapper {

    private static traceFail = false
    private static traceCall = false

    /**
     * Perform call to the native function with given name.
     * @param name Name of function to call.
     * @param instanceId PowerAuth instance identifier.
     * @param args Additional arguments for the function.
     * @returns Promise with return type.
     */
    static thisCall<T>(name: string, instanceId: string, ...args: any[]): Promise<T> {
        return this.call(name, [ instanceId, ...args ])
    }

    /**
     * Perform call to the native function with given name.
     * @param name Name of function to call.
     * @param instanceId PowerAuth instance identifier.
     * @param args Additional arguments for the function.
     * @returns Promise with optional return type.
     */
    static async thisCallNull<T>(name: string, instanceId: string, ...args: any[]): Promise<T | undefined> {
        return await this.call<T | null>(name, [ instanceId, ...args ]) ?? undefined
    }

    /**
     * Perform call to the native function with given name, returning bool.
     * @param name Name of function to call.
     * @param instanceId PowerAuth instance identifier.
     * @param args Additional arguments for the function.
     * @returns Promise with boolean type.
     */
    static async thisCallBool(name: string, instanceId: string, ...args: any[]): Promise<boolean> {
        return Boolean(await this.call(name, [ instanceId, ...args ]))
    }

    /**
     * Perform call to the native function with given name. The method is useful in case that
     * call to functions doesn't require instance identifier.
     * @param name Name of function to call.
     * @param args Additional arguments for the function.
     * @returns Promise with type.
     */
    static staticCall<T>(name: string, ...args: any[]): Promise<T> {
        return this.call(name, args)
    }

    /**
     * Call the main native module, translate the error and optionally trace the call.
     */
    private static async call<T>(name: string, args: any[]): Promise<T> {
        const { traceCall, traceFail } = this
        const msg = traceCall || traceFail ? `PowerAuth.${name}(${prettyArgs(name, args)})` : undefined
        try {
            if (traceCall) {
                console.log(`call ${msg}`)
            }
            const result = await callNative<T>("PowerAuth", name, args)
            if (traceCall) {
                console.log(` ret ${msg} => ${prettyResult(name, result)}`)
            }
            return result
        } catch (e) {
            const error = this.processException(e)
            if (traceFail) {
                console.error(`fail ${msg} => ${PowerAuthDebug.describeError(error)}`)
            }
            throw error
        }
    }

    /**
     * Enable or disable low level debug features. The `PowerAuthDebug.isEnabled` variable must be true.
     * @param traceFail If true, then detailed log entry about failure will be printed to the console.
     * @param traceCall If true, then each call to native code will be printed with a detailed information.
     */
    static setDebugFeatures(traceFail: boolean, traceCall: boolean) {
        if (PowerAuthDebug.isEnabled) {
            this.traceFail = traceFail
            this.traceCall = traceCall
        }
    }

    /**
     * Process any exception reported from the native module.
     * The method also validate whether exception parameter is already PowerAuthError type, to prevent
     * double error wrapping.
     * 
     * @param exception Exception to process.
     * @param message Optional message.
     * @returns Instance of PowerAuthError.
     */
    static processException(exception: any, message: string | undefined = undefined): PowerAuthError {
        if (!exception) {
            // That can happen when non-native exception is processed.
            return new PowerAuthError(undefined, message ?? "Operation failed with unspecified error")
        }
        if (exception instanceof PowerAuthError && !message) {
            return exception
        }
        return new PowerAuthError(exception, message)
    }
}

/**
 * Function translate array of arguments into pretty string.
 * @param fname Function name.
 * @param args Array with arguments.
 * @returns Pretty string created from arguments array.
 */
function prettyArgs(fname: string, args: any[]): string {
    const sanitizedArgs = [...args]
    switch (fname) {
        // Payloads may contain personal data even when Base64-encoded. JWS/JWT and
        // CSR values also carry the payload or subject identity in their output.
        case 'verifyDigitalSignature':
        case 'verifyServerSignedData':
            sanitizedArgs[1] = sanitizedArgs[2] = '***'
            break
        case 'calculateDigitalSignature':
        case 'calculateJwsSignature':
        case 'signDataWithDevicePrivateKey':
            sanitizedArgs[2] = '***'
            break
        case 'verifyJwsSignature':
            sanitizedArgs[1] = '***'
            break
        case 'createCertificateSigningRequest':
            sanitizedArgs[2] = sanitizedArgs[3] = '***'
            break
        case 'unsafeChangePassword': 
            sanitizedArgs[1] = sanitizedArgs[2] = '***'
            break
        case 'beginPasswordChange':
        case 'validatePassword':
        case 'addBiometryFactor':
        case 'startProtocolUpgrade':
            sanitizedArgs[1] = '***'
            break
        case 'finishPasswordChange':
            sanitizedArgs[1] = sanitizedArgs[2] = '***'
            break
        case 'configure': {
            const clientConfiguration = sanitizedArgs[2]
            if (clientConfiguration) {
                sanitizedArgs[2] = {
                    ...clientConfiguration,
                    customHttpHeaders: Array.isArray(clientConfiguration.customHttpHeaders)
                        ? clientConfiguration.customHttpHeaders.map((header: any) => ({
                            ...header,
                            value: '***'
                        }))
                        : clientConfiguration.customHttpHeaders,
                    basicHttpAuthentication: clientConfiguration.basicHttpAuthentication
                        ? {
                            username: '***',
                            password: '***'
                        }
                        : clientConfiguration.basicHttpAuthentication
                }
            }
            break
        }
        default:
            break
    }
    // Authentication has already been converted to a plain (possibly frozen) bridge object.
    // Redact by field name so both current raw values and deprecated authentication objects
    // are covered, including passwords nested inside argument objects.
    const v = JSON.stringify(sanitizedArgs, (key, value) => {
        if (key === 'password' || key === 'userPassword' || key === 'biometryKeyId') {
            return value === undefined ? undefined : '***'
        }
        return value
    })
    return v.slice(1, v.length - 1)
}

function prettyResult(fname: string, result: any): string {
    switch (fname) {
        case 'beginPasswordChange':
        case 'deriveSecureVaultKey':
        case 'fetchEncryptionKey':
        case 'calculateDigitalSignature':
        case 'calculateJwsSignature':
        case 'signDataWithDevicePrivateKey':
        case 'createCertificateSigningRequest':
            return '"***"'
        default:
            return JSON.stringify(result)
    }
}
