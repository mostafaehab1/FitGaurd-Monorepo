package com.example.fit_guard_app

import android.speech.tts.TextToSpeech
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.util.Locale

class MainActivity : FlutterActivity(), TextToSpeech.OnInitListener {
    private var textToSpeech: TextToSpeech? = null
    private var voiceChannel: MethodChannel? = null
    private var ttsReady = false
    private var pendingPhrase: String? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)

        textToSpeech = TextToSpeech(this, this)
        voiceChannel = MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            "fitguard/coach_cues"
        )
        voiceChannel?.setMethodCallHandler { call, result ->
            when (call.method) {
                "speak" -> {
                    val phrase = call.argument<String>("phrase")?.trim().orEmpty()
                    if (phrase.isNotEmpty()) speakCue(phrase)
                    result.success(null)
                }
                "stop" -> {
                    pendingPhrase = null
                    textToSpeech?.stop()
                    result.success(null)
                }
                else -> result.notImplemented()
            }
        }
    }

    override fun onInit(status: Int) {
        if (status != TextToSpeech.SUCCESS) return

        ttsReady = true
        val languageResult = textToSpeech?.setLanguage(Locale.getDefault())
        if (
            languageResult == TextToSpeech.LANG_MISSING_DATA ||
            languageResult == TextToSpeech.LANG_NOT_SUPPORTED
        ) {
            textToSpeech?.setLanguage(Locale.US)
        }
        textToSpeech?.setSpeechRate(1.04f)
        textToSpeech?.setPitch(1.0f)

        pendingPhrase?.let {
            pendingPhrase = null
            speakCue(it)
        }
    }

    private fun speakCue(phrase: String) {
        if (!ttsReady) {
            pendingPhrase = phrase
            return
        }
        textToSpeech?.speak(
            phrase,
            TextToSpeech.QUEUE_FLUSH,
            null,
            "fitguard_coach_${System.currentTimeMillis()}"
        )
    }

    override fun cleanUpFlutterEngine(flutterEngine: FlutterEngine) {
        voiceChannel?.setMethodCallHandler(null)
        voiceChannel = null
        pendingPhrase = null
        textToSpeech?.stop()
        textToSpeech?.shutdown()
        textToSpeech = null
        ttsReady = false
        super.cleanUpFlutterEngine(flutterEngine)
    }
}
