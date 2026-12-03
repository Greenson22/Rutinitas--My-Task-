package com.rikalg22.mytasks

import android.Manifest
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.content.IntentFilter
import android.content.pm.PackageManager
import android.os.Build
import android.os.Bundle
import androidx.core.app.ActivityCompat
import androidx.core.content.ContextCompat
import androidx.core.view.WindowCompat
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    companion object {
        private const val CHANNEL_NAME = "com.rikalg22.mytasks/my_server_foreground"
        private const val NOTIFICATION_PERMISSION_REQUEST_CODE = 8082
    }

    private var methodChannel: MethodChannel? = null

    private val serverStoppedReceiver = object : BroadcastReceiver() {
        override fun onReceive(context: Context?, intent: Intent?) {
            if (intent?.action == MyServerForegroundService.BROADCAST_SERVER_STOPPED) {
                methodChannel?.invokeMethod("onStopServerFromNotification", null)
            }
        }
    }

    override fun onCreate(savedInstanceState: Bundle?) {
        WindowCompat.setDecorFitsSystemWindows(window, false)
        super.onCreate(savedInstanceState)

        val filter = IntentFilter(MyServerForegroundService.BROADCAST_SERVER_STOPPED)
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
            registerReceiver(serverStoppedReceiver, filter, Context.RECEIVER_NOT_EXPORTED)
        } else {
            @Suppress("UnspecifiedRegisterReceiverFlag")
            registerReceiver(serverStoppedReceiver, filter)
        }
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)

        methodChannel = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, CHANNEL_NAME)
        methodChannel?.setMethodCallHandler { call, result ->
            when (call.method) {
                "startForegroundService" -> {
                    val ip = call.argument<String>("ip") ?: "0.0.0.0"
                    val port = call.argument<Int>("port") ?: 8080
                    val hasPassword = call.argument<Boolean>("hasPassword") ?: true

                    requestNotificationPermissionIfNeeded()

                    val serviceIntent = Intent(this, MyServerForegroundService::class.java).apply {
                        action = MyServerForegroundService.ACTION_START
                        putExtra(MyServerForegroundService.EXTRA_IP, ip)
                        putExtra(MyServerForegroundService.EXTRA_PORT, port)
                        putExtra(MyServerForegroundService.EXTRA_HAS_PASSWORD, hasPassword)
                    }
                    ContextCompat.startForegroundService(this, serviceIntent)
                    result.success(true)
                }
                "stopForegroundService" -> {
                    val serviceIntent = Intent(this, MyServerForegroundService::class.java)
                    stopService(serviceIntent)
                    result.success(true)
                }
                else -> result.notImplemented()
            }
        }
    }

    private fun requestNotificationPermissionIfNeeded() {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
            val granted = ContextCompat.checkSelfPermission(
                this,
                Manifest.permission.POST_NOTIFICATIONS
            ) == PackageManager.PERMISSION_GRANTED
            if (!granted) {
                ActivityCompat.requestPermissions(
                    this,
                    arrayOf(Manifest.permission.POST_NOTIFICATIONS),
                    NOTIFICATION_PERMISSION_REQUEST_CODE
                )
            }
        }
    }

    override fun onDestroy() {
        try {
            unregisterReceiver(serverStoppedReceiver)
        } catch (_: Exception) {
        }
        super.onDestroy()
    }
}
