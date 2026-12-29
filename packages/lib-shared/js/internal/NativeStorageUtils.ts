/*
 * Copyright 2025 Wultra s.r.o.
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

import { nativeModule } from './NativeModule';

export interface PowerAuthStorageUtilsIfc {
    setString(key: string, value: string, storageType: string): Promise<void>
    getString(key: string, storageType: string): Promise<string | null>
    exists(key: string, storageType: string): Promise<boolean>
    remove(key: string, storageType: string): Promise<boolean>
}

export const NativeStorageUtils = nativeModule<PowerAuthStorageUtilsIfc>('PowerAuthStorageUtils');

