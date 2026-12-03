package com.rikalg22.mytasks

import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.app.Service
import android.content.Context
import android.content.Intent
import android.content.pm.ServiceInfo
import android.os.Build
import android.os.IBinder
import android.os.PowerManager
import androidx.core.app.NotificationCompat

class MyServerForegroundService : Service() {

    companion object {
        const val CHANNEL_ID = "myserver_foreground_channel"
        const val NOTIFICATION_ID = 8081
        const val ACTION_START = "com.rikalg22.mytasks.ACTION_START_MYSERVER"
        const val ACTION_STOP = "com.rikalg22.mytasks.ACTION_STOP_MYSERVER"
        const val BROADCAST_SERVER_STOPPED = "com.rikalg22.mytasks.MYSERVER_STOPPED_FROM_NOTIFICATION"

        const val EXTRA_IP = "extra_ip"
        const val EXTRA_PORT = "extra_port"
        const val EXTRA_HAS_PASSWORD = "extra_has_password"
    }

    private var wakeLock: PowerManager.WakeLock? = null

    override fun onBind(intent: Intent?): IBinder? = null

    override fun onCreate() {
        super.onCreate()
        createNotificationChannel()
    }

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        if (intent?.action == ACTION_STOP) {
            val stopBroadcast = Intent(BROADCAST_SERVER_STOPPED).apply {
                setPackage(packageName)
            }
            sendBroadcast(stopBroadcast)
            stopForegroundService()
            return START_NOT_STICKY
        }

        val ip = intent?.getStringExtra(EXTRA_IP) ?: "0.0.0.0"
        val port = intent?.getIntExtra(EXTRA_PORT, 8080) ?: 8080
        val hasPassword = intent?.getBooleanExtra(EXTRA_HAS_PASSWORD, true) ?: true

        acquireWakeLock()

        val notification = buildNotification(ip, port, hasPassword)
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
            startForeground(
                NOTIFICATION_ID,
                notification,
                ServiceInfo.FOREGROUND_SERVICE_TYPE_DATA_SYNC
            )
        } else {
            startForeground(NOTIFICATION_ID, notification)
        }

        return START_STICKY
    }

    private fun buildNotification(ip: String, port: Int, hasPassword: Boolean): Notification {
        val openAppIntent = Intent(this, MainActivity::class.java).apply {
            flags = Intent.FLAG_ACTIVITY_SINGLE_TOP or Intent.FLAG_ACTIVITY_CLEAR_TOP
        }
        val openAppPendingIntent = PendingIntent.getActivity(
            this,
            0,
            openAppIntent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        )

        val stopIntent = Intent(this, MyServerForegroundService::class.java).apply {
            action = ACTION_STOP
        }
        val stopPendingIntent = PendingIntent.getService(
            this,
            1,
            stopIntent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        )

        val url = "http://$ip:$port"
        val securityLabel = if (hasPassword) "Dilindungi Password" else "Tanpa Password"
        val detailText = buildString {
            append("Alamat: $url\n")
            append("Port: $port  •  Keamanan: $securityLabel\n")
            append("Status: Aktif & siap menerima koneksi lokal")
        }

        return NotificationCompat.Builder(this, CHANNEL_ID)
            .setSmallIcon(R.mipmap.launcher_icon)
            .setColor(0xFF008080.toInt())
            .setColorized(true)
            .setContentTitle("MyServer Sedang Berjalan")
            .setContentText("$url • Port $port")
            .setSubText("Server Lokal Aktif")
            .setStyle(
                NotificationCompat.BigTextStyle()
                    .setBigContentTitle("MyServer Sedang Berjalan")
                    .bigText(detailText)
            )
            .setOngoing(true)
            .setAutoCancel(false)
            .setOnlyAlertOnce(true)
            .setSilent(true)
            .setCategory(NotificationCompat.CATEGORY_SERVICE)
            .setPriority(NotificationCompat.PRIORITY_LOW)
            .setVisibility(NotificationCompat.VISIBILITY_PUBLIC)
            .setContentIntent(openAppPendingIntent)
            .addAction(
                android.R.drawable.ic_menu_close_clear_cancel,
                "Matikan Server",
                stopPendingIntent
            )
            .build()
    }

    private fun createNotificationChannel() {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            val channel = NotificationChannel(
                CHANNEL_ID,
                "MyServer Background Service",
                NotificationManager.IMPORTANCE_LOW
            ).apply {
                description = "Menampilkan status MyServer yang berjalan di latar belakang"
                setShowBadge(false)
                lockscreenVisibility = Notification.VISIBILITY_PUBLIC
            }
            val manager = getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
            manager.createNotificationChannel(channel)
        }
    }

    private fun acquireWakeLock() {
        if (wakeLock == null) {
            val powerManager = getSystemService(Context.POWER_SERVICE) as PowerManager
            wakeLock = powerManager.newWakeLock(
                PowerManager.PARTIAL_WAKE_LOCK,
                "MyTasks::MyServerWakeLock"
            ).apply {
                setReferenceCounted(false)
                acquire()
            }
        }
    }

    private fun releaseWakeLock() {
        wakeLock?.let {
            if (it.isHeld) {
                it.release()
            }
        }
        wakeLock = null
    }

    private fun stopForegroundService() {
        releaseWakeLock()
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.N) {
            stopForeground(STOP_FOREGROUND_REMOVE)
        } else {
            @Suppress("DEPRECATION")
            stopForeground(true)
        }
        stopSelf()
    }

    override fun onDestroy() {
        releaseWakeLock()
        super.onDestroy()
    }
}
