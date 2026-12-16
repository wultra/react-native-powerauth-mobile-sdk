const layout = require('../scripts/build-layout.cjs');

module.exports = {
  dependencies: {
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
