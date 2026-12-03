// Copyright 2026 Wultra s.r.o. Licensed under the Apache License, Version 2.0.

// Values from testapp/.env. metro.config.js generates this file whenever Metro
// loads its configuration, including for the release bundles built by Xcode and Gradle.
import env from './generated/env.json';

export interface EnvConfig {
  POWERAUTH_CLOUD_URL?: string;
  POWERAUTH_CLOUD_USERNAME?: string;
  POWERAUTH_CLOUD_PASSWORD?: string;
  POWERAUTH_CLOUD_APP_ID?: string;
  UDS_SERVER_URL?: string;
  UDS_SERVER_USERNAME?: string;
  UDS_SERVER_PASSWORD?: string;
  ENROLLMENT_SERVER_URL?: string;
  TEST_COLLECTOR_URL?: string;
  SDK_CONFIG?: string;
  TESTAPP_MODE?: string;
  [key: string]: string | undefined;
}

export const Config: EnvConfig = env;
export default Config;
