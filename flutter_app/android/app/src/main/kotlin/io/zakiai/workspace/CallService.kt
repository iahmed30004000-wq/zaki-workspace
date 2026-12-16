package io.zakiai.workspace

import android.Manifest
import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.app.Service
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.content.pm.ServiceInfo
import android.graphics.drawable.Icon
import android.os.Build
import android.os.IBinder
import io.flutter.plugin.common.MethodChannel

/**
 * While a call runs (F5; the Kotlin app's CallService): a foreground service of the microphone (and the camera when it is allowed), so Android keeps
 * the call when the screen goes off or another app opens. Its ongoing notification opens the app and has «اطلع». Its words come from the app (the
 * generated dictionary): nothing here writes a sentence. Android stops an app whose foreground service has neither the microphone nor the camera, so
 * it is started only while one of them is allowed.
 */
class CallService : Service() {
    override fun onBind(intent: Intent?): IBinder? = null

    private var foreground = false

    /** Sharing the screen: the service also holds the screen capture (Android stops a capture whose app has no foreground service of that kind). */
    private var sharing = false

    private fun types(): Int {
        var types = 0
        if (granted(Manifest.permission.RECORD_AUDIO)) types = types or ServiceInfo.FOREGROUND_SERVICE_TYPE_MICROPHONE
        if (granted(Manifest.permission.CAMERA)) types = types or ServiceInfo.FOREGROUND_SERVICE_TYPE_CAMERA
        if (sharing && Build.VERSION.SDK_INT >= 29) types = types or ServiceInfo.FOREGROUND_SERVICE_TYPE_MEDIA_PROJECTION
        return types
    }

    private fun granted(p: String) = checkSelfPermission(p) == PackageManager.PERMISSION_GRANTED

    private fun quit() {
        sharing = false
        if (foreground) stopForeground(STOP_FOREGROUND_REMOVE)
        foreground = false
        stopSelf()
    }

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        when (intent?.action) {
            ACTION_LEAVE -> {
                channel?.invokeMethod("leave", null)
                quit()
            }
            ACTION_STOP -> quit()
            // the screen is shared (or not any more): the service announces the kind again. Only after the person agreed to the capture (the app asks first).
            ACTION_SCREEN_ON, ACTION_SCREEN_OFF -> {
                sharing = intent?.action == ACTION_SCREEN_ON
                if (!foreground) {
                    // no call to share in (the service was just made for this command): nothing to hold, nothing to keep
                    sharing = false
                    stopSelf()
                } else {
                    runCatching {
                        val n = notification(null)
                        if (Build.VERSION.SDK_INT >= 29) startForeground(ID, n, types()) else startForeground(ID, n)
                    }.onFailure { sharing = false }
                }
            }
            else -> {
                // started with startForegroundService: it becomes a foreground service at once (start() made sure it may)
                if (!foreground) {
                    val types = types()
                    if (types != 0) {
                        foreground = runCatching {
                            val n = notification(intent)
                            if (Build.VERSION.SDK_INT >= 29) startForeground(ID, n, types) else startForeground(ID, n)
                        }.isSuccess
                    }
                }
                if (!foreground) quit()
            }
        }
        return START_NOT_STICKY
    }

    private fun notification(intent: Intent?): Notification {
        val nm = getSystemService(NotificationManager::class.java)
        val title = intent?.getStringExtra(EXTRA_TITLE).orEmpty().ifEmpty { lastTitle }
        val text = intent?.getStringExtra(EXTRA_TEXT).orEmpty().ifEmpty { lastText }
        val leave = intent?.getStringExtra(EXTRA_LEAVE).orEmpty().ifEmpty { lastLeave }
        if (nm.getNotificationChannel(NOTIFICATION_CHANNEL) == null) {
            nm.createNotificationChannel(NotificationChannel(NOTIFICATION_CHANNEL, title, NotificationManager.IMPORTANCE_LOW))
        }
        val open = (packageManager.getLaunchIntentForPackage(packageName) ?: Intent()).apply { addFlags(Intent.FLAG_ACTIVITY_SINGLE_TOP) }
        val openPi = PendingIntent.getActivity(this, 1, open, PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT)
        val leavePi = PendingIntent.getService(this, 2, Intent(this, CallService::class.java).setAction(ACTION_LEAVE), PendingIntent.FLAG_IMMUTABLE)
        val action = Notification.Action.Builder(null as Icon?, leave, leavePi).build()
        return Notification.Builder(this, NOTIFICATION_CHANNEL)
            .setSmallIcon(android.R.drawable.sym_call_outgoing)
            .setContentTitle(title)
            .setContentText(text)
            .setOngoing(true)
            .setCategory(Notification.CATEGORY_CALL)
            .setContentIntent(openPi)
            .addAction(action)
            .build()
    }

    companion object {
        const val CHANNEL = "io.zakiai.workspace/call"
        private const val ID = 7301
        private const val NOTIFICATION_CHANNEL = "call-ongoing"
        private const val ACTION_LEAVE = "io.zakiai.workspace.call.LEAVE"
        private const val ACTION_STOP = "io.zakiai.workspace.call.STOP"
        private const val ACTION_SCREEN_ON = "io.zakiai.workspace.call.SCREEN_ON"
        private const val ACTION_SCREEN_OFF = "io.zakiai.workspace.call.SCREEN_OFF"
        private const val EXTRA_TITLE = "title"
        private const val EXTRA_TEXT = "text"
        private const val EXTRA_LEAVE = "leave"

        /** The app's side of the channel, while its engine runs: «اطلع» on the notification goes back through it. */
        @Volatile var channel: MethodChannel? = null

        private var lastTitle = ""
        private var lastText = ""
        private var lastLeave = ""

        /** False when there is nothing to keep (neither the microphone nor the camera allowed yet) or Android refused: the app asks again later. */
        fun start(context: Context, title: String, text: String, leave: String): Boolean {
            val ok = { p: String -> context.checkSelfPermission(p) == PackageManager.PERMISSION_GRANTED }
            // Android stops an app whose foreground service has no type it may use: without the microphone or the camera there is nothing to keep
            if (!ok(Manifest.permission.RECORD_AUDIO) && !ok(Manifest.permission.CAMERA)) return false
            val intent = Intent(context, CallService::class.java)
                .putExtra(EXTRA_TITLE, title)
                .putExtra(EXTRA_TEXT, text)
                .putExtra(EXTRA_LEAVE, leave)
            val started = runCatching { context.startForegroundService(intent) }.isSuccess
            if (started) {
                lastTitle = title
                lastText = text
                lastLeave = leave
            }
            return started
        }

        /** The call's service takes (or lets go of) the screen capture's kind. False when no call service runs. */
        fun screen(context: Context, on: Boolean): Boolean {
            if (lastTitle.isEmpty()) return false
            return runCatching {
                context.startService(Intent(context, CallService::class.java).setAction(if (on) ACTION_SCREEN_ON else ACTION_SCREEN_OFF))
            }.isSuccess
        }

        /** Through the service's own command: it is a foreground service by then, so it may stop (stopService before that would crash). */
        fun stop(context: Context) {
            if (lastTitle.isEmpty()) return
            lastTitle = ""
            runCatching { context.startService(Intent(context, CallService::class.java).setAction(ACTION_STOP)) }
                .onFailure { runCatching { context.stopService(Intent(context, CallService::class.java)) } }
        }
    }
}
