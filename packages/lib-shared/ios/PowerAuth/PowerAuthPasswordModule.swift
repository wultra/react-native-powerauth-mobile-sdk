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

final class PowerAuthPasswordModule: PAJSModule {

    private let objectRegister: PowerAuthObjectRegister

    init(objectRegister: PowerAuthObjectRegister) {
        self.objectRegister = objectRegister
    }

    func call(_ method: String, _ args: PAJSArguments, _ promise: PAJSPromise) throws {
        switch method {
        case "initialize":
            promise.resolve(try initialize(destroyOnUse: args.required(0), ownerId: args.optional(1), autoreleaseTime: args.required(2)))
        case "clear":
            try password(args.required(0)).clear()
            promise.resolve(nil)
        case "length":
            promise.resolve(try password(args.required(0)).length())
        case "isEqual":
            promise.resolve(try password(args.required(0)).isEqual(to: password(args.required(1))))
        case "addCharacter":
            let password = try password(args.required(0))
            _ = password.addCharacter(try codePoint(args.required(1)))
            promise.resolve(password.length())
        case "insertCharacter":
            let password = try password(args.required(0))
            _ = password.insertCharacter(try codePoint(args.required(1)), at: try position(args.required(2), below: password.length() + 1))
            promise.resolve(password.length())
        case "removeCharacter":
            let password = try password(args.required(0))
            _ = password.removeCharacter(at: try position(args.required(1), below: password.length()))
            promise.resolve(password.length())
        case "removeLastCharacter":
            let password = try password(args.required(0))
            _ = password.removeLastCharacter()
            promise.resolve(password.length())
        default:
            throw PAJSError.unknownMethod(method)
        }
    }

    private func initialize(destroyOnUse: Bool, ownerId: String?, autoreleaseTime: Double) throws -> String {
        // If owning PowerAuth instance is specified, then make sure it still exists
        if let ownerId = ownerId, !objectRegister.containsObject(withId: ownerId) {
            throw PAJSError(PAJSErrorCode.instanceNotConfigured, "PowerAuth instance is not configured")
        }
        #if DEBUG
        // Tests can shorten the interval.
        let maximum = Double(PAJSConstants.passwordKeyKeepAliveTime)
        let releaseTime = Int(autoreleaseTime > 0 ? min(autoreleaseTime, maximum) : maximum)
        #else
        let releaseTime = PAJSConstants.passwordKeyKeepAliveTime
        #endif
        let policies: [PAJSReleasePolicy] = destroyOnUse
            ? [.keepAlive(releaseTime), .afterUse(1)]
            : [.keepAlive(releaseTime)]
        return objectRegister.register(PowerAuthMutablePassword(), tag: ownerId, policies: policies)
    }

    private func password(_ objectId: String) throws -> PowerAuthMutablePassword {
        guard let password = objectRegister.touchObject(withId: objectId, as: PowerAuthMutablePassword.self) else {
            throw PAJSError(PAJSErrorCode.invalidNativeObject, "Password object is no longer valid")
        }
        return password
    }

    private func codePoint(_ value: UInt32) throws -> UInt32 {
        guard value <= PAJSConstants.codePointMax else {
            throw PAJSError.wrongParameter("CodePoint is too big")
        }
        return value
    }

    private func position(_ value: UInt, below limit: UInt) throws -> UInt {
        guard value < limit else {
            throw PAJSError.wrongParameter("Position is out of range")
        }
        return value
    }
}
