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

import Foundation
import PowerAuth2

final class PowerAuthCryptoUtilsModule: PAJSModule {

    func call(_ method: String, _ args: PAJSArguments, _ promise: PAJSPromise) throws {
        switch method {
        case "hashSha256":
            guard let data = PAJS.decodeBase64(try args.required(0)) else {
                throw PAJSError.wrongParameter("Input is not valid Base64.")
            }
            promise.resolve(PowerAuthCoreCryptoUtils.hashSha256(data).base64EncodedString())
        case "randomBytes":
            promise.resolve(try randomBytes(args.required(0)).base64EncodedString())
        default:
            throw PAJSError.unknownMethod(method)
        }
    }

    private func randomBytes(_ length: Int32) throws -> Data {
        guard length >= 0 else {
            throw PAJSError.wrongParameter("Length must be a non-negative integer")
        }
        // The generator must not be called with zero length.
        if length == 0 {
            return Data()
        }
        guard let data = PowerAuthCoreCryptoUtils.randomBytes(UInt(length)) else {
            throw PAJSError(PAJSErrorCode.unknownError, "Failed to generate random bytes")
        }
        return data
    }
}
