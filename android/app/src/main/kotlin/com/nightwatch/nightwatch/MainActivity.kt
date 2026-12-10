package com.nightwatch.nightwatch

import android.content.Context
import android.content.Intent
import android.hardware.Sensor
import android.hardware.SensorManager
import android.net.Uri
import android.os.Build
import android.os.PowerManager
import android.provider.Settings
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    companion object {
        private const val SENSOR_CHANNEL = "com.nightwatch.nightwatch/sensors"
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)

        MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            SENSOR_CHANNEL
        ).setMethodCallHandler { call, result ->
            when (call.method) {
                "checkSensorAvailability" -> {
                    val sensorManager =
                        getSystemService(Context.SENSOR_SERVICE) as? SensorManager
                    val hasAccelerometer =
                        sensorManager?.getDefaultSensor(Sensor.TYPE_ACCELEROMETER) != null
                    val hasGyroscope =
                        sensorManager?.getDefaultSensor(Sensor.TYPE_GYROSCOPE) != null
                    result.success(
                        mapOf(
                            "accelerometerAvailable" to hasAccelerometer,
                            "gyroscopeAvailable" to hasGyroscope,
                            "sdkInt" to Build.VERSION.SDK_INT
                        )
                    )
                }

                "isIgnoringBatteryOptimizations" -> {
                    val powerManager =
                        getSystemService(Context.POWER_SERVICE) as? PowerManager
                    val ignoring = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
                        powerManager?.isIgnoringBatteryOptimizations(packageName) ?: false
                    } else {
                        true
                    }
                    result.success(ignoring)
                }

                "requestIgnoreBatteryOptimizations" -> {
                    if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
                        try {
                            val intent =
                                Intent(Settings.ACTION_REQUEST_IGNORE_BATTERY_OPTIMIZATIONS).apply {
                                    data = Uri.parse("package:$packageName")
                                }
                            startActivity(intent)
                            result.success(true)
                        } catch (_: Exception) {
                            try {
                                val fallback =
                                    Intent(Settings.ACTION_IGNORE_BATTERY_OPTIMIZATION_SETTINGS)
                                startActivity(fallback)
                                result.success(true)
                            } catch (_: Exception) {
                                result.success(false)
                            }
                        }
                    } else {
                        result.success(true)
                    }
                }

                "getPendingBootRecovery" -> {
                    val prefs =
                        getSharedPreferences("FlutterSharedPreferences", Context.MODE_PRIVATE)
                    val pending = prefs.getBoolean("flutter.nightwatch_boot_recovery", false)
                    result.success(pending)
                }

                "clearPendingBootRecovery" -> {
                    val prefs =
                        getSharedPreferences("FlutterSharedPreferences", Context.MODE_PRIVATE)
                    prefs.edit().putBoolean("flutter.nightwatch_boot_recovery", false).apply()
                    result.success(true)
                }

                else -> result.notImplemented()
            }
        }
    }
}
