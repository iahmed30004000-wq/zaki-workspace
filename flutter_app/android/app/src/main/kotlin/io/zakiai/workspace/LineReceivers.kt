package io.zakiai.workspace

import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent

/** After the phone starts, or the app is updated, the live line comes back by itself when the phone is paired. */
class LineBootReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) = LineService.start(context)
}

/** «Decline» on the ring notification: the ring stops on this phone. */
class LineDeclineReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) = LineNotes.cancelRing(context)
}
