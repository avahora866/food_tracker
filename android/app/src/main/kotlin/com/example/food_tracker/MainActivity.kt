package com.example.food_tracker

import android.app.KeyguardManager
import android.app.NotificationManager
import android.content.Intent
import android.os.Build
import android.os.Bundle
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    /**
     * Whether the phone was locked when the latest intent arrived. Android uses
     * the same intent when a reminder is tapped and when it opens one by itself
     * behind the lock screen; this tells them apart.
     */
    private var openedWhileLocked = false

    override fun onCreate(savedInstanceState: Bundle?) {
        openedWhileLocked = isLocked()
        super.onCreate(savedInstanceState)
    }

    override fun onNewIntent(intent: Intent) {
        openedWhileLocked = isLocked()
        super.onNewIntent(intent)
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "food_tracker/screen")
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "openedWhileLocked" -> result.success(openedWhileLocked)
                    "canUseFullScreenIntent" -> result.success(canUseFullScreenIntent())
                    "moveToBack" -> result.success(moveTaskToBack(true))
                    else -> result.notImplemented()
                }
            }
    }

    private fun isLocked() = getSystemService(KeyguardManager::class.java).isKeyguardLocked

    private fun canUseFullScreenIntent() =
        Build.VERSION.SDK_INT < Build.VERSION_CODES.UPSIDE_DOWN_CAKE ||
            getSystemService(NotificationManager::class.java).canUseFullScreenIntent()
}
