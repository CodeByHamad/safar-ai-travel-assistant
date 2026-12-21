# Responsive and premium interface upgrade - 21 December 2026

## Interface changes

- All role shells share a responsive layout. Web viewports at least 1024 logical pixels wide use a persistent navigation drawer; smaller browser windows use a menu drawer. Web shells no longer show bottom navigation bars.
- Native Android retains tab navigation in a floating, rounded glass bar with Cupertino icons. Safar keeps its teal brand while using grouped surfaces, softer borders, consistent controls, larger targets and bundled Inter typography. Inter is distributed with its SIL Open Font License and registered in the application's licenses.
- Traveler search uses a Cupertino search field. Laptop service cards use two/three columns as space permits, and workspace content is bounded instead of stretching indefinitely.
- Guest-house quick actions have a fixed, consistent tile height and a three-column large-screen layout rather than growing with the viewport width.
- Intro headings and descriptions are horizontally centered on mobile and web. The role-picker Replay Intro control is removed. Logo sizing accommodates shorter screens.
- The Traveler profile's Guest House Owner demo shortcut is removed. The four existing onboarding role entry points remain available.

## Profile behavior

The Traveler profile loads its own `users/{uid}` record, displays the current name, phone, email and photo, and opens a dedicated editor. Name/contact-phone/photo changes persist to the authenticated user's existing profile. Account UID and role are not editable. The phone field is contact information, not a claim of SMS verification.

Profile photos use a new authenticated Worker endpoint, `/v1/media/profile/avatar`, with the existing ImageKit upload verification. The Worker derives the folder from the verified Firebase UID, independently checks a complete allowed-role profile, and enforces image type/size/dimensions through the existing upload pipeline. Client query/path values cannot choose another owner. Existing private business contacts are not published by this feature. Replacing an avatar updates the profile URL; automated purging of old ImageKit files is not included.

Email changes use Firebase `verifyBeforeUpdateEmail`. An unverified new email is never directly written to Firestore. If Firebase requires recent sign-in, the editor prompts for password/provider reauthentication without storing passwords. Once verification changes the Auth account's email, Refresh Profile or the next login refreshes the ID token and synchronizes the private profile email. Existing Firestore ownership/role rules remain unchanged; no rules deployment was required.

Demo edits are explicitly labeled session-only. Browser screenshot tests use demo data and do not send verification emails, change real accounts or upload real personal photos.

## Verification

- The initial focused regression run passed 38 tests, including responsive drawer/native-tab behavior, centered intros, profile UID isolation, verified-email synchronization and recent-login recovery.
- Five Worker test groups passed, with added avatar allowed/denied cases: no authentication, incomplete profile, unsupported MIME, oversized content and attempted client owner selection.
- Worker deployment: `ab0c710d-5831-474f-bd87-6d8022aa4e85`.
- Local release web build succeeded with Inter bundled.
- Chrome checked the centered intros, Replay removal, laptop navigation, small-browser menu navigation, profile field edits and local photo preview/save. The final flow captured no JavaScript exceptions.
- All three business dashboards rendered in Chrome at laptop and phone-browser sizes without captured JavaScript exceptions. A visual check found the oversized guest-house tile issue; its fixed-height adjustment is included in the final source.

Final native dashboard tests, analysis, Android installation and public-site deployment results are recorded after those checks finish. Actual production avatar upload and email verification still need the user's own authenticated acceptance test. No private credentials or account data were used in screenshots.
