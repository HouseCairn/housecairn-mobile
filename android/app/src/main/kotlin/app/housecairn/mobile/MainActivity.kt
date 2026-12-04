package app.housecairn.mobile

import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine

class MainActivity : FlutterActivity() {
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        // The push of this build (docs/adr/0019): FCM in `play`, nothing more
        // in `foss` (src/foss and src/play).
        PushFlavor.attach(flutterEngine, applicationContext)
    }

    override fun cleanUpFlutterEngine(flutterEngine: FlutterEngine) {
        PushFlavor.detach(flutterEngine)
        super.cleanUpFlutterEngine(flutterEngine)
    }
}
