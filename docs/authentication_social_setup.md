# Google, Apple and password reset

Traveler Google sign-in retains its existing Google Sign-In 7 flow. Apple uses the installed Firebase Auth SDK's `AppleAuthProvider` and `signInWithProvider` on Android (popup on web); no additional dependency or private credential is included in Flutter. Both providers use the same Traveler-profile completion checks, refuse existing business roles, preserve completed profiles and retry incomplete Traveler profiles. Business email/password sign-in remains unchanged. Social buttons are enabled for Travelers only.

Forgot Password on every role's login opens an email dialog, validates and trims the address, calls Firebase's password-reset API, prevents repeated requests during submission, and displays neutral success instructions. Account-not-found responses do not reveal account existence. Users set their new password through Firebase's email link, then return to log in. Google/Apple users should normally use their original provider.

## Apple configuration required

The user confirmed on 19 December 2026 that Apple is **not configured yet**. Code integration does not activate the external provider.

1. Join the Apple Developer Program and configure an Apple App ID with Sign in with Apple. Create its associated web Services ID.
2. Register this exact return URL for the Services ID: `https://safar-travel-assistant.firebaseapp.com/__/auth/handler`.
3. Create a Sign in with Apple key. In Firebase Console, Authentication > Sign-in method > Apple, enable the provider and enter the Services ID, Team ID, Key ID and private key. Enter the private key only into the trusted console; never commit it or send it in chat.
4. Verify the Android app's SHA-1 is registered with Firebase. Test with an eligible Apple ID and complete the browser authentication flow.
5. Configure Apple's private email relay for Firebase's email sender if sending account emails to Apple relay addresses.
6. An actual iPhone build additionally needs an iOS runner, matching Firebase iOS app configuration, Apple signing and the Sign in with Apple capability. This repository currently has no iOS runner; this task does not constitute an installed or tested iPhone app.

Official setup: https://firebase.google.com/docs/auth/android/apple

## Manual acceptance tests

- Traveler: existing Google sign-in still opens the correct Traveler account.
- Apple after configuration: first login creates `users/{uid}` as Traveler; repeat login preserves profile; cancel returns safely; a business UID cannot become Traveler.
- Each role: Forgot Password with an invalid address shows validation; a password-account address receives a real email; its link changes the password; the new password logs in with the original role.
- Try a network failure, a rate-limited request and a nonexistent account. Do not treat neutral confirmation as proof that an email was delivered.

No password reset email is sent automatically during development tests, and no user password is changed by these tests. Apple live authentication and email delivery require manual verification.

## Local verification

- `flutter test test/authentication_upgrade_test.dart`: **10 passed**. Covers Apple Traveler profile creation, all three business-role denials, profile recovery/preservation, reset API email trimming, invalid email rejection, duplicate-request prevention and error retry.
- Analysis of the changed auth service, reset dialog and test: **no issues**.
- Project-wide analysis before the new test was added: **no errors**, 170 existing warning/information findings. The new test was checked in the focused analysis above.
- Google credentials and configuration were not changed. The Google Firebase sign-in flow now delegates to the same profile-completion helper as Apple.
- `flutter build apk --debug --no-pub --dart-define=SAFAR_IMAGE_WORKER_URL=...`: **passed**, then `adb install -r`: **Success** on Infinix X6833B (device `102752538O022416`). Existing app data was preserved. The initial attempt ran out of compiler memory; stopping the idle Gradle daemon retained by the prior Safar build allowed the retry to succeed. No other applications or IDE processes were stopped.
