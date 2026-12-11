package com.nightwatch.nightwatch

import android.content.Context
import android.content.Intent
import android.hardware.Sensor
import android.hardware.SensorManager
import android.net.ConnectivityManager
import android.net.NetworkCapabilities
import android.net.Uri
import android.os.Build
import android.os.Bundle
import android.os.Handler
import android.os.Looper
import android.os.PowerManager
import android.provider.Settings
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

                else -> result.notImplemented()
            }
        }
    }

    override fun onDestroy() {
        try {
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
