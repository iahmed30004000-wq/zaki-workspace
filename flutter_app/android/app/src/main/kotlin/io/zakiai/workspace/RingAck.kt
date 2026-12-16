package io.zakiai.workspace

import android.content.Context
import org.json.JSONObject
import java.net.HttpURLConnection
import java.net.URL

/**
 * SAYS «THIS PHONE IS RINGING» to the site, for the caller (Ahmad's order of 2026-12-16): a call that rings the closed app (the push, or the live line's service) is
 * told to the site with the pairing's own key (`POST /api/device/call-ringing`, never a cookie), so the caller's «عم يتصل…» becomes «عم يرن…». Once per ring
 * (`LineNotes.ring` returns early for the same call), on its own thread, best effort: a site that cannot be reached leaves the caller on «عم يتصل…». Where the
 * app is on screen its own ring says it through the session instead (the Dart side), and this is never called.
 */
object RingAck {
    /** The call a ring's tag or page names: `call-<id>` or `/calls/<id>`; null for anything else (a note, a missed-call line). */
    fun callIdOf(tag: String, path: String?): String? {
        if (tag.startsWith("call-")) return tag.removePrefix("call-").takeIf { it.isNotEmpty() && it.length <= 60 }
        val p = path.orEmpty()
        val at = p.indexOf("/calls/")
        if (at < 0) return null
        return p.substring(at + 7).substringBefore('/').substringBefore('?').takeIf { it.isNotEmpty() && it.length <= 60 }
    }

    fun send(c: Context, callId: String) {
        val key = LineStore.token(c)
        val base = LineStore.base(c)
        if (key.isEmpty() || !base.startsWith("https://")) return
        Thread {
            runCatching {
                val conn = URL("$base/api/device/call-ringing").openConnection() as HttpURLConnection
                try {
                    conn.instanceFollowRedirects = false
                    conn.requestMethod = "POST"
                    conn.setRequestProperty("Authorization", "Bearer $key")
                    conn.setRequestProperty("Content-Type", "application/json")
                    conn.connectTimeout = 10_000
                    conn.readTimeout = 10_000
                    conn.doOutput = true
                    conn.outputStream.use { it.write(JSONObject().put("callId", callId).toString().toByteArray(Charsets.UTF_8)) }
                    conn.responseCode
                } finally {
                    conn.disconnect()
                }
            }
        }.start()
    }
}
