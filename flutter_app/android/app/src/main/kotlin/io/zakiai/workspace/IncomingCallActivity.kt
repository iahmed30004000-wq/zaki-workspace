package io.zakiai.workspace

import android.app.Activity
import android.app.KeyguardManager
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.content.IntentFilter
import android.graphics.Color
import android.graphics.drawable.GradientDrawable
import android.net.Uri
import android.os.Build
import android.os.Bundle
import android.os.Handler
import android.os.Looper
import android.view.Gravity
import android.view.View
import android.view.WindowManager
import android.widget.LinearLayout
import android.widget.TextView

/**
 * THE INCOMING CALL SCREEN, the way Android shows a real call: the ring notification's full-screen intent (`LineNotes.ring`) opens it OVER the lock screen with the
 * screen turned on. It shows who is calling and two big buttons, «answer» and «decline». «Answer» asks the phone to unlock (the system's own prompt when it is
 * secured) and opens the call in the app; «decline» only silences the ring on this phone. It closes by itself when the ring is over (the caller hung up, someone
 * answered, or the minute ended) — `LineNotes.cancelRing` tells it. The ring's sound and vibration come from the notification's channel, not from here.
 * Every word is the app's own (sent by the app, `LineStore.word`) or the ring's title from the site; this file writes none.
 */
class IncomingCallActivity : Activity() {
    private val over = object : BroadcastReceiver() {
        override fun onReceive(context: Context, intent: Intent) = finish()
    }
    private val handler = Handler(Looper.getMainLooper())
    private var registered = false

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        if (Build.VERSION.SDK_INT >= 27) {
            setShowWhenLocked(true)
            setTurnScreenOn(true)
        } else {
            @Suppress("DEPRECATION")
            window.addFlags(WindowManager.LayoutParams.FLAG_SHOW_WHEN_LOCKED or WindowManager.LayoutParams.FLAG_TURN_SCREEN_ON)
        }
        window.addFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON)
        // a ring that is already over (a late screen) never shows
        if (LineStore.ringTag(this).isEmpty()) {
            finish()
            return
        }
        val title = intent.getStringExtra("title").orEmpty()
        val body = intent.getStringExtra("body").orEmpty()
        val url = intent.getStringExtra("url").orEmpty()
        setContentView(build(title, body, url))
        ContextCompatRegister.register(this, over, IntentFilter(OVER))
        registered = true
        // the notification times out after a minute; the screen does too
        handler.postDelayed({ finish() }, LineNotes.RING_MS + 2_000)
    }

    private fun dp(v: Int) = (v * resources.displayMetrics.density).toInt()

    private fun round(color: Int) = GradientDrawable().apply {
        shape = GradientDrawable.OVAL
        setColor(color)
    }

    private fun button(label: String, color: Int, onClick: () -> Unit): View = LinearLayout(this).apply {
        orientation = LinearLayout.VERTICAL
        gravity = Gravity.CENTER_HORIZONTAL
        val dot = TextView(context).apply {
            background = round(color)
            minimumWidth = dp(76)
            minimumHeight = dp(76)
            width = dp(76)
            height = dp(76)
        }
        addView(dot)
        addView(TextView(context).apply {
            text = label
            setTextColor(Color.WHITE)
            textSize = 16f
            gravity = Gravity.CENTER
            setPadding(0, dp(10), 0, 0)
        })
        isClickable = true
        contentDescription = label
        setOnClickListener { onClick() }
    }

    private fun build(title: String, body: String, url: String): View {
        val root = LinearLayout(this).apply {
            orientation = LinearLayout.VERTICAL
            gravity = Gravity.CENTER_HORIZONTAL
            setBackgroundColor(Color.parseColor("#0B1220"))
            setPadding(dp(24), dp(96), dp(24), dp(72))
            layoutDirection = View.LAYOUT_DIRECTION_LOCALE
        }
        root.addView(TextView(this).apply {
            text = LineStore.word(context, "incoming")
            setTextColor(Color.parseColor("#9AA7BD"))
            textSize = 16f
            gravity = Gravity.CENTER
        })
        root.addView(TextView(this).apply {
            text = title
            setTextColor(Color.WHITE)
            textSize = 28f
            gravity = Gravity.CENTER
            setPadding(0, dp(16), 0, dp(8))
        })
        if (body.isNotEmpty()) {
            root.addView(TextView(this).apply {
                text = body
                setTextColor(Color.parseColor("#9AA7BD"))
                textSize = 16f
                gravity = Gravity.CENTER
            })
        }
        root.addView(View(this), LinearLayout.LayoutParams(0, 0, 1f))
        val row = LinearLayout(this).apply {
            orientation = LinearLayout.HORIZONTAL
            gravity = Gravity.CENTER
            weightSum = 2f
        }
        val lp = { LinearLayout.LayoutParams(0, LinearLayout.LayoutParams.WRAP_CONTENT, 1f) }
        row.addView(button(LineStore.word(this, "decline"), Color.parseColor("#D93F3F")) { decline() }, lp())
        row.addView(button(LineStore.word(this, "answer"), Color.parseColor("#2E9E5B")) { answer(url) }, lp())
        root.addView(row, LinearLayout.LayoutParams(LinearLayout.LayoutParams.MATCH_PARENT, LinearLayout.LayoutParams.WRAP_CONTENT))
        return root
    }

    private fun decline() {
        LineNotes.cancelRing(this)
        finish()
    }

    private fun answer(url: String) {
        LineNotes.cancelRing(this)
        val open = Intent(Intent.ACTION_VIEW, Uri.parse(url)).setClass(this, MainActivity::class.java).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_SINGLE_TOP)
        val keyguard = getSystemService(KeyguardManager::class.java)
        if (keyguard != null && keyguard.isKeyguardLocked) {
            // the system's own unlock prompt; the call opens once the phone is unlocked
            keyguard.requestDismissKeyguard(this, object : KeyguardManager.KeyguardDismissCallback() {
                override fun onDismissSucceeded() {
                    startActivity(open)
                    finish()
                }

                override fun onDismissCancelled() = finish()
                override fun onDismissError() = finish()
            })
        } else {
            startActivity(open)
            finish()
        }
    }

    @Deprecated("the call screen has no «back»: only answer or decline")
    override fun onBackPressed() {
        // a call is answered or declined, not backed out of
    }

    override fun onDestroy() {
        handler.removeCallbacksAndMessages(null)
        if (registered) runCatching { unregisterReceiver(over) }
        super.onDestroy()
    }

    companion object {
        /** Sent inside the app when the ring is over: the call screen closes. */
        const val OVER = "io.zakiai.workspace.RING_OVER"
    }
}

/** A receiver that no other app can reach (Android 13 asks to say so). */
object ContextCompatRegister {
    fun register(c: Context, r: BroadcastReceiver, f: IntentFilter) {
        if (Build.VERSION.SDK_INT >= 33) c.registerReceiver(r, f, Context.RECEIVER_NOT_EXPORTED) else c.registerReceiver(r, f)
    }
}
