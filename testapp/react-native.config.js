const layout = require('../scripts/build-layout.cjs');

module.exports = {
  dependencies: {
    // The iOS app compiles this module directly, outside SwiftPM.
    'react-native-config': { platforms: { ios: null } },
    'react-native-powerauth-mobile-sdk': {
      root: layout.rn.stageDir,
      platforms: {
        // Codegen incorrectly fails without explicit platform entries.
        ios: {},
        android: {},
      },
    },
  },
};
