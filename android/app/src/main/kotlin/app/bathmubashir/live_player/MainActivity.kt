package app.bathmubashir.live_player

import android.Manifest
import android.app.NotificationManager
import android.app.PictureInPictureParams
import android.content.Context
import android.content.pm.PackageManager
import android.content.res.Configuration
import android.net.wifi.WifiManager
import android.os.Build
import android.util.Rational
import android.view.WindowManager
import com.ryanheise.audioservice.AudioServiceActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

/** Picture-in-picture, a lit screen and steady Wi-Fi for TV, and the notification permission; the rest is in Dart. */
class MainActivity : AudioServiceActivity() {
    private var channel: MethodChannel? = null
    private var tvShowing = false
    private var castFinder: CastFinder? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        castFinder = CastFinder(this, flutterEngine.dartExecutor.binaryMessenger)
        channel = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "app.bathmubashir/window").apply {
            setMethodCallHandler { call, result ->
                when (call.method) {
                    "tvShowing" -> {
                        tvShowing = call.arguments as Boolean
                        keepScreenOn(tvShowing)
                        result.success(null)
                    }
                    "keepWifi" -> {
                        keepWifi(call.arguments as Boolean)
                        result.success(null)
                    }
                    "clearNotification" -> {
                        getSystemService(NotificationManager::class.java).cancelAll()
                        result.success(null)
                    }
                    "askNotifications" -> {
                        askNotifications()
                        result.success(null)
                    }
                    else -> result.notImplemented()
                }
            }
        }
    }

    /** Radio can outlive this screen; it must not keep calling into it. */
    override fun cleanUpFlutterEngine(flutterEngine: FlutterEngine) {
        castFinder?.close()
        castFinder = null
        channel?.setMethodCallHandler(null)
        channel = null
        super.cleanUpFlutterEngine(flutterEngine)
    }

    /** Watching TV involves no touches, so the phone would dim and lock. Radio needs no screen. */
    private fun keepScreenOn(on: Boolean) {
        val flag = WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON
        if (on) window.addFlags(flag) else window.clearFlags(flag)
    }

    /** A TV that gets its stream from the phone needs the Wi-Fi at full speed while the screen is off, too. */
    @Suppress("DEPRECATION")
    private fun keepWifi(on: Boolean) {
        if (on && wifiLock == null) {
            val wifi = applicationContext.getSystemService(Context.WIFI_SERVICE) as WifiManager
            wifiLock = wifi.createWifiLock(WifiManager.WIFI_MODE_FULL_HIGH_PERF, "relay")
                .apply { setReferenceCounted(false) }
        }
        wifiLock?.run { if (on) acquire() else if (isHeld) release() }
    }

    /** Without this permission radio still plays, but its notification controls stay hidden. */
    private fun askNotifications() {
        val permission = Manifest.permission.POST_NOTIFICATIONS
        if (Build.VERSION.SDK_INT >= 33 && checkSelfPermission(permission) != PackageManager.PERMISSION_GRANTED) {
            requestPermissions(arrayOf(permission), 1)
        }
    }

    override fun onUserLeaveHint() {
        super.onUserLeaveHint()
        if (tvShowing && Build.VERSION.SDK_INT >= 26 &&
            packageManager.hasSystemFeature(PackageManager.FEATURE_PICTURE_IN_PICTURE)
        ) {
            // Throws when the user switched picture-in-picture off for this app; TV then just pauses.
            runCatching {
                enterPictureInPictureMode(PictureInPictureParams.Builder().setAspectRatio(Rational(16, 9)).build())
            }
        }
    }

    override fun onPictureInPictureModeChanged(isInPictureInPictureMode: Boolean, newConfig: Configuration) {
        super.onPictureInPictureModeChanged(isInPictureInPictureMode, newConfig)
        channel?.invokeMethod("pip", isInPictureInPictureMode)
    }

    private companion object {
        /** Outlives the screen, as playing on a TV does. */
        var wifiLock: WifiManager.WifiLock? = null
    }
}
