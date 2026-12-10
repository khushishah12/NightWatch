package com.nightwatch.nightwatch

import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.os.Build
import androidx.core.app.NotificationCompat

/**
 * Handles Android device restart (`BOOT_COMPLETED` / `MY_PACKAGE_REPLACED`).
 *
 * Records a pending boot-recovery flag and posts an actionable notification
 * prompting resumption if elderly monitoring was enabled before reboot, avoiding
 * Android 14/15/16 background ForegroundServiceStartNotAllowedException crashes.
 */
class BootCompletedReceiver : BroadcastReceiver() {
    companion object {
        private const val CHANNEL_ID = "nightwatch_monitoring_foreground"
        private const val CHANNEL_NAME = "NightWatch Safety Monitoring"
        private const val BOOT_NOTIFICATION_ID = 4102
    }

    override fun onReceive(context: Context, intent: Intent?) {
        val action = intent?.action ?: return
        if (action != Intent.ACTION_BOOT_COMPLETED &&
            action != Intent.ACTION_MY_PACKAGE_REPLACED
        ) {
            return
        }

        val prefs = context.getSharedPreferences(
            "FlutterSharedPreferences",
            Context.MODE_PRIVATE
        )
        val collectionEnabled =
            prefs.getBoolean("flutter.sensor_collection_enabled", true)
        val monitoringPaused =
            prefs.getBoolean("flutter.monitoring_paused", false)

        if (!collectionEnabled || monitoringPaused) {
            return
        }

        prefs.edit().putBoolean("flutter.nightwatch_boot_recovery", true).apply()

        try {
            val manager =
                context.getSystemService(Context.NOTIFICATION_SERVICE) as? NotificationManager
                    ?: return

            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                val channel = NotificationChannel(
                    CHANNEL_ID,
                    CHANNEL_NAME,
                    NotificationManager.IMPORTANCE_LOW
                ).apply {
                    description = "Ongoing NightWatch elderly safety monitoring status"
                }
                manager.createNotificationChannel(channel)
            }

            val launchIntent = Intent(context, MainActivity::class.java).apply {
                flags = Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP
            }
            val pendingIntentFlags = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
                PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
            } else {
                PendingIntent.FLAG_UPDATE_CURRENT
            }
            val pendingIntent = PendingIntent.getActivity(
                context,
                BOOT_NOTIFICATION_ID,
                launchIntent,
                pendingIntentFlags
            )

            val notification = NotificationCompat.Builder(context, CHANNEL_ID)
                .setSmallIcon(R.mipmap.ic_launcher)
                .setContentTitle("NightWatch Monitoring Ready to Resume")
                .setContentText("Your phone restarted. Tap to resume safety sensor monitoring.")
                .setPriority(NotificationCompat.PRIORITY_DEFAULT)
                .setAutoCancel(true)
                .setContentIntent(pendingIntent)
                .build()

            manager.notify(BOOT_NOTIFICATION_ID, notification)
        } catch (_: SecurityException) {
            // POST_NOTIFICATIONS may be revoked on Android 13+; boot flag remains saved.
        } catch (_: Exception) {
            // Avoid crashing on OEM boot broadcast restrictions.
        }
    }
}
