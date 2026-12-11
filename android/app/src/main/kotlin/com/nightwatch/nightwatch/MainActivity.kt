package com.nightwatch.nightwatch

import android.Manifest
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.hardware.Sensor
import android.hardware.SensorManager
import android.location.Location
import android.location.LocationManager
import android.media.AudioAttributes
import android.media.Ringtone
import android.media.RingtoneManager
import android.net.ConnectivityManager
import android.net.NetworkCapabilities
import android.net.Uri
import android.os.Build
import android.os.Bundle
import android.os.Handler
import android.os.Looper
import android.os.PowerManager
import android.os.VibrationEffect
import android.os.Vibrator
import android.os.VibratorManager
import android.provider.Settings
import androidx.core.content.ContextCompat
import android.speech.RecognitionListener
import android.speech.RecognizerIntent
import android.speech.SpeechRecognizer
import android.speech.tts.TextToSpeech
import android.speech.tts.UtteranceProgressListener
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.util.Locale
import java.util.UUID

class MainActivity : FlutterActivity() {
    companion object {
        private const val SENSOR_CHANNEL = "com.nightwatch.nightwatch/sensors"
        private const val VOICE_CHANNEL = "com.nightwatch.nightwatch/voice"
    }

    private var sensorWakeLock: PowerManager.WakeLock? = null
    private var tts: TextToSpeech? = null
    private var ttsReady = false
    private var speechRecognizer: SpeechRecognizer? = null
    private var pendingSpeakResult: MethodChannel.Result? = null
    private var pendingListenResult: MethodChannel.Result? = null
    private var activeAlarmRingtone: Ringtone? = null
    private var activeVibrator: Vibrator? = null
    private val mainHandler = Handler(Looper.getMainLooper())

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)

        tts = TextToSpeech(this) { status ->
            ttsReady = status == TextToSpeech.SUCCESS
        }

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

                "acquireSensorWakeLock" -> {
                    try {
                        val pm = getSystemService(Context.POWER_SERVICE) as? PowerManager
                        if (sensorWakeLock == null && pm != null) {
                            sensorWakeLock = pm.newWakeLock(
                                PowerManager.PARTIAL_WAKE_LOCK,
                                "nightwatch:sensor_monitoring"
                            ).apply {
                                setReferenceCounted(false)
                            }
                        }
                        if (sensorWakeLock?.isHeld == false) {
                            sensorWakeLock?.acquire(12 * 60 * 60 * 1000L)
                        }
                        result.success(sensorWakeLock?.isHeld == true)
                    } catch (_: Exception) {
                        result.success(false)
                    }
                }

                "releaseSensorWakeLock" -> {
                    try {
                        if (sensorWakeLock?.isHeld == true) {
                            sensorWakeLock?.release()
                        }
                        result.success(true)
                    } catch (_: Exception) {
                        result.success(false)
                    }
                }

                "isNetworkConnected" -> {
                    try {
                        val cm =
                            getSystemService(Context.CONNECTIVITY_SERVICE) as? ConnectivityManager
                        val network = cm?.activeNetwork
                        val caps = cm?.getNetworkCapabilities(network)
                        val connected =
                            caps?.hasCapability(NetworkCapabilities.NET_CAPABILITY_INTERNET) == true
                        result.success(connected)
                    } catch (_: Exception) {
                        result.success(false)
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

                "getCurrentLocation" -> {
                    val fineGranted = ContextCompat.checkSelfPermission(
                        this,
                        Manifest.permission.ACCESS_FINE_LOCATION
                    ) == PackageManager.PERMISSION_GRANTED
                    val coarseGranted = ContextCompat.checkSelfPermission(
                        this,
                        Manifest.permission.ACCESS_COARSE_LOCATION
                    ) == PackageManager.PERMISSION_GRANTED
                    if (!fineGranted && !coarseGranted) {
                        result.success(
                            mapOf(
                                "granted" to false,
                                "latitude" to null,
                                "longitude" to null
                            )
                        )
                        return@setMethodCallHandler
                    }
                    try {
                        val lm = getSystemService(Context.LOCATION_SERVICE) as? LocationManager
                        var best: Location? = null
                        val providers = listOf(
                            LocationManager.GPS_PROVIDER,
                            LocationManager.NETWORK_PROVIDER,
                            LocationManager.PASSIVE_PROVIDER
                        )
                        for (p in providers) {
                            try {
                                val loc = lm?.getLastKnownLocation(p)
                                if (loc != null && (best == null || loc.time > best.time)) {
                                    best = loc
                                }
                            } catch (_: SecurityException) {
                            }
                        }
                        if (best != null) {
                            result.success(
                                mapOf(
                                    "granted" to true,
                                    "latitude" to best.latitude,
                                    "longitude" to best.longitude
                                )
                            )
                        } else {
                            result.success(
                                mapOf(
                                    "granted" to true,
                                    "latitude" to null,
                                    "longitude" to null
                                )
                            )
                        }
                    } catch (_: Exception) {
                        result.success(
                            mapOf(
                                "granted" to true,
                                "latitude" to null,
                                "longitude" to null
                            )
                        )
                    }
                }

                else -> result.notImplemented()
            }
        }

        MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            VOICE_CHANNEL
        ).setMethodCallHandler { call, result ->
            when (call.method) {
                "isVoiceAvailable" -> {
                    result.success(
                        mapOf(
                            "ttsReady" to ttsReady,
                            "speechRecognitionAvailable" to
                                SpeechRecognizer.isRecognitionAvailable(this)
                        )
                    )
                }

                "speak" -> {
                    val text = call.argument<String>("text") ?: ""
                    val localeTag = call.argument<String>("locale") ?: "en-IN"
                    if (!ttsReady || text.isEmpty()) {
                        result.success(false)
                        return@setMethodCallHandler
                    }
                    val locale = Locale.forLanguageTag(localeTag)
                    tts?.language = locale
                    val utteranceId = UUID.randomUUID().toString()
                    pendingSpeakResult?.success(false)
                    pendingSpeakResult = result
                    tts?.setOnUtteranceProgressListener(object : UtteranceProgressListener() {
                        override fun onStart(id: String?) {}
                        override fun onDone(id: String?) {
                            mainHandler.post {
                                pendingSpeakResult?.success(true)
                                pendingSpeakResult = null
                            }
                        }

                        @Deprecated("Deprecated in API 21")
                        override fun onError(id: String?) {
                            mainHandler.post {
                                pendingSpeakResult?.success(false)
                                pendingSpeakResult = null
                            }
                        }
                    })
                    tts?.speak(text, TextToSpeech.QUEUE_FLUSH, null, utteranceId)
                }

                "startListening" -> {
                    val localeTag = call.argument<String>("locale") ?: "en-IN"
                    if (!SpeechRecognizer.isRecognitionAvailable(this)) {
                        result.success("")
                        return@setMethodCallHandler
                    }
                    mainHandler.post {
                        try {
                            speechRecognizer?.destroy()
                            speechRecognizer = SpeechRecognizer.createSpeechRecognizer(this)
                            pendingListenResult?.success("")
                            pendingListenResult = result
                            speechRecognizer?.setRecognitionListener(object : RecognitionListener {
                                override fun onReadyForSpeech(params: Bundle?) {}
                                override fun onBeginningOfSpeech() {}
                                override fun onRmsChanged(rmsdB: Float) {}
                                override fun onBufferReceived(buffer: ByteArray?) {}
                                override fun onEndOfSpeech() {}
                                override fun onError(error: Int) {
                                    pendingListenResult?.success("")
                                    pendingListenResult = null
                                }

                                override fun onResults(results: Bundle?) {
                                    val matches = results?.getStringArrayList(
                                        SpeechRecognizer.RESULTS_RECOGNITION
                                    )
                                    pendingListenResult?.success(
                                        matches?.firstOrNull() ?: ""
                                    )
                                    pendingListenResult = null
                                }

                                override fun onPartialResults(partialResults: Bundle?) {}
                                override fun onEvent(eventType: Int, params: Bundle?) {}
                            })

                            val intent = Intent(RecognizerIntent.ACTION_RECOGNIZE_SPEECH).apply {
                                putExtra(
                                    RecognizerIntent.EXTRA_LANGUAGE_MODEL,
                                    RecognizerIntent.LANGUAGE_MODEL_FREE_FORM
                                )
                                putExtra(RecognizerIntent.EXTRA_LANGUAGE, localeTag)
                                putExtra(RecognizerIntent.EXTRA_LANGUAGE_PREFERENCE, localeTag)
                                putExtra(RecognizerIntent.EXTRA_MAX_RESULTS, 3)
                            }
                            speechRecognizer?.startListening(intent)
                        } catch (_: Exception) {
                            pendingListenResult?.success("")
                            pendingListenResult = null
                        }
                    }
                }

                "stopVoice" -> {
                    mainHandler.post {
                        tts?.stop()
                        speechRecognizer?.stopListening()
                        pendingSpeakResult?.success(false)
                        pendingSpeakResult = null
                        pendingListenResult?.success("")
                        pendingListenResult = null
                        result.success(true)
                    }
                }

                "startAlarmRingtone" -> {
                    mainHandler.post {
                        try {
                            activeAlarmRingtone?.stop()
                            val alarmUri = RingtoneManager.getDefaultUri(RingtoneManager.TYPE_ALARM)
                                ?: RingtoneManager.getDefaultUri(RingtoneManager.TYPE_RINGTONE)
                            val ringtone = RingtoneManager.getRingtone(applicationContext, alarmUri)
                            if (ringtone != null) {
                                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.P) {
                                    ringtone.isLooping = true
                                }
                                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.LOLLIPOP) {
                                    ringtone.audioAttributes = AudioAttributes.Builder()
                                        .setUsage(AudioAttributes.USAGE_ALARM)
                                        .setContentType(AudioAttributes.CONTENT_TYPE_SONIFICATION)
                                        .build()
                                }
                                ringtone.play()
                                activeAlarmRingtone = ringtone
                            }
                            val vibrator = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
                                val vm = getSystemService(Context.VIBRATOR_MANAGER_SERVICE) as? VibratorManager
                                vm?.defaultVibrator
                            } else {
                                @Suppress("DEPRECATION")
                                getSystemService(Context.VIBRATOR_SERVICE) as? Vibrator
                            }
                            activeVibrator = vibrator
                            if (vibrator != null && vibrator.hasVibrator()) {
                                val pattern = longArrayOf(0, 600, 400, 600, 800)
                                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                                    vibrator.vibrate(VibrationEffect.createWaveform(pattern, 0))
                                } else {
                                    @Suppress("DEPRECATION")
                                    vibrator.vibrate(pattern, 0)
                                }
                            }
                            result.success(true)
                        } catch (_: Exception) {
                            result.success(false)
                        }
                    }
                }

                "stopAlarmRingtone" -> {
                    mainHandler.post {
                        try {
                            activeAlarmRingtone?.stop()
                            activeAlarmRingtone = null
                            activeVibrator?.cancel()
                            result.success(true)
                        } catch (_: Exception) {
                            result.success(false)
                        }
                    }
                }

                "makePhoneCall" -> {
                    val number = call.argument<String>("phoneNumber")?.trim() ?: ""
                    if (number.isEmpty()) {
                        result.success(false)
                        return@setMethodCallHandler
                    }
                    try {
                        val cleaned = number.replace(Regex("""[^0-9+*#]"""), "")
                        val uri = Uri.parse("tel:$cleaned")
                        val canCallDirectly = ContextCompat.checkSelfPermission(
                            this,
                            Manifest.permission.CALL_PHONE
                        ) == PackageManager.PERMISSION_GRANTED
                        val intent = Intent(
                            if (canCallDirectly) Intent.ACTION_CALL else Intent.ACTION_DIAL,
                            uri
                        ).apply {
                            addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                        }
                        startActivity(intent)
                        result.success(true)
                    } catch (_: Exception) {
                        result.success(false)
                    }
                }

                else -> result.notImplemented()
            }
        }
    }

    override fun onDestroy() {
        try {
            activeAlarmRingtone?.stop()
            activeVibrator?.cancel()
            if (sensorWakeLock?.isHeld == true) {
                sensorWakeLock?.release()
            }
            tts?.shutdown()
            speechRecognizer?.destroy()
        } catch (_: Exception) {
        }
        super.onDestroy()
    }
}
