package app.housecairn.mobile

import android.view.WindowManager
import io.flutter.embedding.android.FlutterFragmentActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

// A FragmentActivity: the system prompt of the app lock (biometrics or the
// code of the phone, `local_auth`) needs one.
class MainActivity : FlutterFragmentActivity() {
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        // The push of this build (docs/adr/0019): FCM in `play`, nothing more
        // in `foss` (src/foss and src/play).
        PushFlavor.attach(flutterEngine, applicationContext)
        // The app lock (docs/adr/0020): FLAG_SECURE only while the lock is on,
        // so that the list of recent apps and screenshots show nothing of the
        // homes. Off by default: without the lock the flag is never set.
        MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            "app.housecairn.mobile/screen_privacy",
        ).setMethodCallHandler { call, result ->
            if (call.method == "secure") {
                val on = call.arguments as? Boolean ?: false
                if (on) {
                    window.addFlags(WindowManager.LayoutParams.FLAG_SECURE)
                } else {
                    window.clearFlags(WindowManager.LayoutParams.FLAG_SECURE)
                }
                result.success(null)
            } else {
                result.notImplemented()
            }
        }
    }

    override fun cleanUpFlutterEngine(flutterEngine: FlutterEngine) {
        PushFlavor.detach(flutterEngine)
        super.cleanUpFlutterEngine(flutterEngine)
    }
}
