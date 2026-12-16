package io.zakiai.workspace

import com.google.firebase.messaging.FirebaseMessagingService
import com.google.firebase.messaging.RemoteMessage

/**
 * THE PUSH THAT WAKES A CLOSED APP (the owner's order of 2026-12-16: a call rings in full on a locked phone). The site sends a high-priority message of DATA only
 * (a ring, a missed call, a note, or «cancel»: the ring is over) to the address this phone gave it (`PushRegistrar`); Android starts this service even when the app
 * is closed, and it shows the same things the live line shows. Where the app is on screen it has its own ring and chat line, so nothing is shown here; a phone that
 * is not paired (signed out) shows nothing. The site's text is shown as sent; this file writes no sentence.
 */
class PushService : FirebaseMessagingService() {
    override fun onNewToken(token: String) {
        PushRegistrar.send(applicationContext, token)
    }

    override fun onMessageReceived(message: RemoteMessage) {
        val c = applicationContext
        if (LineStore.token(c).isEmpty()) return
        val d = message.data
        // only what the site addressed to the person paired NOW: an address the site still holds for the one who left rings for nobody here
        val owner = LineStore.owner(c)
        if (owner.isEmpty() || d["owner"] != owner) return
        val kind = d["kind"].orEmpty()
        // a ring that waited (Doze, a retry) past its minute is over: it would be a phantom call
        val at = d["at"]?.toLongOrNull()
        if (kind == "ring" && at != null && System.currentTimeMillis() - at > LineNotes.RING_MS) return
        handle(c, kind, d["title"].orEmpty(), d["body"].orEmpty(), d["url"], d["tag"].orEmpty())
    }

    companion object {
        /** What the live line does with an event, shared with this push: one place says how a ring, a missed call, a note or a cancel look. */
        fun handle(c: android.content.Context, kind: String, title: String, body: String, path: String?, tag: String) {
            when (kind) {
                "cancel" -> LineNotes.cancelRing(c, tag)
                "ring" -> if (!LineService.appInFront) LineNotes.ring(c, title, body, path, tag)
                "missed" -> {
                    LineNotes.cancelRing(c, tag)
                    if (!LineService.appInFront) LineNotes.note(c, title, body, path, tag)
                }
                "note" -> if (!LineService.appInFront) LineNotes.note(c, title, body, path, tag)
            }
        }
    }
}
