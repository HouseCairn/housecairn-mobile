package app.housecairn.mobile

import android.content.Context
import io.flutter.embedding.engine.FlutterEngine

/**
 * The `foss` build: no code of Google, so no FCM. The channel
 * `app.housecairn.mobile/fcm` has no handler here, and the app reads that as
 * "no FCM on this phone" (lib/sync/push/system_push.dart); UnifiedPush and
 * the background sync remain (docs/adr/0019-wake-up-push.md).
 */
object PushFlavor {
    @Suppress("UNUSED_PARAMETER")
    fun attach(engine: FlutterEngine, context: Context) {}

    @Suppress("UNUSED_PARAMETER")
    fun detach(engine: FlutterEngine) {}
}
