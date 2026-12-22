package com.test.helloworld

import android.content.Context
import android.media.AudioAttributes
import android.media.MediaPlayer
import android.media.RingtoneManager
import android.net.Uri
import android.os.Handler
import android.os.Looper
import java.io.File
import java.io.FileOutputStream
import java.nio.ByteBuffer
import java.nio.ByteOrder
import kotlin.math.PI
import kotlin.math.exp
import kotlin.math.sin

object AlarmTonePlayer {
    private var mediaPlayer: MediaPlayer? = null
    private val handler = Handler(Looper.getMainLooper())
    private var previewStopRunnable: Runnable? = null

    fun playPreview(context: Context, toneSource: String) {
        startPlayback(context, toneSource, looping = false)
        previewStopRunnable?.let { handler.removeCallbacks(it) }
        val runnable = Runnable { stop() }
        previewStopRunnable = runnable
        handler.postDelayed(runnable, 3500L)
    }

    fun playAlarm(context: Context, toneSource: String) {
        previewStopRunnable?.let { handler.removeCallbacks(it) }
        previewStopRunnable = null
        startPlayback(context, toneSource, looping = true)
    }

    fun stop() {
        previewStopRunnable?.let { handler.removeCallbacks(it) }
        previewStopRunnable = null
        try {
            mediaPlayer?.let { player ->
                if (player.isPlaying) {
                    player.stop()
                }
                player.reset()
                player.release()
            }
        } catch (_: Exception) {
        } finally {
            mediaPlayer = null
        }
    }

    private fun startPlayback(context: Context, toneSource: String, looping: Boolean) {
        stop()
        try {
            val player = MediaPlayer()
            val attrs = AudioAttributes.Builder()
                .setUsage(AudioAttributes.USAGE_ALARM)
                .setContentType(AudioAttributes.CONTENT_TYPE_SONIFICATION)
                .build()
            player.setAudioAttributes(attrs)
            player.isLooping = looping

            when {
                toneSource.startsWith("builtin:") -> {
                    val wavFile = ensureBuiltInToneFile(context, toneSource)
                    player.setDataSource(wavFile.absolutePath)
                }
                toneSource.startsWith("content://") -> {
                    player.setDataSource(context, Uri.parse(toneSource))
                }
                toneSource.startsWith("file://") -> {
                    player.setDataSource(context, Uri.parse(toneSource))
                }
                else -> {
                    val file = File(toneSource)
                    if (file.exists()) {
                        player.setDataSource(file.absolutePath)
                    } else {
                        val fallback = RingtoneManager.getDefaultUri(RingtoneManager.TYPE_ALARM)
                            ?: RingtoneManager.getDefaultUri(RingtoneManager.TYPE_NOTIFICATION)
                        player.setDataSource(context, fallback)
                    }
                }
            }

            player.setOnCompletionListener {
                if (!looping) {
                    stop()
                }
            }
            player.prepare()
            player.start()
            mediaPlayer = player
        } catch (_: Exception) {
            try {
                val fallbackUri = RingtoneManager.getDefaultUri(RingtoneManager.TYPE_ALARM)
                    ?: RingtoneManager.getDefaultUri(RingtoneManager.TYPE_NOTIFICATION)
                if (fallbackUri != null) {
                    val fallbackPlayer = MediaPlayer()
                    fallbackPlayer.setAudioAttributes(
                        AudioAttributes.Builder()
                            .setUsage(AudioAttributes.USAGE_ALARM)
                            .setContentType(AudioAttributes.CONTENT_TYPE_SONIFICATION)
                            .build()
                    )
                    fallbackPlayer.isLooping = looping
                    fallbackPlayer.setDataSource(context, fallbackUri)
                    fallbackPlayer.prepare()
                    fallbackPlayer.start()
                    mediaPlayer = fallbackPlayer
                }
            } catch (_: Exception) {
            }
        }
    }

    private fun ensureBuiltInToneFile(context: Context, toneSource: String): File {
        val dir = File(context.cacheDir, "builtin_tones")
        if (!dir.exists()) {
            dir.mkdirs()
        }
        val key = toneSource.removePrefix("builtin:").replace(Regex("[^a-zA-Z0-9_-]"), "_")
        val file = File(dir, "$key.wav")
        if (file.exists() && file.length() > 44) {
            return file
        }

        val notes: DoubleArray = when (toneSource) {
            "builtin:glacier_bell" -> doubleArrayOf(587.33, 739.99, 880.00, 1174.66)
            "builtin:nordic_mist" -> doubleArrayOf(440.00, 523.25, 659.25, 783.99)
            "builtin:gentle_pulse" -> doubleArrayOf(392.00, 493.88, 587.33, 493.88)
            else -> doubleArrayOf(523.25, 659.25, 783.99, 1046.50) // calm_chime
        }

        val sampleRate = 22050
        val noteDurationSec = 0.55
        val pauseSec = 0.45
        val samplesPerNote = (sampleRate * noteDurationSec).toInt()
        val totalSamples = (sampleRate * (notes.size * noteDurationSec + pauseSec)).toInt()
        val pcm = ShortArray(totalSamples)

        for ((index, freq) in notes.withIndex()) {
            val startSample = (index * samplesPerNote * 0.85).toInt()
            for (i in 0 until samplesPerNote) {
                val target = startSample + i
                if (target >= totalSamples) break
                val t = i.toDouble() / sampleRate
                val attack = (t / 0.025).coerceAtMost(1.0)
                val decay = exp(-3.5 * t)
                val fundamental = sin(2.0 * PI * freq * t)
                val harmonic = 0.25 * sin(2.0 * PI * freq * 2.0 * t)
                val sample = (fundamental + harmonic) * attack * decay * 0.45
                val mixed = pcm[target] + (sample * Short.MAX_VALUE).toInt()
                pcm[target] = mixed.coerceIn(Short.MIN_VALUE.toInt(), Short.MAX_VALUE.toInt()).toShort()
            }
        }

        writeWav(file, pcm, sampleRate)
        return file
    }

    private fun writeWav(file: File, pcm: ShortArray, sampleRate: Int) {
        val dataSize = pcm.size * 2
        val header = ByteBuffer.allocate(44).order(ByteOrder.LITTLE_ENDIAN)
        header.put("RIFF".toByteArray(Charsets.US_ASCII))
        header.putInt(36 + dataSize)
        header.put("WAVE".toByteArray(Charsets.US_ASCII))
        header.put("fmt ".toByteArray(Charsets.US_ASCII))
        header.putInt(16) // PCM chunk size
        header.putShort(1) // PCM format
        header.putShort(1) // Mono
        header.putInt(sampleRate)
        header.putInt(sampleRate * 2)
        header.putShort(2) // Block align
        header.putShort(16) // Bits per sample
        header.put("data".toByteArray(Charsets.US_ASCII))
        header.putInt(dataSize)

        val dataBuffer = ByteBuffer.allocate(dataSize).order(ByteOrder.LITTLE_ENDIAN)
        for (s in pcm) {
            dataBuffer.putShort(s)
        }

        FileOutputStream(file).use { out ->
            out.write(header.array())
            out.write(dataBuffer.array())
        }
    }
}
