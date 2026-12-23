package id.zwart.saku

import android.content.Context
import android.media.AudioAttributes
import android.media.AudioFormat
import android.media.AudioManager
import android.media.AudioTrack
import android.util.Log
import java.util.concurrent.atomic.AtomicBoolean
import kotlin.concurrent.thread
import kotlin.math.PI
import kotlin.math.sin

object LipatVoice {
    private const val RATE = 16000
    private const val SYLLABLE_MS = 150
    private val playing = AtomicBoolean()

    // Six soft pitch slides, with different harmonics for each vowel.
    private val voice by lazy {
        val notes = intArrayOf(390, 510, 450, 330, 490, 580)
        val vowels = intArrayOf(5, 2, 3, 2, 4, 3)
        val frames = RATE * SYLLABLE_MS / 1000
        var phase = 0.0
        ShortArray(frames * notes.size) { i ->
            val n = i / frames
            val t = (i % frames).toDouble() / frames
            val pitch = notes[n] * (1.08 - 0.16 * t)
            phase += 2 * PI * pitch / RATE
            val envelope = sin(PI * t)
            val sample = sin(phase) + 0.38 * sin(vowels[n] * phase) + 0.15 * sin(6 * phase)
            (sample * envelope * envelope * 6500).toInt().toShort()
        }
    }

    fun play(context: Context) {
        if (!playing.compareAndSet(false, true)) return
        val app = context.applicationContext
        thread(name = "LipatVoice") {
            var track: AudioTrack? = null
            try {
                val audio = app.getSystemService(AudioManager::class.java) ?: return@thread
                if (audio.ringerMode != AudioManager.RINGER_MODE_NORMAL ||
                    audio.getStreamVolume(AudioManager.STREAM_MUSIC) == 0
                ) return@thread

                val samples = voice
                track = AudioTrack.Builder()
                    .setAudioAttributes(AudioAttributes.Builder()
                        .setUsage(AudioAttributes.USAGE_MEDIA)
                        .setContentType(AudioAttributes.CONTENT_TYPE_SONIFICATION)
                        .build())
                    .setAudioFormat(AudioFormat.Builder()
                        .setEncoding(AudioFormat.ENCODING_PCM_16BIT)
                        .setChannelMask(AudioFormat.CHANNEL_OUT_MONO)
                        .setSampleRate(RATE)
                        .build())
                    .setTransferMode(AudioTrack.MODE_STATIC)
                    .setBufferSizeInBytes(samples.size * 2)
                    .build()
                if (track.write(samples, 0, samples.size) != samples.size) return@thread
                track.play()
                Thread.sleep(samples.size * 1000L / RATE + 80)
            } catch (e: UnsupportedOperationException) {
                Log.w("LipatVoice", "Audio output unavailable", e)
            } catch (e: IllegalStateException) {
                Log.w("LipatVoice", "Unable to play greeting", e)
            } finally {
                track?.release()
                playing.set(false)
            }
        }
    }
}
