package io.zakiai.workspace

import android.content.Context
import org.json.JSONObject

/**
 * What the live line remembers on the phone (the Kotlin app's `Config`): the key of the pairing, the site's address, the time of the last notification
 * it showed, and the WORDS it shows (the app sends them from the generated dictionary when it starts the line; nothing here writes a sentence).
 * The service restarts after a reboot with no app running, so all of it is kept in the app's private preferences.
 */
object LineStore {
    private fun prefs(c: Context) = c.getSharedPreferences("zaki_line", Context.MODE_PRIVATE)

    fun token(c: Context): String = prefs(c).getString("token", "").orEmpty()
    fun deviceId(c: Context): String = prefs(c).getString("deviceId", "").orEmpty()

    /** Whose pairing it is (the person's id on the site): another person signing in on this phone never inherits it. */
    fun owner(c: Context): String = prefs(c).getString("owner", "").orEmpty()
    fun base(c: Context): String = prefs(c).getString("base", "").orEmpty()
    fun since(c: Context): Long = prefs(c).getLong("since", 0)
    fun setSince(c: Context, at: Long) = prefs(c).edit().putLong("since", at).apply()

    /** The words by name (`status`, `notes`, `calls`, `title`, `answer`, `decline`); a missing one is empty, never a guess. */
    fun word(c: Context, key: String): String = runCatching { JSONObject(prefs(c).getString("words", "{}").orEmpty()).optString(key) }.getOrDefault("")

    fun pair(c: Context, token: String, deviceId: String, owner: String, base: String, words: Map<String, String>) {
        prefs(c).edit()
            .putString("token", token).putString("deviceId", deviceId).putString("owner", owner).putString("base", base)
            .putString("words", JSONObject(words).toString())
            .putLong("since", System.currentTimeMillis())
            .apply()
    }

    /** The same pairing, new words or address (the app was updated or the language changed): the time of the last notification is kept. */
    fun refresh(c: Context, base: String, words: Map<String, String>) {
        prefs(c).edit().putString("base", base).putString("words", JSONObject(words).toString()).apply()
    }

    fun clear(c: Context) = prefs(c).edit().remove("token").remove("deviceId").remove("owner").remove("ringTag").remove("pushSent").apply()

    /** The call that is ringing now (its tag), "" when none: the live line and the push can both bring the same ring, and it is one call screen. */
    fun ringTag(c: Context): String = prefs(c).getString("ringTag", "").orEmpty()
    fun setRingTag(c: Context, tag: String) = prefs(c).edit().putString("ringTag", tag).apply()

    /** The ring that was cancelled last and when: a ring of the same tag that arrives late (a push is not ordered) is not shown. */
    fun cancelled(c: Context): Pair<String, Long> = prefs(c).getString("cancelTag", "").orEmpty() to prefs(c).getLong("cancelAt", 0)
    fun setCancelled(c: Context, tag: String) = prefs(c).edit().putString("cancelTag", tag).putLong("cancelAt", System.currentTimeMillis()).apply()

    /** The push address last given to the site, so an unchanged one is not sent again at every start. */
    fun pushSent(c: Context): String = prefs(c).getString("pushSent", "").orEmpty()
    fun setPushSent(c: Context, token: String) = prefs(c).edit().putString("pushSent", token).apply()

    /** A path of the site out of what the server sent; anything else opens the home page. Never another address. */
    fun siteUrl(c: Context, path: String?): String {
        val base = base(c)
        if (path == null || !path.startsWith("/") || path.startsWith("//") || path.length > 2000) return "$base/"
        return base + path
    }
}
