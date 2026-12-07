# r3 Android acceptance and Maps configuration

## Clean test installation

The staging application ID is `com.forhan.medimate_app.staging`. The phone
already has this same package. A read-only copy of its base APK verified
certificate SHA-256
`fb2d40658a580b77504840fbcdc99aac4ca52a11a22e4021873f60189042a647`.
The intended staging release uses SHA-256
`2a94d2ec698eef88260a2f2ef61ffdbe8a400fa4502b51443e69d99344072088`.
Android requires the signer to match for in-place updates. Preserve the
existing installation and choose a separate test device. The ADB check
did not alter any installed app or records. KVM was available to the host
tools but no AVD or complete emulator image was ready.

1. Verify the r3 APK SHA-256 and staging signature. Confirm that a clean
   test device has no package with this application ID.
2. Install the staging APK on that device. Launch it, verify startup,
   sign in with an approved synthetic account and sync with the live API.
3. Upload, view, save and delete the bundled dummy prescription as its
   owner. Check an approved second account cannot access it. Check the
   embedded FDA video and, if approved, the Firebase fictional SMS flow.
4. Carry out the existing [notification device cases](ANDROID_NOTIFICATION_DEVICE_ACCEPTANCE.md).
   Record schedule timezone, permission mode, screen-lock state, expected
   time, measured delivery time, and whether a duplicate was visible.
5. Repeat the reminder before and after enabling **Alarms & reminders**,
   in foreground, screen locked and battery saver. Change account and
   verify old notifications disappear. Reboot only with separate approval,
   and verify pending data is restored when Android allows it.

The earlier isolated Android 13 observation was one approximate alarm
roughly 104 seconds late. The previous schedule used Android's
set-and-allow-while-idle inexact mode. Android can batch approximate alarms
and impose Doze or vendor battery restrictions. That behavior is consistent
with the measurement. The earlier test did not independently isolate a
specific OS policy. r2/r3 use exact scheduling when eligible and keep a
permission-aware approximate fallback. No timing guarantee is asserted.
[Android alarm scheduling guide](https://developer.android.com/develop/background-work/services/alarms)

## Google Maps SDK

In an approved Google Cloud project, enable billing and **Maps SDK for
Android**. Make a dedicated key with **Application restrictions → Android
apps** and **API restrictions → Maps SDK for Android**. Add the exact
staging package and the approved release certificate SHA‑1:

```text
com.forhan.medimate_app.staging
43:9C:2E:E2:C7:69:7A:63:F4:44:3D:94:9A:70:A4:85:DD:A1:46:88
```

Use separate package/fingerprint restrictions for production or a Play
App Signing certificate. Keep the key in ignored
`android/local.properties` as `MEDIMATE_MAPS_API_KEY`. Set
`MEDIMATE_EMBEDDED_GOOGLE_MAP=true` when invoking the release build script.
The r3 script rejects an SDK-enabled build without a configured
Android-style key. Actual server restrictions still require administrator
review. The distributed APK leaves the SDK feature switch disabled.

Test location permission denial and grant, markers and detail, map
rendering, and search for a real explicitly tagged 24/7 pharmacy. OSM days
without a valid explicit tag are omitted by the 24-hour filter. Confirm
reported opening hours with the pharmacy before relying on a listing.
[Google Maps API key restrictions](https://developers.google.com/maps/api-security-best-practices)
