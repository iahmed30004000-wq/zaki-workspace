package io.zakiai.workspace

import android.app.Service
import android.content.Context
import android.content.Intent
import android.content.pm.ServiceInfo
import android.os.Build
import android.os.IBinder
import org.json.JSONObject
import java.io.IOException
import java.net.HttpURLConnection
import java.net.URL

/**
 * THE LIVE LINE (the Kotlin app's `StreamService`, ported). While the phone is paired this service keeps one request open to the site
 * (`/api/device/stream`, with the key of the pairing) and shows what arrives: notifications and the ring of a call, even when the app is closed.
 * It reconnects by itself (2 seconds, doubling to a minute) and replays what it missed. A refused key (the phone was unpaired on the site) stops it.
 */
class LineService : Service() {
    @Volatile private var running = false
    @Volatile private var greeted = false
    @Volatile private var connection: HttpURLConnection? = null

    override fun onBind(intent: Intent?): IBinder? = null

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        LineNotes.channels(this)
        if (Build.VERSION.SDK_INT >= 34) {
            startForeground(LineNotes.STATUS_ID, LineNotes.status(this), ServiceInfo.FOREGROUND_SERVICE_TYPE_REMOTE_MESSAGING)
        } else {
            startForeground(LineNotes.STATUS_ID, LineNotes.status(this))
        }
        if (!running) {
            running = true
            Thread({ loop() }, "zaki-line").start()
        }
        return START_STICKY
    }

    override fun onDestroy() {
        running = false
        connection?.disconnect()
        super.onDestroy()
    }

    private fun loop() {
        var backoff = 2_000L
        while (running) {
            val token = LineStore.token(this)
            if (token.isEmpty()) break
            greeted = false
            var code = 0
            try {
                code = connectOnce(token)
            } catch (_: Exception) {
                // no network, a cut line, anything the line could not read: try again below (a stray error never takes the app down)
            }
            if (code == 401) {
                // the phone was unpaired on the site: forget the key and stop
                LineStore.clear(this)
                LineNotes.cancelAll(this)
                break
            }
            if (greeted) backoff = 2_000
            try {
                Thread.sleep(if (code == 404) 300_000L else backoff)
            } catch (_: InterruptedException) {
                break
            }
            backoff = minOf(backoff * 2, 60_000L)
        }
        running = false
        stopSelf()
    }

    private fun connectOnce(token: String): Int {
        val base = LineStore.base(this)
        if (base.isEmpty()) return 0
        val c = URL("$base/api/device/stream?since=${LineStore.since(this)}").openConnection() as HttpURLConnection
        connection = c
        try {
            // the key is never sent anywhere but the site's own address
            c.instanceFollowRedirects = false
            c.setRequestProperty("Authorization", "Bearer $token")
            c.setRequestProperty("Accept", "text/event-stream")
            c.connectTimeout = 15_000
            // the site pings every 20 seconds: a silence of 75 means the line is dead
            c.readTimeout = 75_000
            val code = c.responseCode
            if (code != 200) return code
            c.inputStream.bufferedReader(Charsets.UTF_8).use { r ->
                var event = ""
                var data = ""
                while (running) {
                    val line = r.readLine() ?: break
                    when {
                        line.startsWith("event:") -> event = line.substring(6).trim()
                        line.startsWith("data:") -> data = line.substring(5).trim()
                        line.isEmpty() -> {
                            if (event.isNotEmpty()) handle(event, data)
                            event = ""
                            data = ""
                        }
                    }
                }
            }
            return 200
        } finally {
            c.disconnect()
            connection = null
        }
    }

    private fun handle(event: String, data: String) {
        try {
            val o = JSONObject(data)
            if (event == "hello") {
                greeted = true
                return
            }
            val title = o.optString("title")
            val body = o.optString("body")
            val path = o.optString("url")
            val tag = o.optString("tag")
            val at = o.optLong("at", 0)
            // the app on screen has its own ring and its own live line: the service speaks only while the app is not in front
            if (appInFront) return
            when (event) {
                "ring" -> LineNotes.ring(this, title, body, path)
                "missed" -> {
                    LineNotes.cancelRing(this)
                    LineNotes.note(this, title, body, path, tag)
                }
                "note" -> {
                    LineNotes.note(this, title, body, path, tag)
                    if (at > LineStore.since(this)) LineStore.setSince(this, at)
                }
            }
        } catch (_: Exception) {
            // a message the app cannot read is skipped; the line goes on
        }
    }

    companion object {
        /** Starts the line when the phone is paired. The system may refuse a start from the background (battery limits): the next opening starts it again. */
        fun start(c: Context) {
            if (LineStore.token(c).isEmpty()) return
            try {
                c.startForegroundService(Intent(c, LineService::class.java))
            } catch (_: RuntimeException) {
                // refused
            }
        }

        /** True while the app is on screen (MainActivity): its own ring and chat line do the work then. */
        @Volatile var appInFront = false

        fun stop(c: Context) {
            c.stopService(Intent(c, LineService::class.java))
            LineNotes.cancelAll(c)
        }
    }
}
