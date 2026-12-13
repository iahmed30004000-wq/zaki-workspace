package io.zakiai.workspace

import io.flutter.embedding.android.FlutterFragmentActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

/**
 * The fingerprint lock (`local_auth`) needs a fragment activity to show the system prompt. The call's channel (`lib/src/calls/call_keeper.dart`)
 * starts and stops the call's foreground service, and hands «اطلع» on its notification back to the app.
 */
class MainActivity : FlutterFragmentActivity() {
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
    }

    override fun cleanUpFlutterEngine(flutterEngine: FlutterEngine) {
        // the call lives in the app: when the app's engine goes, so does the call, and its service with it
        CallService.channel = null
        CallService.stop(this)
        Ring.stop()
        super.cleanUpFlutterEngine(flutterEngine)
    }
}
