/// Public builds disable sample-data entry points while local development can
/// still exercise the existing demo interfaces without Firebase accounts.
const safarDemoEnabled = bool.fromEnvironment(
  'SAFAR_ENABLE_DEMO',
  defaultValue: true,
);

/// Enable only after the OTP Worker, Firebase permissions and sender are tested.
const safarEmailOtpEnabled = bool.fromEnvironment(
  'SAFAR_REQUIRE_EMAIL_OTP',
  defaultValue: false,
);
