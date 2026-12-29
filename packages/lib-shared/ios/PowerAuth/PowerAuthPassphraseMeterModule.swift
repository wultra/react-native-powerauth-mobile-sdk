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

final class PowerAuthPassphraseMeterModule: PAJSModule {

    private let objectRegister: PowerAuthObjectRegister

    init(objectRegister: PowerAuthObjectRegister) {
        self.objectRegister = objectRegister
    }

    func call(_ method: String, _ args: PAJSArguments, _ promise: PAJSPromise) throws {
        switch method {
        case "testPin":
            promise.resolve(try testPin(objectRegister.touchPassword(args[0])))
        default:
            throw PAJSError.unknownMethod(method)
        }
    }

    private func testPin(_ pin: PowerAuthPassword) throws -> [String: Any] {
        var result = PAJSPinTester.Result.wrongInput
        var length = 0
        _ = pin.validateComplexity { passphrase, passphraseLength in
            length = passphraseLength
            if length >= 4 {
                result = PAJSPinTester.testPasscode(passphrase, length: passphraseLength)
            }
            return 0
        }
        if length < 4 {
            throw PAJSError.wrongParameter("PIN is too short")
        }
        if result.contains(.wrongInput) {
            throw PAJSError.wrongParameter("Not a PIN")
        }
        // Some issues found, so prepare array with issues.
        var issues = [String]()
        if result.contains(.notUnique) {
            issues.append("NOT_UNIQUE")
        }
        if result.contains(.repeatingChars) {
            issues.append("REPEATING_CHARS")
        }
        if result.contains(.hasPattern) {
            issues.append("PATTERN_FOUND")
        }
        if result.contains(.possiblyDate) {
            issues.append("POSSIBLY_DATE")
        }
        if result.contains(.frequentlyUsed) {
            issues.append("FREQUENTLY_USED")
        }
        // Prepare weak flag
        let weakIssues: PAJSPinTester.Result
        if length <= 4 {
            weakIssues = [.frequentlyUsed, .notUnique]
        } else if length <= 6 {
            weakIssues = [.frequentlyUsed, .notUnique, .repeatingChars]
        } else {
            weakIssues = [.frequentlyUsed, .notUnique, .repeatingChars, .hasPattern]
        }
        return [
            "issues": issues,
            "shouldWarnUserAboutWeakPin": result != .ok && !result.isDisjoint(with: weakIssues),
        ]
    }
}
