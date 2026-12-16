// Copyright 2026 Wultra s.r.o. Licensed under the Apache License, Version 2.0.

// Both test hosts generate Config.json from testapp/.env.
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

declare const Config: EnvConfig;
export default Config;
