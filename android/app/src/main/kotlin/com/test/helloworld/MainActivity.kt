package com.test.helloworld

import android.Manifest
import android.app.Activity
import android.app.AlarmManager
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.media.RingtoneManager
import android.net.Uri
import android.os.Build
import android.provider.OpenableColumns
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.File
import java.io.FileOutputStream

class MainActivity : FlutterActivity() {
    companion object {
        private const val CHANNEL = "com.test.helloworld/alarm"
        private const val REQ_POST_NOTIFICATIONS = 4101
        private const val REQ_PICK_AUDIO = 4102
        private const val REQ_PICK_RINGTONE = 4103
    }

    private var pendingPickerResult: MethodChannel.Result? = null
    private var pendingPermissionResult: MethodChannel.Result? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, CHANNEL)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "requestNotificationPermission" -> {
                        requestNotificationPermissionIfNeeded(result)
                    }
                    "scheduleAlarm" -> {
                        val id = call.argument<Int>("id") ?: 1001
                        val triggerAtMillis = call.argument<Number>("triggerAtMillis")?.toLong()
                            ?: (System.currentTimeMillis() + 60_000L)
                        val label = call.argument<String>("label") ?: "Your timer has finished"
                        val toneSource = call.argument<String>("toneSource") ?: "builtin:calm_chime"
                        scheduleAlarm(id, triggerAtMillis, label, toneSource)
                        result.success(true)
                    }
                    "cancelAlarm" -> {
                        val id = call.argument<Int>("id") ?: 1001
                        cancelAlarm(id)
                        result.success(true)
                    }
                    "previewTone" -> {
                        val toneSource = call.argument<String>("toneSource") ?: "builtin:calm_chime"
                        AlarmTonePlayer.playPreview(this, toneSource)
                        result.success(true)
                    }
                    "playAlarmTone" -> {
                        val toneSource = call.argument<String>("toneSource") ?: "builtin:calm_chime"
                        AlarmTonePlayer.playAlarm(this, toneSource)
                        result.success(true)
                    }
                    "stopTone" -> {
                        val id = call.argument<Int>("id") ?: 1001
                        AlarmTonePlayer.stop()
                        val nm = getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
                        nm.cancel(id)
                        result.success(true)
                    }
                    "pickAudioFile" -> {
                        launchAudioFilePicker(result)
                    }
                    "pickSystemRingtone" -> {
                        launchSystemRingtonePicker(result)
                    }
                    else -> result.notImplemented()
                }
            }
    }

    private fun requestNotificationPermissionIfNeeded(result: MethodChannel.Result) {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
            val granted = checkSelfPermission(Manifest.permission.POST_NOTIFICATIONS) ==
                PackageManager.PERMISSION_GRANTED
            if (granted) {
                result.success(true)
            } else {
                pendingPermissionResult = result
                requestPermissions(
                    arrayOf(Manifest.permission.POST_NOTIFICATIONS),
                    REQ_POST_NOTIFICATIONS
                )
            }
        } else {
            result.success(true)
        }
    }

    private fun scheduleAlarm(
        id: Int,
        triggerAtMillis: Long,
        label: String,
        toneSource: String
    ) {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU &&
            checkSelfPermission(Manifest.permission.POST_NOTIFICATIONS) != PackageManager.PERMISSION_GRANTED
        ) {
            requestPermissions(
                arrayOf(Manifest.permission.POST_NOTIFICATIONS),
                REQ_POST_NOTIFICATIONS
            )
        }

        val alarmManager = getSystemService(Context.ALARM_SERVICE) as AlarmManager
        val intent = Intent(this, AlarmReceiver::class.java).apply {
            putExtra(AlarmReceiver.EXTRA_ALARM_ID, id)
            putExtra(AlarmReceiver.EXTRA_LABEL, label)
            putExtra(AlarmReceiver.EXTRA_TONE_SOURCE, toneSource)
        }
        val pendingIntent = PendingIntent.getBroadcast(
            this,
            id,
            intent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        )

        try {
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
                if (alarmManager.canScheduleExactAlarms()) {
                    alarmManager.setExactAndAllowWhileIdle(
                        AlarmManager.RTC_WAKEUP,
                        triggerAtMillis,
                        pendingIntent
                    )
                } else {
                    alarmManager.setAndAllowWhileIdle(
                        AlarmManager.RTC_WAKEUP,
                        triggerAtMillis,
                        pendingIntent
                    )
                }
            } else if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
                alarmManager.setExactAndAllowWhileIdle(
                    AlarmManager.RTC_WAKEUP,
                    triggerAtMillis,
                    pendingIntent
                )
            } else {
                alarmManager.setExact(
                    AlarmManager.RTC_WAKEUP,
                    triggerAtMillis,
                    pendingIntent
                )
            }
        } catch (_: SecurityException) {
            alarmManager.setAndAllowWhileIdle(
                AlarmManager.RTC_WAKEUP,
                triggerAtMillis,
                pendingIntent
            )
        }
    }

    private fun cancelAlarm(id: Int) {
        val alarmManager = getSystemService(Context.ALARM_SERVICE) as AlarmManager
        val intent = Intent(this, AlarmReceiver::class.java)
        val pendingIntent = PendingIntent.getBroadcast(
            this,
            id,
            intent,
            PendingIntent.FLAG_NO_CREATE or PendingIntent.FLAG_IMMUTABLE
        )
        if (pendingIntent != null) {
            alarmManager.cancel(pendingIntent)
            pendingIntent.cancel()
        }
        AlarmTonePlayer.stop()
        val nm = getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
        nm.cancel(id)
    }

    private fun launchAudioFilePicker(result: MethodChannel.Result) {
        if (pendingPickerResult != null) {
            result.error("PICKER_BUSY", "A file picker is already open.", null)
            return
        }
        pendingPickerResult = result
        val intent = Intent(Intent.ACTION_OPEN_DOCUMENT).apply {
            addCategory(Intent.CATEGORY_OPENABLE)
            type = "audio/*"
        }
        try {
            startActivityForResult(intent, REQ_PICK_AUDIO)
        } catch (e: Exception) {
            pendingPickerResult = null
            result.error("PICKER_ERROR", e.message, null)
        }
    }

    private fun launchSystemRingtonePicker(result: MethodChannel.Result) {
        if (pendingPickerResult != null) {
            result.error("PICKER_BUSY", "A ringtone picker is already open.", null)
            return
        }
        pendingPickerResult = result
        val intent = Intent(RingtoneManager.ACTION_RINGTONE_PICKER).apply {
            putExtra(RingtoneManager.EXTRA_RINGTONE_TYPE, RingtoneManager.TYPE_ALARM)
            putExtra(RingtoneManager.EXTRA_RINGTONE_TITLE, "Select Alarm Tone")
            putExtra(RingtoneManager.EXTRA_RINGTONE_SHOW_SILENT, false)
            putExtra(RingtoneManager.EXTRA_RINGTONE_SHOW_DEFAULT, true)
        }
        try {
            startActivityForResult(intent, REQ_PICK_RINGTONE)
        } catch (e: Exception) {
            pendingPickerResult = null
            result.error("PICKER_ERROR", e.message, null)
        }
    }

    override fun onRequestPermissionsResult(
        requestCode: Int,
        permissions: Array<out String>,
        grantResults: IntArray
    ) {
        super.onRequestPermissionsResult(requestCode, permissions, grantResults)
        if (requestCode == REQ_POST_NOTIFICATIONS) {
            val granted = grantResults.isNotEmpty() &&
                grantResults[0] == PackageManager.PERMISSION_GRANTED
            pendingPermissionResult?.success(granted)
            pendingPermissionResult = null
        }
    }

    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        super.onActivityResult(requestCode, resultCode, data)

        if (requestCode == REQ_PICK_AUDIO) {
            val callback = pendingPickerResult
            pendingPickerResult = null
            if (callback == null) return

            if (resultCode == Activity.RESULT_OK && data?.data != null) {
                val uri = data.data!!
                val copied = copyUriToInternalToneFile(uri)
                if (copied != null) {
                    callback.success(copied)
                } else {
                    callback.success(
                        mapOf(
                            "name" to queryDisplayName(uri),
                            "source" to uri.toString()
                        )
                    )
                }
            } else {
                callback.success(null)
            }
        } else if (requestCode == REQ_PICK_RINGTONE) {
            val callback = pendingPickerResult
            pendingPickerResult = null
            if (callback == null) return

            if (resultCode == Activity.RESULT_OK && data != null) {
                @Suppress("DEPRECATION")
                val uri = data.getParcelableExtra<Uri>(RingtoneManager.EXTRA_RINGTONE_PICKED_URI)
                if (uri != null) {
                    val ringtone = RingtoneManager.getRingtone(this, uri)
                    val title = ringtone?.getTitle(this)?.takeIf { it.isNotBlank() }
                        ?: "System Alarm Tone"
                    callback.success(
                        mapOf(
                            "name" to title,
                            "source" to uri.toString()
                        )
                    )
                } else {
                    callback.success(null)
                }
            } else {
                callback.success(null)
            }
        }
    }

    private fun copyUriToInternalToneFile(uri: Uri): Map<String, String>? {
        return try {
            val displayName = queryDisplayName(uri)
            val safeName = displayName.replace(Regex("[^a-zA-Z0-9._-]"), "_")
            val tonesDir = File(filesDir, "alarm_tones")
            if (!tonesDir.exists()) {
                tonesDir.mkdirs()
            }
            val destFile = File(tonesDir, "${System.currentTimeMillis()}_$safeName")
            contentResolver.openInputStream(uri)?.use { input ->
                FileOutputStream(destFile).use { output ->
                    input.copyTo(output)
                }
            } ?: return null

            val cleanTitle = displayName.substringBeforeLast('.').ifBlank { displayName }
            mapOf(
                "name" to cleanTitle,
                "source" to destFile.absolutePath
            )
        } catch (_: Exception) {
            null
        }
    }

    private fun queryDisplayName(uri: Uri): String {
        try {
            contentResolver.query(uri, null, null, null, null)?.use { cursor ->
                val nameIndex = cursor.getColumnIndex(OpenableColumns.DISPLAY_NAME)
                if (nameIndex >= 0 && cursor.moveToFirst()) {
                    val name = cursor.getString(nameIndex)
                    if (!name.isNullOrBlank()) {
                        return name
                    }
                }
            }
        } catch (_: Exception) {
        }
        return "Custom Alarm Tone"
    }
}
