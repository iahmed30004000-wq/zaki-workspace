package io.zakiai.workspace

import android.content.Context
import android.media.AudioAttributes
import android.media.AudioManager
import android.media.Ringtone
import android.media.RingtoneManager
import android.os.Build
import android.os.VibrationEffect
import android.os.Vibrator
import android.os.VibratorManager

/**
 * The sound of a ring while the app is open (lib/src/calls/call_ring.dart, through the call's channel): the phone's own ringtone over and over, and the
 * vibration of the Kotlin app's ring channel (0, 700, 500, 700, 500). The phone's mode decides, as for any call: silent rings with neither, vibrate with
 * the vibration only. `sound = false` (a call is already on) only vibrates. Platform APIs only; it writes no sentence.
 */
object Ring {
    private val PATTERN = longArrayOf(0, 700, 500, 700, 500)

    private var tone: Ringtone? = null
    private var vibrator: Vibrator? = null

    @Synchronized
    fun start(context: Context, sound: Boolean) {
        stop()
        val audio = context.getSystemService(AudioManager::class.java)
        val mode = audio?.ringerMode ?: AudioManager.RINGER_MODE_NORMAL
        if (sound && mode == AudioManager.RINGER_MODE_NORMAL) {
            runCatching {
                val uri = RingtoneManager.getDefaultUri(RingtoneManager.TYPE_RINGTONE)
                val ringtone = RingtoneManager.getRingtone(context, uri)
                if (ringtone != null) {
                    ringtone.audioAttributes = AudioAttributes.Builder()
                        .setUsage(AudioAttributes.USAGE_NOTIFICATION_RINGTONE)
                        .setContentType(AudioAttributes.CONTENT_TYPE_SONIFICATION)
                        .build()
                    if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.P) ringtone.isLooping = true
                    ringtone.play()
                    tone = ringtone
                }
            }
        }
        if (mode != AudioManager.RINGER_MODE_SILENT) {
            runCatching {
                val v = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
                    context.getSystemService(VibratorManager::class.java)?.defaultVibrator
                } else {
                    context.getSystemService(Vibrator::class.java)
                }
                if (v != null && v.hasVibrator()) {
                    // repeat from the start until the ring ends
                    v.vibrate(VibrationEffect.createWaveform(PATTERN, 0))
                    vibrator = v
                }
            }
        }
    }

    @Synchronized
    fun stop() {
        runCatching { tone?.stop() }
        tone = null
        runCatching { vibrator?.cancel() }
        vibrator = null
    }
}
