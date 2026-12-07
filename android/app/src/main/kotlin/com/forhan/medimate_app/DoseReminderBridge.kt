package com.forhan.medimate_app

import android.Manifest
import android.app.Activity
import android.app.AlarmManager
import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.net.Uri
import android.os.Build
import android.provider.Settings
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodChannel
import java.security.MessageDigest
import org.json.JSONArray
import org.json.JSONObject

private const val CHANNEL = "medimate/dose_reminders"
private const val NOTIFICATION_CHANNEL = "medimate_medication"
private const val ACTION_REMINDER = "medimate.action.DOSE_REMINDER"
private const val PREFS = "medimate_private_reminders"
private const val KEY_ALARMS = "alarms"
private const val KEY_OWNER = "owner"
private const val KEY_EXACT = "exact"
private const val MAX_ALARMS = 32
private const val REFILL_PREFS = "medimate_private_refill_alerts"
private const val KEY_REFILL_OWNER = "owner"
private const val KEY_REFILL_PATIENTS = "patients"
private const val MAX_REFILL_ALERTS = 256

internal object DoseAlarmStore {
    fun permissionGranted(context: Context): Boolean {
        val notifications = context.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
        if (!notifications.areNotificationsEnabled()) return false
        return Build.VERSION.SDK_INT < 33 ||
            context.checkSelfPermission(Manifest.permission.POST_NOTIFICATIONS) == PackageManager.PERMISSION_GRANTED
    }

    fun status(context: Context): Map<String, Any> {
        val stored = context.getSharedPreferences(PREFS, Context.MODE_PRIVATE)
        val exact = exactAllowed(manager(context))
        if (stored.contains(KEY_ALARMS) && stored.getBoolean(KEY_EXACT, false) != exact) {
            restore(context)
        }
        val alarms = JSONArray(stored.getString(KEY_ALARMS, "[]"))
        val now = System.currentTimeMillis()
        var future = 0
        for (index in 0 until alarms.length()) {
            val item = alarms.optJSONObject(index) ?: continue
            if (item.optInt("id") > 0 && item.optLong("at") > now) future++
        }
        return mapOf("enabled" to permissionGranted(context), "scheduled" to future, "exact" to exact)
    }

    fun ensureChannel(context: Context) {
        val manager = context.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
        if (Build.VERSION.SDK_INT >= 26) {
            manager.createNotificationChannel(NotificationChannel(
                NOTIFICATION_CHANNEL, "Medication reminders", NotificationManager.IMPORTANCE_HIGH
            ).apply { description = "Private scheduled dose reminders" })
        }
    }

    private fun pending(context: Context, id: Int): PendingIntent = PendingIntent.getBroadcast(
        context, id,
        Intent(context, DoseReminderReceiver::class.java).apply {
            action = ACTION_REMINDER
            putExtra("id", id)
        }, PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
    )

    private fun manager(context: Context): AlarmManager =
        context.getSystemService(Context.ALARM_SERVICE) as AlarmManager

    private fun exactAllowed(alarms: AlarmManager): Boolean =
        Build.VERSION.SDK_INT < Build.VERSION_CODES.S || alarms.canScheduleExactAlarms()

    private fun arm(alarms: AlarmManager, at: Long, operation: PendingIntent, exact: Boolean) {
        if (exact) {
            try {
                alarms.setExactAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, at, operation)
                return
            } catch (_: SecurityException) {
                // Access can be revoked between checking and arming the alarm.
            }
        }
        alarms.setAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, at, operation)
    }

    fun clear(context: Context) {
        val preferences = context.getSharedPreferences(PREFS, Context.MODE_PRIVATE)
        val previous = JSONArray(preferences.getString(KEY_ALARMS, "[]"))
        for (index in 0 until previous.length()) {
            val id = previous.optJSONObject(index)?.optInt("id") ?: continue
            manager(context).cancel(pending(context, id))
            (context.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager).cancel(id)
        }
        preferences.edit().remove(KEY_ALARMS).remove(KEY_OWNER).remove(KEY_EXACT).apply()
        clearRefillAlerts(context)
    }

    private fun refillTag(owner: String, patientId: String, medicineId: String): String {
        val input = "$owner|$patientId|$medicineId".toByteArray(Charsets.UTF_8)
        val digest = MessageDigest.getInstance("SHA-256").digest(input)
        val encoded = digest.joinToString("") { "%02x".format(it) }
        return "medimate_refill_$encoded"
    }

    private fun refillState(context: Context): JSONObject {
        val preferences = context.getSharedPreferences(REFILL_PREFS, Context.MODE_PRIVATE)
        return try {
            JSONObject(preferences.getString(KEY_REFILL_PATIENTS, "{}") ?: "{}")
        } catch (error: Exception) {
            throw IllegalStateException("Invalid local refill alert state", error)
        }
    }

    private fun clearRefillAlerts(context: Context) {
        val preferences = context.getSharedPreferences(REFILL_PREFS, Context.MODE_PRIVATE)
        val owner = preferences.getString(KEY_REFILL_OWNER, null)
        if (owner != null) {
            val patients = refillState(context)
            val notifications = context.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
            val patientKeys = patients.keys()
            while (patientKeys.hasNext()) {
                val patientId = patientKeys.next()
                val medicines = patients.optJSONArray(patientId) ?: continue
                for (index in 0 until medicines.length()) {
                    val medicineId = medicines.optString(index)
                    if (medicineId.isNotBlank()) {
                        notifications.cancel(refillTag(owner, patientId, medicineId), 0)
                    }
                }
            }
        }
        if (!preferences.edit().clear().commit()) {
            throw IllegalStateException("Unable to clear local refill alert state")
        }
    }

    fun synchronizeRefillAlerts(
        context: Context,
        owner: String,
        patientId: String,
        desired: JSONArray
    ): Int {
        val idPattern = Regex("[0-9a-fA-F-]{36}")
        if (owner.isBlank() || owner.length > 160 ||
            !idPattern.matches(patientId) || desired.length() > MAX_REFILL_ALERTS
        ) {
            throw IllegalArgumentException("Invalid refill alert synchronization request")
        }
        val desiredIds = linkedSetOf<String>()
        for (index in 0 until desired.length()) {
            val medicineId = desired.optString(index)
            if (!idPattern.matches(medicineId) || !desiredIds.add(medicineId)) {
                throw IllegalArgumentException("Invalid refill medicine identifier")
            }
        }

        val preferences = context.getSharedPreferences(REFILL_PREFS, Context.MODE_PRIVATE)
        val previousOwner = preferences.getString(KEY_REFILL_OWNER, null)
        if (previousOwner != null && previousOwner != owner) {
            clearRefillAlerts(context)
        }

        val patients = refillState(context)
        val previousArray = patients.optJSONArray(patientId) ?: JSONArray()
        val previousIds = linkedSetOf<String>()
        for (index in 0 until previousArray.length()) {
            val medicineId = previousArray.optString(index)
            if (idPattern.matches(medicineId)) previousIds.add(medicineId)
        }

        val notifications = context.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
        for (medicineId in previousIds - desiredIds) {
            notifications.cancel(refillTag(owner, patientId, medicineId), 0)
        }

        val enabled = permissionGranted(context)
        val newlyAlerted = if (enabled) desiredIds - previousIds else emptySet()
        if (enabled) {
            ensureChannel(context)
            for (medicineId in newlyAlerted) {
                val builder = if (Build.VERSION.SDK_INT >= 26)
                    Notification.Builder(context, NOTIFICATION_CHANNEL)
                else Notification.Builder(context)
                val notification = builder
                    .setSmallIcon(android.R.drawable.ic_dialog_info)
                    .setContentTitle("Refill reminder")
                    .setContentText("One of your medicines is running low.")
                    .setAutoCancel(true)
                    .setVisibility(Notification.VISIBILITY_PRIVATE)
                    .build()
                notifications.notify(refillTag(owner, patientId, medicineId), 0, notification)
            }
        }

        val nextIds = if (enabled) desiredIds else previousIds.intersect(desiredIds)
        patients.put(patientId, JSONArray(nextIds.toList()))
        if (!preferences.edit()
                .putString(KEY_REFILL_OWNER, owner)
                .putString(KEY_REFILL_PATIENTS, patients.toString())
                .commit()
        ) {
            throw IllegalStateException("Unable to persist refill alert state")
        }
        return newlyAlerted.size
    }

    fun synchronize(context: Context, owner: String, desired: JSONArray): Int {
        if (owner.isBlank() || owner.length > 160 || desired.length() > MAX_ALARMS) {
            throw IllegalArgumentException("Invalid reminder synchronization request")
        }
        val now = System.currentTimeMillis()
        val next = linkedMapOf<Int, Long>()
        for (index in 0 until desired.length()) {
            val item = desired.getJSONObject(index)
            val id = item.getInt("id")
            val at = item.getLong("at")
            if (id <= 0 || next.containsKey(id) || at > now + 32L * 86400000L) {
                throw IllegalArgumentException("Invalid reminder timestamp or identifier")
            }
            // An occurrence may expire between Dart planning and this native call.
            // Do not fail the entire batch because an alarm has just passed.
            if (at > now) next[id] = at
        }
        val preferences = context.getSharedPreferences(PREFS, Context.MODE_PRIVATE)
        val previous = JSONArray(preferences.getString(KEY_ALARMS, "[]"))
        val previousOwner = preferences.getString(KEY_OWNER, null)
        val old = linkedMapOf<Int, Long>()
        for (index in 0 until previous.length()) {
            val item = previous.optJSONObject(index) ?: continue
            val id = item.optInt("id")
            val at = item.optLong("at")
            if (id > 0 && at > now) old[id] = at
        }
        if (!permissionGranted(context)) {
            clear(context)
            return 0
        }
        ensureChannel(context)
        val alarmManager = manager(context)
        val exact = exactAllowed(alarmManager)
        val previousExact = preferences.getBoolean(KEY_EXACT, false)
        val timingChanged = previousExact != exact
        val sameOwner = previousOwner == owner
        val toRemove = old.filter { (id, at) -> !sameOwner || next[id] != at }
        val toAdd = next.filter { (id, at) -> timingChanged || !sameOwner || old[id] != at }
        val notifications = context.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
        val newJson = JSONArray()
        for ((id, at) in next) {
            newJson.put(JSONObject().put("id", id).put("at", at))
        }
        try {
            // Only changed/removed alarms are canceled. Stable alarms remain armed.
            for ((id, _) in toRemove) alarmManager.cancel(pending(context, id))
            for ((id, at) in toAdd) {
                arm(alarmManager, at, pending(context, id), exact)
            }
            // State is published only after all native alarm operations complete.
            if (!preferences.edit().putString(KEY_OWNER, owner)
                    .putBoolean(KEY_EXACT, exact)
                    .putString(KEY_ALARMS, newJson.toString()).commit()) {
                throw IllegalStateException("Unable to persist reminder plan")
            }
            for ((id, _) in toRemove) {
                // Never cancel a new notification with a reused identifier.
                if (!next.containsKey(id)) notifications.cancel(id)
            }
            return next.size
        } catch (error: Exception) {
            // Best-effort recovery: cancel newly scheduled entries, restore the old
            // alarm times and old private metadata. Log failures separately.
            for ((id, _) in toAdd) {
                try { alarmManager.cancel(pending(context, id)) }
                catch (rollback: Exception) { android.util.Log.e("MediMateReminders", "Alarm rollback cancel failed", rollback) }
            }
            for ((id, at) in old) {
                try { arm(alarmManager, at, pending(context, id), previousExact) }
                catch (rollback: Exception) { android.util.Log.e("MediMateReminders", "Alarm rollback restore failed", rollback) }
            }
            val restore = preferences.edit().putString(KEY_ALARMS, previous.toString())
                .putBoolean(KEY_EXACT, previousExact)
            if (previousOwner == null) restore.remove(KEY_OWNER)
            else restore.putString(KEY_OWNER, previousOwner)
            if (!restore.commit()) android.util.Log.e("MediMateReminders", "Alarm rollback metadata persistence failed")
            throw error
        }
    }

    fun restore(context: Context) {
        if (!permissionGranted(context)) return
        val stored = context.getSharedPreferences(PREFS, Context.MODE_PRIVATE)
        val previous = JSONArray(stored.getString(KEY_ALARMS, "[]"))
        val now = System.currentTimeMillis()
        val alarms = manager(context)
        val exact = exactAllowed(alarms)
        for (index in 0 until previous.length()) {
            val item = previous.optJSONObject(index) ?: continue
            val at = item.optLong("at")
            val id = item.optInt("id")
            if (id > 0 && at > now) {
                arm(alarms, at, pending(context, id), exact)
            }
        }
        stored.edit().putBoolean(KEY_EXACT, exact).apply()
    }

    fun isKnown(context: Context, id: Int): Boolean {
        val stored = JSONArray(context.getSharedPreferences(PREFS, Context.MODE_PRIVATE)
            .getString(KEY_ALARMS, "[]"))
        return (0 until stored.length()).any { stored.optJSONObject(it)?.optInt("id") == id }
    }
}

class DoseReminderReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        when (intent.action) {
            Intent.ACTION_BOOT_COMPLETED, Intent.ACTION_MY_PACKAGE_REPLACED,
            AlarmManager.ACTION_SCHEDULE_EXACT_ALARM_PERMISSION_STATE_CHANGED ->
                DoseAlarmStore.restore(context)
            ACTION_REMINDER -> {
                val id = intent.getIntExtra("id", -1)
                if (id <= 0 || !DoseAlarmStore.isKnown(context, id) || !DoseAlarmStore.permissionGranted(context)) return
                DoseAlarmStore.ensureChannel(context)
                val builder = if (Build.VERSION.SDK_INT >= 26)
                    Notification.Builder(context, NOTIFICATION_CHANNEL)
                else Notification.Builder(context)
                val notification = builder
                    .setSmallIcon(android.R.drawable.ic_dialog_info)
                    .setContentTitle("Medication reminder")
                    .setContentText("You have a scheduled dose.")
                    .setAutoCancel(true)
                    .setVisibility(Notification.VISIBILITY_PRIVATE)
                    .build()
                (context.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager)
                    .notify(id, notification)
            }
        }
    }
}

internal object DoseReminderBridge {
    fun attach(activity: Activity, messenger: BinaryMessenger) {
        DoseAlarmStore.ensureChannel(activity)
        MethodChannel(messenger, CHANNEL).setMethodCallHandler { call, result ->
            try {
                when (call.method) {
                    "permissionStatus" -> result.success(DoseAlarmStore.status(activity))
                    "requestPermission" -> {
                        if (DoseAlarmStore.permissionGranted(activity)) {
                            result.success(true)
                        } else {
                            if (Build.VERSION.SDK_INT >= 33 &&
                                activity.checkSelfPermission(Manifest.permission.POST_NOTIFICATIONS) != PackageManager.PERMISSION_GRANTED
                            ) {
                                activity.requestPermissions(arrayOf(Manifest.permission.POST_NOTIFICATIONS), 7411)
                            }
                            // The user grants permission asynchronously; tap again to sync.
                            result.success(false)
                        }
                    }
                    "requestExactAlarmAccess" -> {
                        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
                            activity.startActivity(Intent(
                                Settings.ACTION_REQUEST_SCHEDULE_EXACT_ALARM,
                                Uri.fromParts("package", activity.packageName, null)
                            ))
                        }
                        result.success(null)
                    }
                    "synchronize" -> {
                        val args = call.arguments as? Map<*, *> ?: throw IllegalArgumentException("Missing arguments")
                        val owner = args["owner"] as? String ?: throw IllegalArgumentException("Missing owner")
                        val entries = args["alarms"] as? List<*> ?: throw IllegalArgumentException("Missing alarms")
                        val json = JSONArray()
                        for (entry in entries) {
                            val item = entry as? Map<*, *> ?: throw IllegalArgumentException("Invalid alarm")
                            json.put(JSONObject().put("id", (item["id"] as Number).toInt())
                                .put("at", (item["at"] as Number).toLong()))
                        }
                        result.success(DoseAlarmStore.synchronize(activity, owner, json))
                    }
                    "synchronizeRefillAlerts" -> {
                        val args = call.arguments as? Map<*, *> ?: throw IllegalArgumentException("Missing arguments")
                        val owner = args["owner"] as? String ?: throw IllegalArgumentException("Missing owner")
                        val patientId = args["patientId"] as? String ?: throw IllegalArgumentException("Missing patient")
                        val medicineIds = args["medicineIds"] as? List<*> ?: throw IllegalArgumentException("Missing medicines")
                        val ids = JSONArray()
                        for (medicineId in medicineIds) {
                            ids.put(medicineId as? String ?: throw IllegalArgumentException("Invalid medicine"))
                        }
                        result.success(
                            DoseAlarmStore.synchronizeRefillAlerts(
                                activity,
                                owner,
                                patientId,
                                ids
                            )
                        )
                    }
                    "clear" -> { DoseAlarmStore.clear(activity); result.success(null) }
                    else -> result.notImplemented()
                }
            } catch (error: Exception) {
                android.util.Log.e(
                    "MediMateReminders",
                    "Native reminder operation failed",
                    error
                )
                result.error(
                    "REMINDER_PLATFORM_ERROR",
                    "Unable to update Android reminders",
                    null
                )
            }
        }
    }
}
