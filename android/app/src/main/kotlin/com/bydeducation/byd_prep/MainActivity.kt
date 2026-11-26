package com.bydeducation.byd_prep

import android.app.NotificationManager
import android.content.Context
import android.content.Intent
import android.net.ConnectivityManager
import android.net.NetworkCapabilities
import android.net.wifi.WifiManager
import android.os.Build
import android.os.SystemClock
import android.provider.Settings
import android.view.WindowManager
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

/**
 * Native support for offline Full-Length Mocks:
 *  - Do Not Disturb (channel "byd_prep/exam_focus"): required before a mock. While the exam is
 *    open, notifications and calls are silenced and their banners and full-screen pop-ups are
 *    hidden. The phone's own Do Not Disturb mode and settings are saved first and put back after
 *    the exam, even if the app was closed mid-exam.
 *  - Device checks (channel "byd_prep/device"): airplane mode, Wi-Fi and internet state, a clock
 *    the student can't change (time since boot), boot count to spot restarts, and blocking
 *    screenshots and screen recording for proctored mocks.
 */
class MainActivity : FlutterActivity() {
    private val prefs by lazy { getSharedPreferences("exam_focus", Context.MODE_PRIVATE) }
    private val notifications by lazy { getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        val messenger = flutterEngine.dartExecutor.binaryMessenger

        MethodChannel(messenger, "byd_prep/exam_focus").setMethodCallHandler { call, result ->
            when (call.method) {
                "hasAccess" -> result.success(hasAccess())
                "openAccessSettings" -> {
                    open(Settings.ACTION_NOTIFICATION_POLICY_ACCESS_SETTINGS)
                    result.success(null)
                }
                "start" -> result.success(startFocus())
                "stop" -> {
                    stopFocus()
                    result.success(null)
                }
                else -> result.notImplemented()
            }
        }

        MethodChannel(messenger, "byd_prep/device").setMethodCallHandler { call, result ->
            when (call.method) {
                "offlineStatus" -> result.success(offlineStatus())
                "openAirplaneSettings" -> {
                    open(Settings.ACTION_AIRPLANE_MODE_SETTINGS)
                    result.success(null)
                }
                "openWifiSettings" -> {
                    open(Settings.ACTION_WIFI_SETTINGS)
                    result.success(null)
                }
                // Milliseconds since the phone booted. Keeps counting while the app is closed and
                // can't be changed in settings, unlike the wall clock.
                "elapsedRealtime" -> result.success(SystemClock.elapsedRealtime())
                "bootCount" -> result.success(
                    if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.N) Settings.Global.getInt(contentResolver, Settings.Global.BOOT_COUNT, -1) else -1
                )
                "setSecure" -> {
                    if (call.arguments as Boolean) {
                        window.addFlags(WindowManager.LayoutParams.FLAG_SECURE)
                    } else {
                        window.clearFlags(WindowManager.LayoutParams.FLAG_SECURE)
                    }
                    result.success(null)
                }
                else -> result.notImplemented()
            }
        }
    }

    private fun open(action: String) = startActivity(Intent(action).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK))

    // ---- Offline checks --------------------------------------------------------------------

    private fun offlineStatus(): Map<String, Boolean> {
        val airplane = Settings.Global.getInt(contentResolver, Settings.Global.AIRPLANE_MODE_ON, 0) != 0
        val wifi = (applicationContext.getSystemService(Context.WIFI_SERVICE) as WifiManager).isWifiEnabled
        val cm = getSystemService(Context.CONNECTIVITY_SERVICE) as ConnectivityManager
        // Any connected network counts (Wi-Fi, mobile data, Bluetooth or USB tethering, VPN).
        @Suppress("DEPRECATION")
        val online = cm.allNetworks.any { n ->
            cm.getNetworkCapabilities(n)?.hasCapability(NetworkCapabilities.NET_CAPABILITY_INTERNET) == true
        }
        return mapOf("airplane" to airplane, "wifi" to wifi, "online" to online)
    }

    // ---- Do Not Disturb ---------------------------------------------------------------------

    private fun hasAccess() = Build.VERSION.SDK_INT >= Build.VERSION_CODES.M && notifications.isNotificationPolicyAccessGranted

    /** Alarms only, with banners and full-screen pop-ups hidden. False if it couldn't (no access). */
    private fun startFocus(): Boolean {
        if (!hasAccess()) return false
        // Save the student's own mode and settings once, so a second start can't overwrite them with ours.
        if (!prefs.getBoolean("active", false)) {
            val edit = prefs.edit().putBoolean("active", true).putInt("previous", notifications.currentInterruptionFilter)
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.P) {
                val p = notifications.notificationPolicy
                edit.putBoolean("hasPolicy", true)
                    .putInt("categories", p.priorityCategories)
                    .putInt("callSenders", p.priorityCallSenders)
                    .putInt("messageSenders", p.priorityMessageSenders)
                    .putInt("suppressed", p.suppressedVisualEffects)
                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) edit.putInt("conversationSenders", p.priorityConversationSenders)
            }
            edit.apply()
        }
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.P) {
            // Silenced notifications still "peek" as banners unless this is set (it was the case on
            // the test phone). Hide banners, full-screen call pop-ups, status bar icons, dots and lights.
            val hidden = NotificationManager.Policy.SUPPRESSED_EFFECT_PEEK or
                NotificationManager.Policy.SUPPRESSED_EFFECT_FULL_SCREEN_INTENT or
                NotificationManager.Policy.SUPPRESSED_EFFECT_STATUS_BAR or
                NotificationManager.Policy.SUPPRESSED_EFFECT_BADGE or
                NotificationManager.Policy.SUPPRESSED_EFFECT_AMBIENT or
                NotificationManager.Policy.SUPPRESSED_EFFECT_LIGHTS
            val alarmsOnly = NotificationManager.Policy.PRIORITY_CATEGORY_ALARMS
            notifications.notificationPolicy = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) {
                NotificationManager.Policy(alarmsOnly, 0, 0, hidden, NotificationManager.Policy.CONVERSATION_SENDERS_NONE)
            } else {
                NotificationManager.Policy(alarmsOnly, 0, 0, hidden)
            }
        }
        notifications.setInterruptionFilter(NotificationManager.INTERRUPTION_FILTER_ALARMS)
        return true
    }

    /** Puts back the student's own mode and settings. Safe to call when nothing is active. */
    private fun stopFocus() {
        if (!prefs.getBoolean("active", false)) return
        if (hasAccess()) {
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.P && prefs.getBoolean("hasPolicy", false)) {
                val categories = prefs.getInt("categories", 0)
                val calls = prefs.getInt("callSenders", 0)
                val messages = prefs.getInt("messageSenders", 0)
                val suppressed = prefs.getInt("suppressed", 0)
                notifications.notificationPolicy = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) {
                    NotificationManager.Policy(
                        categories, calls, messages, suppressed,
                        prefs.getInt("conversationSenders", NotificationManager.Policy.CONVERSATION_SENDERS_NONE),
                    )
                } else {
                    NotificationManager.Policy(categories, calls, messages, suppressed)
                }
            }
            val previous = prefs.getInt("previous", NotificationManager.INTERRUPTION_FILTER_ALL)
            notifications.setInterruptionFilter(
                if (previous == NotificationManager.INTERRUPTION_FILTER_UNKNOWN) NotificationManager.INTERRUPTION_FILTER_ALL else previous
            )
        }
        prefs.edit().clear().apply()
    }
}
