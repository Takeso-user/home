package pl.sergiuszmalcew.strengthhud.service

import android.content.Context
import android.media.AudioAttributes
import android.media.AudioFocusRequest
import android.media.AudioManager
import android.os.Bundle
import android.speech.tts.TextToSpeech
import android.speech.tts.UtteranceProgressListener
import pl.sergiuszmalcew.strengthhud.core.AppLanguage
import pl.sergiuszmalcew.strengthhud.core.VoiceEventPayload
import pl.sergiuszmalcew.strengthhud.core.VoicePhraseBuilder
import pl.sergiuszmalcew.strengthhud.core.WeightUnitPref
import java.util.Locale
import java.util.UUID

class VoiceSpeaker(context: Context) : TextToSpeech.OnInitListener {

    private val audioManager = context.getSystemService(Context.AUDIO_SERVICE) as AudioManager
    private var tts: TextToSpeech? = TextToSpeech(context.applicationContext, this)
    private var isReady = false

    @Volatile var isMuted: Boolean = false
    @Volatile var speechRate: Float = 1.05f

    private val audioAttributes = AudioAttributes.Builder()
        .setUsage(AudioAttributes.USAGE_ASSISTANCE_NAVIGATION_GUIDANCE)
        .setContentType(AudioAttributes.CONTENT_TYPE_SPEECH)
        .build()

    private val focusRequest = AudioFocusRequest.Builder(AudioManager.AUDIOFOCUS_GAIN_TRANSIENT_MAY_DUCK)
        .setAudioAttributes(audioAttributes)
        .setWillPauseWhenDucked(false)
        .build()

    override fun onInit(status: Int) {
        if (status == TextToSpeech.SUCCESS) {
            isReady = true
            tts?.setAudioAttributes(audioAttributes)
            tts?.setSpeechRate(speechRate)
            tts?.setOnUtteranceProgressListener(object : UtteranceProgressListener() {
                override fun onStart(utteranceId: String?) {}
                override fun onDone(utteranceId: String?) {
                    audioManager.abandonAudioFocusRequest(focusRequest)
                }

                @Deprecated("Deprecated in Java")
                override fun onError(utteranceId: String?) {
                    audioManager.abandonAudioFocusRequest(focusRequest)
                }
            })
        }
    }

    fun updateSpeechRate(rate: Float) {
        speechRate = rate.coerceIn(0.75f, 1.35f)
        tts?.setSpeechRate(speechRate)
    }

    fun speak(text: String, langTag: String = "en-US") {
        val clean = text.trim()
        if (!isReady || isMuted || clean.isEmpty()) return

        val locale = Locale.forLanguageTag(langTag)
        val avail = tts?.isLanguageAvailable(locale) ?: TextToSpeech.LANG_NOT_SUPPORTED
        if (avail >= TextToSpeech.LANG_AVAILABLE) {
            tts?.language = locale
        }

        audioManager.requestAudioFocus(focusRequest)
        val params = Bundle().apply {
            putFloat(TextToSpeech.Engine.KEY_PARAM_VOLUME, 1.0f)
        }
        tts?.speak(clean, TextToSpeech.QUEUE_FLUSH, params, UUID.randomUUID().toString())
    }

    fun speakSample(language: AppLanguage, unit: WeightUnitPref) {
        val name = when (language.resolvedCode()) {
            "ru" -> "Тяга верхнего блока"
            "pl" -> "Ściąganie drążka"
            else -> "Lat Pulldown"
        }
        val evt = VoiceEventPayload(
            event = "transition",
            exName = name,
            totalSets = 4,
            reps = 12,
            weightKg = 50.0,
            unit = unit.unitLabel,
            restSec = 90
        )
        val built = VoicePhraseBuilder.buildPhrase(evt, language, unit)
        speak(built.text, built.bcp47)
    }

    fun shutdown() {
        audioManager.abandonAudioFocusRequest(focusRequest)
        tts?.stop()
        tts?.shutdown()
        tts = null
        isReady = false
    }
}
