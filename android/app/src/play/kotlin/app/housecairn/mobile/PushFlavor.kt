package app.housecairn.mobile

import android.content.Context
import android.os.Handler
import android.os.Looper
import androidx.work.ExistingWorkPolicy
import androidx.work.OneTimeWorkRequestBuilder
import androidx.work.OutOfQuotaPolicy
import androidx.work.WorkManager
import androidx.work.workDataOf
import com.google.android.gms.common.ConnectionResult
import com.google.android.gms.common.GoogleApiAvailabilityLight
import com.google.firebase.FirebaseApp
import com.google.firebase.FirebaseOptions
import com.google.firebase.messaging.FirebaseMessaging
import com.google.firebase.messaging.FirebaseMessagingService
import com.google.firebase.messaging.RemoteMessage
import dev.fluttercommunity.workmanager.BackgroundWorker
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

/**
 * FCM, in the `play` build only (docs/adr/0019-wake-up-push.md): the fallback
 * of a phone without a UnifiedPush distributor. The Firebase project comes
 * from the build (BuildConfig, filled from android/firebase.properties or a
 * CI secret, never from the repository); without it, `available` answers
 * false and the app is woken as the `foss` build is.
 *
 * The channel `app.housecairn.mobile/fcm`, from Dart: `available`, `token`,
 * `deleteToken`; to Dart: `token` (a new one), `wake` (a message, whose
 * content is never read).
 */
object PushFlavor {
    private const val CHANNEL = "app.housecairn.mobile/fcm"

    /** The task name of the background sync (lib/sync/background_sync.dart). */
    private const val FAMILY_SYNC_TASK = "app.housecairn.mobile.familySync"

    private var channel: MethodChannel? = null
    private val main = Handler(Looper.getMainLooper())

    fun attach(engine: FlutterEngine, context: Context) {
        val app = context.applicationContext
        val channel = MethodChannel(engine.dartExecutor.binaryMessenger, CHANNEL)
        channel.setMethodCallHandler { call, result ->
            when (call.method) {
                "available" -> result.success(firebase(app) != null && playServices(app))
                "token" -> {
                    if (firebase(app) == null) {
                        result.success(null)
                    } else {
                        FirebaseMessaging.getInstance().token.addOnCompleteListener { task ->
                            // Nothing of the token in a log.
                            result.success(if (task.isSuccessful) task.result else null)
                        }
                    }
                }
                "deleteToken" -> {
                    if (firebase(app) == null) {
                        result.success(null)
                    } else {
                        FirebaseMessaging.getInstance().deleteToken().addOnCompleteListener {
                            result.success(null)
                        }
                    }
                }
                else -> result.notImplemented()
            }
        }
        this.channel = channel
    }

    fun detach(engine: FlutterEngine) {
        channel?.setMethodCallHandler(null)
        channel = null
    }

    /** A new token, given to the app when it runs (it is sent at the next opening otherwise). */
    fun token(token: String) {
        main.post { channel?.invokeMethod("token", token) }
    }

    /**
     * A wake-up: the app on screen runs its round; otherwise one run of the
     * background sync task of WorkManager, which opens the phone as
     * `familySyncDispatcher` does (docs/adr/0018).
     */
    fun wake(context: Context) {
        main.post {
            val running = channel
            if (running != null) {
                running.invokeMethod("wake", null)
            } else {
                val request = OneTimeWorkRequestBuilder<BackgroundWorker>()
                    .setInputData(workDataOf(BackgroundWorker.DART_TASK_KEY to FAMILY_SYNC_TASK))
                    .setExpedited(OutOfQuotaPolicy.RUN_AS_NON_EXPEDITED_WORK_REQUEST)
                    .build()
                WorkManager.getInstance(context.applicationContext).enqueueUniqueWork(
                    "familySyncWake",
                    ExistingWorkPolicy.KEEP,
                    request,
                )
            }
        }
    }

    /** The Firebase app of this build, initialised once; null without a project. */
    fun firebase(context: Context): FirebaseApp? {
        FirebaseApp.getApps(context).firstOrNull()?.let { return it }
        if (BuildConfig.HC_FIREBASE_APP_ID.isEmpty() ||
            BuildConfig.HC_FIREBASE_API_KEY.isEmpty() ||
            BuildConfig.HC_FIREBASE_PROJECT_ID.isEmpty() ||
            BuildConfig.HC_FIREBASE_SENDER_ID.isEmpty()
        ) {
            return null
        }
        val options = FirebaseOptions.Builder()
            .setApplicationId(BuildConfig.HC_FIREBASE_APP_ID)
            .setApiKey(BuildConfig.HC_FIREBASE_API_KEY)
            .setProjectId(BuildConfig.HC_FIREBASE_PROJECT_ID)
            .setGcmSenderId(BuildConfig.HC_FIREBASE_SENDER_ID)
            .build()
        return FirebaseApp.initializeApp(context, options)
    }

    private fun playServices(context: Context): Boolean =
        GoogleApiAvailabilityLight.getInstance().isGooglePlayServicesAvailable(context) ==
            ConnectionResult.SUCCESS
}

/** The FCM messages of the relay: empty wake-ups (protocol section 3.5). */
class WakeMessagingService : FirebaseMessagingService() {
    override fun onCreate() {
        PushFlavor.firebase(this)
        super.onCreate()
    }

    override fun onNewToken(token: String) {
        PushFlavor.token(token)
    }

    override fun onMessageReceived(message: RemoteMessage) {
        PushFlavor.wake(this)
    }
}
