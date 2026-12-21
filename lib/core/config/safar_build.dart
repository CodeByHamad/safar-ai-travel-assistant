/// Public builds disable sample-data entry points while local development can
/// still exercise the existing demo interfaces without Firebase accounts.
const safarDemoEnabled = bool.fromEnvironment(
  'SAFAR_ENABLE_DEMO',
  defaultValue: true,
);
