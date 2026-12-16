package io.zakiai.workspace

import android.app.AlarmManager
import android.app.PendingIntent
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent

/**
 * A ring that nobody answers becomes «مكالمة فائتة» after its minute, even when the site never says so (the person who rang may have closed their app): an alarm
 * set when the ring starts wakes this receiver, which — only if that same call is still ringing — stops the ring and writes the missed-call note.
 */
class RingTimeoutReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        val tag = intent.getStringExtra("tag").orEmpty()
        val current = LineStore.ringTag(context)
        // answered, declined or cancelled already (or another call is ringing now): nothing is missed
        if (current.isEmpty() || (tag.isNotEmpty() && current != tag)) return
        LineNotes.cancelRing(context)
        LineNotes.missed(context, intent.getStringExtra("who").orEmpty(), intent.getStringExtra("path"))
    }
}

object RingTimeout {
    private const val CODE = 4300

    private fun pending(c: Context, tag: String, who: String, path: String?): PendingIntent =
        PendingIntent.getBroadcast(
            c, CODE,
            Intent(c, RingTimeoutReceiver::class.java).setPackage(c.packageName).putExtra("tag", tag).putExtra("who", who).putExtra("path", path),
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
        )

    fun arm(c: Context, tag: String, who: String, path: String?) {
        val alarms = c.getSystemService(AlarmManager::class.java) ?: return
        // an inexact alarm needs no special permission; a minute later or a little after is the same to the person
        alarms.setAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, System.currentTimeMillis() + LineNotes.RING_MS + 1_000, pending(c, tag, who, path))
    }

    fun disarm(c: Context) {
        val alarms = c.getSystemService(AlarmManager::class.java) ?: return
        alarms.cancel(pending(c, "", "", null))
    }
}
