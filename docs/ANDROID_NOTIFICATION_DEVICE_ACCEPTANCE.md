# Android notification device acceptance

**Status: PARTIAL.** The Android 13 device accepted an isolated test APK with
the staging reminder implementation. With notification permission withheld,
it queued no dose alarm and emitted no refill notification. The test APK has
its own application ID and uses synthetic local state. With Android
permission granted, the test verified refill delivery, duplicate suppression,
restock and re-alert, and account-switch cleanup. Android delivered one
private dose notification after repeated synchronization of the same alarm.
The notification was posted approximately 104 seconds after the scheduled
time in this run. The temporary test APK was removed. The full staging Flutter
flow, reboot, OEM battery behavior, and long-running delivery remain pending.

## Safety and prerequisites

- Obtain explicit approval before interacting with the attached device.
- Do not install, update, uninstall, clear data, grant permissions with ADB,
  reboot, or change account state until that approval is given.
- Use an already approved staging build and synthetic test accounts only.
  Never create real medication records or trigger test notifications for a
  real patient.
- Confirm the staging backend, Firebase project, and API endpoint are approved
  and reachable before starting. If these prerequisites are unavailable, stop
  at the local Robolectric results.
- Record only test case IDs, pass/fail, Android version, app version, and
  sanitized timestamps. Do not capture tokens, account identifiers, patient
  data, notification contents, or unrestricted device logs.

## Test cases

Run each case with a synthetic patient and medicine. Record observed and
expected results separately.

1. **Permission denied:** Deny notification permission through Android's
   permission UI. Attempt to synchronize a dose and low-stock alert. No
   notification should appear, and the app should explain that permission is
   unavailable without claiming delivery.
2. **Permission granted:** Grant permission through the system UI, return to
   the app, and retry synchronization. Confirm the medication notification
   channel is available and the app reports synchronization success.
3. **Dose timing and duplicate sync:** Create one synthetic dose scheduled
   about two minutes ahead, sync it twice, background the app, and wait through
   the scheduled time. Record the target and observed arrival times and
   confirm one private notification. On Android 12 and later, repeat with
   **Alarms & reminders** access denied and granted. Use the dashboard's
   **Allow precise timing** action to open the system settings. Existing
   future alarms should be rearmed when access is granted. After revoking
   access, reopen the dashboard before testing approximate delivery. Android
   can cancel precise alarms on revocation and delay approximate alarms.
4. **Refill deduplication and restock:** Set a synthetic medicine below its
   configured refill threshold and refresh the medicine list. Confirm one
   generic refill notification. Refresh again and confirm no duplicate.
   Restock above the threshold and refresh; confirm the old alert is removed.
   Lower stock again and refresh; confirm one new alert is emitted.
5. **Account switching:** With a refill notification pending/active, sign out
   using the app's normal flow. Confirm MediMate notifications are cleared.
   Sign in to a second synthetic account and confirm the first account's
   reminder/refill state is not restored or displayed.
6. **Reboot recovery:** Schedule a synthetic dose sufficiently far in the
   future, reboot only after explicit approval, then verify the app restores
   the pending alarm and delivers one notification at its scheduled time.
   Repeat with permission denied to confirm no delivery is claimed.
7. **Background and battery behavior:** Repeat timing checks after sending the
   app to the background and under the device's default battery policy.
   Document OEM battery optimization separately; do not disable device
   protections without approval.

## Acceptance and cleanup

- Mark each case PASS only when observed behavior matches the expected result;
  otherwise record FAIL with sanitized diagnostic details.
- A passing emulator/Robolectric result does not substitute for these device
  checks. A failed or unavailable external service is a blocked check, not a
  pass.
- Remove only the synthetic test records through the app's normal supported
  workflows after the owner approves cleanup. Never reset app data or delete
  unrelated records as part of this procedure.
