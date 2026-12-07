package com.forhan.medimate_app

import android.Manifest
import android.app.AlarmManager
import android.app.Application
import android.app.NotificationManager
import android.content.Context
import android.content.Intent
import org.json.JSONArray
import org.json.JSONObject
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Before
import org.junit.Test
import org.junit.runner.RunWith
import org.robolectric.RobolectricTestRunner
import org.robolectric.RuntimeEnvironment
import org.robolectric.Shadows.shadowOf
import org.robolectric.annotation.Config
import org.robolectric.shadows.ShadowAlarmManager

@RunWith(RobolectricTestRunner::class)
@Config(sdk = [33])
class DoseReminderBridgeTest {
    private lateinit var application: Application
    private lateinit var context: Context
    private lateinit var notificationManager: NotificationManager

    @Before
    fun setUp() {
        application = RuntimeEnvironment.getApplication()
        context = application
        notificationManager =
            context.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
        shadowOf(notificationManager).setNotificationsEnabled(true)
        shadowOf(application).grantPermissions(Manifest.permission.POST_NOTIFICATIONS)
        ShadowAlarmManager.setCanScheduleExactAlarms(false)
    }

    @Test
    fun refillAlertsRequirePermissionAndDoNotRememberDeniedDelivery() {
        shadowOf(application).denyPermissions(Manifest.permission.POST_NOTIFICATIONS)

        assertFalse(DoseAlarmStore.permissionGranted(context))
        assertEquals(0, DoseAlarmStore.synchronizeRefillAlerts(
            context,
            OWNER,
            PATIENT,
            medicineIds(MEDICINE)
        ))

        shadowOf(application).grantPermissions(Manifest.permission.POST_NOTIFICATIONS)
        assertEquals(1, DoseAlarmStore.synchronizeRefillAlerts(
            context,
            OWNER,
            PATIENT,
            medicineIds(MEDICINE)
        ))
        assertEquals(1, shadowOf(notificationManager).allNotifications.size)
    }

    @Test
    fun refillAlertsDeduplicateAndRestockingAllowsANewAlert() {
        assertEquals(1, DoseAlarmStore.synchronizeRefillAlerts(
            context,
            OWNER,
            PATIENT,
            medicineIds(MEDICINE)
        ))
        assertEquals(0, DoseAlarmStore.synchronizeRefillAlerts(
            context,
            OWNER,
            PATIENT,
            medicineIds(MEDICINE)
        ))
        assertEquals(1, shadowOf(notificationManager).allNotifications.size)

        assertEquals(0, DoseAlarmStore.synchronizeRefillAlerts(
            context,
            OWNER,
            PATIENT,
            JSONArray()
        ))
        assertTrue(shadowOf(notificationManager).allNotifications.isEmpty())

        assertEquals(1, DoseAlarmStore.synchronizeRefillAlerts(
            context,
            OWNER,
            PATIENT,
            medicineIds(MEDICINE)
        ))
        assertEquals(1, shadowOf(notificationManager).allNotifications.size)
    }

    @Test
    fun ownerChangeAndSignOutClearRefillNotifications() {
        assertEquals(1, DoseAlarmStore.synchronizeRefillAlerts(
            context,
            OWNER,
            PATIENT,
            medicineIds(MEDICINE)
        ))
        assertEquals(1, DoseAlarmStore.synchronizeRefillAlerts(
            context,
            OTHER_OWNER,
            PATIENT,
            medicineIds(MEDICINE)
        ))
        assertEquals(1, shadowOf(notificationManager).allNotifications.size)

        DoseAlarmStore.clear(context)

        assertTrue(shadowOf(notificationManager).allNotifications.isEmpty())
        assertFalse(
            context.getSharedPreferences(REFILL_PREFERENCES, Context.MODE_PRIVATE)
                .contains(REFILL_PATIENTS_KEY)
        )
    }

    @Test
    fun rebootReceiverRestoresPersistedFutureDoseAlarms() {
        val alarmManager = context.getSystemService(Context.ALARM_SERVICE) as AlarmManager
        val shadowAlarmManager = shadowOf(alarmManager)
        val fireAt = System.currentTimeMillis() + 60_000
        assertEquals(1, DoseAlarmStore.synchronize(context, OWNER, doseAlarms(fireAt)))
        val scheduledAlarm = shadowAlarmManager.scheduledAlarms.single()

        alarmManager.cancel(checkNotNull(scheduledAlarm.operation))
        assertTrue(shadowAlarmManager.scheduledAlarms.isEmpty())
        DoseReminderReceiver().onReceive(context, Intent(Intent.ACTION_BOOT_COMPLETED))

        assertEquals(1, shadowAlarmManager.scheduledAlarms.size)
        assertTrue(shadowAlarmManager.scheduledAlarms.single().triggerAtMs >= fireAt)
        assertEquals(1, (DoseAlarmStore.status(context)["scheduled"] as Int))
    }

    @Test
    fun grantingExactAccessUpgradesTheStoredAlarmWithoutCreatingADuplicate() {
        val manager = context.getSystemService(Context.ALARM_SERVICE) as AlarmManager
        val alarms = shadowOf(manager)
        val fireAt = System.currentTimeMillis() + 60_000
        DoseAlarmStore.synchronize(context, OWNER, doseAlarms(fireAt))
        assertEquals(ShadowAlarmManager.WINDOW_HEURISTIC, alarms.scheduledAlarms.single().windowLengthMs)
        assertEquals(false, DoseAlarmStore.status(context)["exact"])

        ShadowAlarmManager.setCanScheduleExactAlarms(true)
        DoseReminderReceiver().onReceive(context, Intent(
            AlarmManager.ACTION_SCHEDULE_EXACT_ALARM_PERMISSION_STATE_CHANGED
        ))

        val preciseAlarm = alarms.scheduledAlarms.single()
        assertEquals(ShadowAlarmManager.WINDOW_EXACT, preciseAlarm.windowLengthMs)
        assertEquals(fireAt, preciseAlarm.triggerAtMs)
        assertEquals(true, DoseAlarmStore.status(context)["exact"])
    }

    @Test
    fun returningToTheAppAfterRevocationRearmsTheApproximateFallback() {
        val manager = context.getSystemService(Context.ALARM_SERVICE) as AlarmManager
        val alarms = shadowOf(manager)
        val fireAt = System.currentTimeMillis() + 60_000
        ShadowAlarmManager.setCanScheduleExactAlarms(true)
        DoseAlarmStore.synchronize(context, OWNER, doseAlarms(fireAt))
        manager.cancel(checkNotNull(alarms.scheduledAlarms.single().operation))
        ShadowAlarmManager.setCanScheduleExactAlarms(false)

        assertEquals(false, DoseAlarmStore.status(context)["exact"])
        val fallback = alarms.scheduledAlarms.single()
        assertEquals(ShadowAlarmManager.WINDOW_HEURISTIC, fallback.windowLengthMs)
        assertEquals(fireAt, fallback.triggerAtMs)
    }

    @Test
    fun doseAlarmSynchronizationDeduplicatesAndReplacesChangedPlans() {
        val alarmManager = context.getSystemService(Context.ALARM_SERVICE) as AlarmManager
        val shadowAlarmManager = shadowOf(alarmManager)
        val firstFireAt = System.currentTimeMillis() + 60_000
        val nextFireAt = firstFireAt + 60_000

        assertEquals(1, DoseAlarmStore.synchronize(context, OWNER, doseAlarms(firstFireAt)))
        assertEquals(1, DoseAlarmStore.synchronize(context, OWNER, doseAlarms(firstFireAt)))
        assertEquals(1, shadowAlarmManager.scheduledAlarms.size)

        assertEquals(1, DoseAlarmStore.synchronize(context, OTHER_OWNER, doseAlarms(nextFireAt)))
        assertEquals(1, shadowAlarmManager.scheduledAlarms.size)
        assertEquals(nextFireAt, shadowAlarmManager.scheduledAlarms.single().triggerAtMs)
    }

    @Test
    fun reminderReceiverNotifiesOnlyKnownDoseIds() {
        val fireAt = System.currentTimeMillis() + 60_000
        DoseAlarmStore.synchronize(context, OWNER, doseAlarms(fireAt))

        DoseReminderReceiver().onReceive(
            context,
            Intent("medimate.action.DOSE_REMINDER").putExtra("id", ALARM_ID)
        )
        assertEquals(1, shadowOf(notificationManager).allNotifications.size)

        DoseReminderReceiver().onReceive(
            context,
            Intent("medimate.action.DOSE_REMINDER").putExtra("id", ALARM_ID + 1)
        )
        assertEquals(1, shadowOf(notificationManager).allNotifications.size)
    }

    @Test
    fun signOutCancelsDoseAlarmsAndClearsStoredOwner() {
        val fireAt = System.currentTimeMillis() + 60_000
        assertEquals(1, DoseAlarmStore.synchronize(context, OWNER, doseAlarms(fireAt)))
        assertEquals(1, DoseAlarmStore.status(context)["scheduled"])

        DoseAlarmStore.clear(context)

        assertEquals(0, DoseAlarmStore.status(context)["scheduled"])
        assertFalse(
            context.getSharedPreferences(DOSE_PREFERENCES, Context.MODE_PRIVATE)
                .contains(DOSE_OWNER_KEY)
        )
    }

    private fun medicineIds(vararg ids: String) = JSONArray().apply {
        ids.forEach(::put)
    }

    private fun doseAlarms(fireAt: Long) = JSONArray().put(
        JSONObject().put("id", ALARM_ID).put("at", fireAt)
    )

    private companion object {
        const val OWNER = "firebase-owner"
        const val OTHER_OWNER = "other-firebase-owner"
        const val PATIENT = "11111111-1111-1111-1111-111111111111"
        const val MEDICINE = "22222222-2222-2222-2222-222222222222"
        const val ALARM_ID = 1729
        const val REFILL_PREFERENCES = "medimate_private_refill_alerts"
        const val REFILL_PATIENTS_KEY = "patients"
        const val DOSE_PREFERENCES = "medimate_private_reminders"
        const val DOSE_OWNER_KEY = "owner"
    }
}
