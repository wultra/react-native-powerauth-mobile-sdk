module.exports = {
  root: true,
  parser: '@typescript-eslint/parser',
  plugins: ['@typescript-eslint'],
  extends: ['@react-native/eslint-config', 'plugin:@typescript-eslint/recommended', 'prettier'],
  ignorePatterns: ['node_modules/', 'ios/build/'],
  rules: {
    '@typescript-eslint/no-explicit-any': 'off'
  },
  overrides: [
    {
      files: ['_tests/NativeObjectRegister.test.ts', '_tests/PowerAuthPassword.test.ts'],
      rules: {
        // The SDK register method is named `useObject`; it is not a React Hook.
        'react-hooks/rules-of-hooks': 'off'
      }
    },
    {
      files: ['metro.config.js', 'react-native.config.js', 'babel.config.js'],
      env: { node: true },
      parserOptions: { sourceType: 'script' },
      rules: {
        '@typescript-eslint/no-require-imports': 'off'
      }
    }
  ]
};
