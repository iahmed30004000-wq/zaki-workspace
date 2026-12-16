package io.zakiai.workspace

import android.content.Context
import com.google.firebase.FirebaseApp
import com.google.firebase.messaging.FirebaseMessaging
import java.net.HttpURLConnection
import java.net.URL

/**
 * GIVES THE SITE THIS PHONE'S ADDRESS AT THE PUSH SERVICE, under the pairing's own key (`PUT /api/device/push-token`), and takes it back when the phone is unpaired.
 * Where the build has no push configuration (a test build: the release workflow writes it only when the owner gave the project's file) nothing happens and the
 * app works as before, with the live line only. Best effort: a site that cannot be reached is asked again at the next start.
 */
object PushRegistrar {
    /** True when this build carries a Firebase project (the release build, once the owner added the project's file to the workflow's environment). */
    fun available(c: Context): Boolean = runCatching { FirebaseApp.getApps(c).isNotEmpty() }.getOrDefault(false)

    /** At each start of the line: ask for the address and give it to the site when it changed. */
    fun register(c: Context) {
        if (!available(c) || LineStore.token(c).isEmpty()) return
        runCatching {
            FirebaseMessaging.getInstance().token.addOnCompleteListener { t ->
                if (t.isSuccessful && !t.result.isNullOrEmpty()) send(c.applicationContext, t.result!!)
            }
        }
    }

    /** Gives the site the address (in the background; an unchanged one is not sent again). */
    fun send(c: Context, token: String) {
        val key = LineStore.token(c)
        val base = LineStore.base(c)
        if (key.isEmpty() || base.isEmpty() || token == LineStore.pushSent(c)) return
        Thread {
            if (call(base, key, "PUT", org.json.JSONObject().put("token", token).toString())) LineStore.setPushSent(c, token)
        }.start()
    }

    /** Unpairing: the site forgets this phone's address (so a call for the old person does not ring here), and the push service forgets it too. Runs on its own thread. */
    fun release(c: Context, base: String, key: String) {
        if (key.isEmpty() || base.isEmpty()) return
        Thread {
            call(base, key, "DELETE", null)
            if (available(c)) runCatching { FirebaseMessaging.getInstance().deleteToken() }
        }.start()
    }

    /** The key is already gone (unpaired on the site): only this phone's own address is dropped, so nothing more reaches it for that person. */
    fun forget(c: Context) {
        if (available(c)) Thread { runCatching { FirebaseMessaging.getInstance().deleteToken() } }.start()
    }

    private fun call(base: String, key: String, method: String, json: String?): Boolean {
        return try {
            val conn = URL("$base/api/device/push-token").openConnection() as HttpURLConnection
            try {
                conn.instanceFollowRedirects = false
                conn.requestMethod = method
                conn.setRequestProperty("Authorization", "Bearer $key")
                conn.connectTimeout = 10_000
                conn.readTimeout = 10_000
                if (json != null) {
                    conn.doOutput = true
                    conn.setRequestProperty("Content-Type", "application/json")
                    conn.outputStream.use { it.write(json.toByteArray(Charsets.UTF_8)) }
                }
                conn.responseCode in 200..299
            } finally {
                conn.disconnect()
            }
        } catch (_: Exception) {
            false
        }
    }
}
