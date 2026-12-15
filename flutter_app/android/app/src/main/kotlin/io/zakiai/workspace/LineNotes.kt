package io.zakiai.workspace

import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.Context
import android.content.Intent
import android.graphics.drawable.Icon
import android.media.AudioAttributes
import android.media.RingtoneManager
import android.net.Uri

/** Everything the live line shows (the Kotlin app's `Notifier`): the quiet «connected» line, the notifications, and the ring of a call. */
object LineNotes {
    private const val CH_STATUS = "line-status"
    private const val CH_NOTES = "line-notes"
    private const val CH_CALLS = "line-calls"
    const val STATUS_ID = 1
    private const val RING_ID = 4242
    private const val ICON = android.R.drawable.stat_notify_chat

    private fun manager(c: Context) = c.getSystemService(NotificationManager::class.java)

    fun channels(c: Context) {
        val nm = manager(c)
        nm.createNotificationChannel(NotificationChannel(CH_STATUS, LineStore.word(c, "status"), NotificationManager.IMPORTANCE_MIN).apply { setShowBadge(false) })
        nm.createNotificationChannel(NotificationChannel(CH_NOTES, LineStore.word(c, "notes"), NotificationManager.IMPORTANCE_HIGH))
        val calls = NotificationChannel(CH_CALLS, LineStore.word(c, "calls"), NotificationManager.IMPORTANCE_HIGH).apply {
            setSound(
                RingtoneManager.getDefaultUri(RingtoneManager.TYPE_RINGTONE),
                AudioAttributes.Builder().setUsage(AudioAttributes.USAGE_NOTIFICATION_RINGTONE).setContentType(AudioAttributes.CONTENT_TYPE_SONIFICATION).build(),
            )
            enableVibration(true)
            vibrationPattern = longArrayOf(0, 700, 500, 700, 500)
            lockscreenVisibility = Notification.VISIBILITY_PRIVATE
        }
        nm.createNotificationChannel(calls)
    }

    /** The line the phone shows while the app is connected (the system requires one for a service that keeps running). */
    fun status(c: Context): Notification =
        Notification.Builder(c, CH_STATUS).setSmallIcon(ICON).setContentTitle(LineStore.word(c, "title")).setContentIntent(open(c, LineStore.siteUrl(c, "/"), 10)).setOngoing(true).build()

    /** A tap opens this page of the site in the app (MainActivity hands it to the app's router). */
    private fun open(c: Context, url: String, code: Int): PendingIntent {
        val i = Intent(Intent.ACTION_VIEW, Uri.parse(url)).setClass(c, MainActivity::class.java).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_SINGLE_TOP)
        return PendingIntent.getActivity(c, code, i, PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE)
    }

    fun note(c: Context, title: String, body: String, path: String?, tag: String?) {
        val id = 10_000 + (((tag?.takeIf { it.isNotEmpty() } ?: title).hashCode() and 0x7fffffff) % 1_000_000)
        val n = Notification.Builder(c, CH_NOTES)
            .setSmallIcon(ICON).setContentTitle(title).setContentText(body)
            .setStyle(Notification.BigTextStyle().bigText(body))
            .setContentIntent(open(c, LineStore.siteUrl(c, path), id))
            .setAutoCancel(true).build()
        manager(c).notify(id, n)
    }

    /**
     * A call is ringing: a heads-up with «answer / decline», ringing until it is answered, declined or 45 seconds pass. «Decline» silences it on THIS
     * phone; the caller's own ring runs out (the site's decline door needs the session, which only the app holds). ⚠️ No full-screen screen over a
     * locked phone: that would put the app itself over the lock. 🔧 A locked phone rings and shows the heads-up; opening it answers.
     */
    fun ring(c: Context, title: String, body: String, path: String?) {
        val url = LineStore.siteUrl(c, path)
        val answer = open(c, url, RING_ID + 1)
        val decline = PendingIntent.getBroadcast(c, RING_ID + 2, Intent(c, LineDeclineReceiver::class.java).setPackage(c.packageName), PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE)
        val n = Notification.Builder(c, CH_CALLS)
            .setSmallIcon(ICON).setContentTitle(title).setContentText(body)
            .setCategory(Notification.CATEGORY_CALL).setOngoing(true).setAutoCancel(true).setTimeoutAfter(45_000)
            .setContentIntent(answer)
            .addAction(Notification.Action.Builder(Icon.createWithResource(c, ICON), LineStore.word(c, "answer"), answer).build())
            .addAction(Notification.Action.Builder(Icon.createWithResource(c, ICON), LineStore.word(c, "decline"), decline).build())
            .build()
        n.flags = n.flags or Notification.FLAG_INSISTENT
        manager(c).notify(RING_ID, n)
    }

    fun cancelRing(c: Context) = manager(c).cancel(RING_ID)

    /** Everything this line posted, gone (the person signed out or the phone was unpaired): nothing of them stays in the shade. */
    fun cancelAll(c: Context) = manager(c).cancelAll()
}
