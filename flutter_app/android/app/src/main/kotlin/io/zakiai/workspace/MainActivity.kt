package io.zakiai.workspace

import io.flutter.embedding.android.FlutterFragmentActivity
import io.flutter.embedding.engine.FlutterEngine
import android.Manifest
import android.content.Intent
import android.content.pm.PackageManager
import android.os.Build
import io.flutter.plugin.common.MethodChannel

/**
 * The fingerprint lock (`local_auth`) needs a fragment activity to show the system prompt. The call's channel (`lib/src/calls/call_keeper.dart`)
 * starts and stops the call's foreground service, and hands «اطلع» on its notification back to the app.
 * The live line's channel (`lib/src/device/device_line.dart`) pairs the phone, starts and stops the line's service, and hands the page of a tapped
 * notification to the app's router.
 */
class MainActivity : FlutterFragmentActivity() {
    private var line: MethodChannel? = null

    /** The site page a notification asked for, until the app takes it. */
    private var pendingPath: String? = null

    private fun pathOf(intent: Intent?): String? {
        val data = intent?.data ?: return null
        val base = LineStore.base(this)
        if (base.isEmpty() || data.scheme != "https" || data.host != android.net.Uri.parse(base).host) return null
        val path = data.encodedPath ?: return null
        return if (data.encodedQuery.isNullOrEmpty()) path else "$path?${data.encodedQuery}"
    }

    override fun onCreate(savedInstanceState: android.os.Bundle?) {
        super.onCreate(savedInstanceState)
        // a restored process re-reads the intent that started it: the page is opened once, by the first start only
        if (savedInstanceState == null) pendingPath = pathOf(intent)
    }

    override fun onResume() {
        super.onResume()
        LineService.appInFront = true
    }

    override fun onPause() {
        LineService.appInFront = false
        super.onPause()
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        val path = pathOf(intent) ?: return
        val ch = line
        if (ch != null) ch.invokeMethod("open", path) else pendingPath = path
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        val channel = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, CallService.CHANNEL)
        channel.setMethodCallHandler { call, result ->
            when (call.method) {
                "start" -> result.success(
                    CallService.start(
                        this,
                        title = call.argument<String>("title") ?: "",
                        text = call.argument<String>("text") ?: "",
                        leave = call.argument<String>("leave") ?: "",
                    ),
                )
                "stop" -> {
                    CallService.stop(this)
                    result.success(null)
                }
                // sharing the screen: the service holds the capture while it is shared (the person's consent comes first, from the capture permission box)
                "screen" -> result.success(CallService.screen(this, call.argument<Boolean>("on") ?: false))
                // the ring of an incoming call while the app is open (lib/src/calls/call_ring.dart): the phone's ringtone and vibration
                "ring" -> {
                    Ring.start(this, sound = call.argument<Boolean>("sound") ?: true)
                    result.success(null)
                }
                "quiet" -> {
                    Ring.stop()
                    result.success(null)
                }
                else -> result.notImplemented()
            }
        }
        CallService.channel = channel

        // the app's own update (lib/src/update/app_updater.dart): the system's install box for a file the app downloaded and checked
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, UpdateInstaller.CHANNEL).setMethodCallHandler { call, result ->
            when (call.method) {
                "install" -> result.success(UpdateInstaller.install(this, call.argument<String>("path").orEmpty()))
                "openSettings" -> {
                    UpdateInstaller.openSettings(this)
                    result.success(null)
                }
                else -> result.notImplemented()
            }
        }

        // the voice take's pieces joined into one file (lib/src/chat/platform_real.dart › SystemAudioJoiner)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, VoiceJoiner.CHANNEL).setMethodCallHandler { call, result ->
            when (call.method) {
                "join" -> {
                    val paths = call.argument<List<String>>("paths").orEmpty()
                    val out = call.argument<String>("out").orEmpty()
                    // off the main thread: copying a few minutes of audio
                    Thread {
                        val done = VoiceJoiner.join(paths, out)
                        runOnUiThread { result.success(done) }
                    }.start()
                }
                else -> result.notImplemented()
            }
        }

        line = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, LINE_CHANNEL).also { ch ->
            ch.setMethodCallHandler { call, result ->
                when (call.method) {
                    "status" -> result.success(mapOf("paired" to LineStore.token(this).isNotEmpty(), "deviceId" to LineStore.deviceId(this), "owner" to LineStore.owner(this)))
                    "start" -> {
                        val words = (call.argument<Map<String, String>>("words") ?: emptyMap())
                        val base = call.argument<String>("base").orEmpty()
                        val token = call.argument<String>("token").orEmpty()
                        if (token.isNotEmpty()) LineStore.pair(this, token, call.argument<String>("deviceId").orEmpty(), call.argument<String>("owner").orEmpty(), base, words) else LineStore.refresh(this, base, words)
                        // the permissions are asked from `requestCallPermissions`, once, after the app has explained them in Arabic
                        LineService.start(this)
                        // the push address of this phone goes to the site under the pairing's key (nothing happens in a build without a push project)
                        PushRegistrar.register(this)
                        result.success(LineStore.token(this).isNotEmpty())
                    }
                    "stop" -> {
                        // the site forgets this phone's push address BEFORE the key is forgotten here: a call for the person who leaves must not ring on this phone
                        PushRegistrar.release(this, LineStore.base(this), LineStore.token(this))
                        LineNotes.cancelRing(this)
                        LineStore.clear(this)
                        LineService.stop(this)
                        result.success(null)
                    }
                    // what the incoming-call screen needs: the notifications, and (Android 14) the permission to open over the lock screen
                    "callPermissions" -> result.success(callPermissions())
                    "requestCallPermissions" -> {
                        // the notification box first; the full-screen settings page opens after its answer (two screens at once would cover each other)
                        if (Build.VERSION.SDK_INT >= 33 && checkSelfPermission(Manifest.permission.POST_NOTIFICATIONS) != PackageManager.PERMISSION_GRANTED) {
                            requestPermissions(arrayOf(Manifest.permission.POST_NOTIFICATIONS), 7302)
                        } else {
                            openFullScreenSettings()
                        }
                        result.success(null)
                    }
                    "initialPath" -> {
                        result.success(pendingPath)
                        pendingPath = null
                    }
                    else -> result.notImplemented()
                }
            }
        }
    }

    private fun openFullScreenSettings() {
        if (Build.VERSION.SDK_INT >= 34 && !getSystemService(android.app.NotificationManager::class.java).canUseFullScreenIntent()) {
            runCatching {
                startActivity(Intent(android.provider.Settings.ACTION_MANAGE_APP_USE_FULL_SCREEN_INTENT, android.net.Uri.parse("package:$packageName")))
            }
        }
    }

    override fun onRequestPermissionsResult(requestCode: Int, permissions: Array<out String>, grantResults: IntArray) {
        super.onRequestPermissionsResult(requestCode, permissions, grantResults)
        if (requestCode == 7302) openFullScreenSettings()
    }

    private fun callPermissions(): Map<String, Boolean> {
        val notifications = Build.VERSION.SDK_INT < 33 || checkSelfPermission(Manifest.permission.POST_NOTIFICATIONS) == PackageManager.PERMISSION_GRANTED
        val fullScreen = Build.VERSION.SDK_INT < 34 || getSystemService(android.app.NotificationManager::class.java).canUseFullScreenIntent()
        return mapOf("notifications" to notifications, "fullScreen" to fullScreen)
    }

    override fun cleanUpFlutterEngine(flutterEngine: FlutterEngine) {
        // the call lives in the app: when the app's engine goes, so does the call, and its service with it
        CallService.channel = null
        line = null
        CallService.stop(this)
        Ring.stop()
        super.cleanUpFlutterEngine(flutterEngine)
    }

    companion object {
        const val LINE_CHANNEL = "io.zakiai.workspace/line"
    }
}
