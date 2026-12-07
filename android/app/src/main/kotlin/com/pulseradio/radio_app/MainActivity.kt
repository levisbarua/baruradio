package com.pulseradio.radio_app

import android.app.AlarmManager
import android.app.PendingIntent
import android.content.ContentValues
import android.content.Context
import android.content.Intent
import android.net.ConnectivityManager
import android.net.Network
import android.net.NetworkCapabilities
import android.net.NetworkRequest
import android.net.Uri
import android.os.Build
import android.os.Bundle
import android.os.Environment
import android.provider.MediaStore
import android.provider.Settings
import androidx.core.content.FileProvider
import androidx.core.content.pm.PackageInfoCompat
import com.ryanheise.audioservice.AudioServiceActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.File
import java.io.FileInputStream

class MainActivity : AudioServiceActivity() {
    private val channelName = "com.pulseradio.radio_app/alarm"
    private val updaterChannelName = "com.pulseradio.radio_app/updater"
    private val networkChannelName = "com.pulseradio.radio_app/network"
    private val storageChannelName = "com.pulseradio.radio_app/storage"
    private var methodChannel: MethodChannel? = null
    private var updaterChannel: MethodChannel? = null
    private var networkChannel: MethodChannel? = null
    private var storageChannel: MethodChannel? = null
    private var connectivityManager: ConnectivityManager? = null
    private var networkCallback: ConnectivityManager.NetworkCallback? = null
    private var pendingAlarmStationId: String? = null

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        handleAlarmIntent(intent, notifyFlutter = false)
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        setIntent(intent)
        handleAlarmIntent(intent, notifyFlutter = true)
    }

    private fun handleAlarmIntent(intent: Intent?, notifyFlutter: Boolean) {
        val sid = intent?.getStringExtra("alarm_station_id")
        if (!sid.isNullOrEmpty()) {
            intent.removeExtra("alarm_station_id")
            if (notifyFlutter && methodChannel != null) {
                methodChannel?.invokeMethod("onAlarmTriggered", sid)
            } else {
                pendingAlarmStationId = sid
            }
        }
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        methodChannel = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, channelName)
        methodChannel?.setMethodCallHandler { call, result ->
            when (call.method) {
                "scheduleAlarm" -> {
                    val epochMs = (call.argument<Number>("epochMs"))?.toLong() ?: 0L
                    val stationId = call.argument<String>("stationId") ?: "ke-classic-105"
                    scheduleNativeAlarm(epochMs, stationId)
                    result.success(true)
                }
                "cancelAlarm" -> {
                    cancelNativeAlarm()
                    result.success(true)
                }
                "consumePendingAlarmStationId" -> {
                    val sid = pendingAlarmStationId
                    pendingAlarmStationId = null
                    result.success(sid)
                }
                else -> result.notImplemented()
            }
        }

        updaterChannel = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, updaterChannelName)
        updaterChannel?.setMethodCallHandler { call, result ->
            when (call.method) {
                "getAppVersion" -> {
                    try {
                        val pInfo = packageManager.getPackageInfo(packageName, 0)
                        val versionCode = PackageInfoCompat.getLongVersionCode(pInfo)
                        val versionName = pInfo.versionName ?: "1.0.0"
                        result.success(
                            mapOf(
                                "versionName" to versionName,
                                "versionCode" to versionCode.toInt()
                            )
                        )
                    } catch (e: Exception) {
                        result.error("VERSION_ERROR", e.message, null)
                    }
                }
                "getUpdatesDir" -> {
                    val dir = File(cacheDir, "updates")
                    if (!dir.exists()) dir.mkdirs()
                    result.success(dir.absolutePath)
                }
                "canRequestPackageInstalls" -> {
                    val allowed = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                        packageManager.canRequestPackageInstalls()
                    } else {
                        true
                    }
                    result.success(allowed)
                }
                "openInstallUnknownAppsSettings" -> {
                    if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                        val intent = Intent(
                            Settings.ACTION_MANAGE_UNKNOWN_APP_SOURCES,
                            Uri.parse("package:$packageName")
                        ).apply {
                            addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                        }
                        startActivity(intent)
                    }
                    result.success(true)
                }
                "installApk" -> {
                    val filePath = call.argument<String>("filePath")
                    if (filePath.isNullOrEmpty()) {
                        result.error("INVALID_PATH", "APK path is empty", null)
                        return@setMethodCallHandler
                    }
                    val file = File(filePath)
                    if (!file.exists()) {
                        result.error("FILE_MISSING", "Downloaded APK file not found", null)
                        return@setMethodCallHandler
                    }
                    try {
                        val apkUri = FileProvider.getUriForFile(
                            this,
                            "$packageName.fileprovider",
                            file
                        )
                        val installIntent = Intent(Intent.ACTION_VIEW).apply {
                            setDataAndType(apkUri, "application/vnd.android.package-archive")
                            addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
                            addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                        }
                        startActivity(installIntent)
                        result.success(true)
                    } catch (e: Exception) {
                        result.error("INSTALL_ERROR", e.message, null)
                    }
                }
                else -> result.notImplemented()
            }
        }

        networkChannel = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, networkChannelName)
        networkChannel?.setMethodCallHandler { call, result ->
            when (call.method) {
                "isNetworkConnected" -> result.success(isCurrentlyOnline())
                else -> result.notImplemented()
            }
        }
        registerNetworkMonitor()

        storageChannel = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, storageChannelName)
        storageChannel?.setMethodCallHandler { call, result ->
            when (call.method) {
                "exportAudioToMusic" -> {
                    val filePath = call.argument<String>("filePath")
                    val displayName = call.argument<String>("displayName")
                    val mimeType = call.argument<String>("mimeType") ?: "audio/mpeg"
                    if (filePath.isNullOrEmpty() || displayName.isNullOrEmpty()) {
                        result.error("INVALID_ARGS", "Missing filePath or displayName", null)
                        return@setMethodCallHandler
                    }
                    val srcFile = File(filePath)
                    if (!srcFile.exists()) {
                        result.error("FILE_MISSING", "Audio file not found", null)
                        return@setMethodCallHandler
                    }
                    Thread {
                        try {
                            val savedLocation = saveAudioToMusicFolder(srcFile, displayName, mimeType)
                            runOnUiThread { result.success(savedLocation) }
                        } catch (e: Exception) {
                            runOnUiThread { result.error("EXPORT_ERROR", e.message, null) }
                        }
                    }.start()
                }
                else -> result.notImplemented()
            }
        }
    }

    private fun saveAudioToMusicFolder(srcFile: File, displayName: String, mimeType: String): String {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
            val resolver = contentResolver
            val values = ContentValues().apply {
                put(MediaStore.MediaColumns.DISPLAY_NAME, displayName)
                put(MediaStore.MediaColumns.MIME_TYPE, mimeType)
                put(MediaStore.MediaColumns.RELATIVE_PATH, "${Environment.DIRECTORY_MUSIC}/Baruradio")
                put(MediaStore.MediaColumns.IS_PENDING, 1)
            }
            val uri = resolver.insert(MediaStore.Audio.Media.EXTERNAL_CONTENT_URI, values)
                ?: throw IllegalStateException("Could not create MediaStore entry")
            try {
                resolver.openOutputStream(uri)?.use { out ->
                    FileInputStream(srcFile).use { input ->
                        input.copyTo(out)
                    }
                } ?: throw IllegalStateException("Could not open MediaStore output stream")
                values.clear()
                values.put(MediaStore.MediaColumns.IS_PENDING, 0)
                resolver.update(uri, values, null, null)
                return "Music/Baruradio/$displayName"
            } catch (e: Exception) {
                resolver.delete(uri, null, null)
                throw e
            }
        }
        val baseDir = getExternalFilesDir(Environment.DIRECTORY_MUSIC) ?: filesDir
        val outDir = File(baseDir, "Baruradio").apply { mkdirs() }
        val dstFile = File(outDir, displayName)
        srcFile.copyTo(dstFile, overwrite = true)
        return dstFile.absolutePath
    }

    override fun onDestroy() {
        unregisterNetworkMonitor()
        super.onDestroy()
    }

    private fun isCurrentlyOnline(): Boolean {
        val cm = getSystemService(Context.CONNECTIVITY_SERVICE) as ConnectivityManager
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
            val active = cm.activeNetwork ?: return false
            val caps = cm.getNetworkCapabilities(active) ?: return false
            return caps.hasCapability(NetworkCapabilities.NET_CAPABILITY_INTERNET)
        }
        @Suppress("DEPRECATION")
        return cm.activeNetworkInfo?.isConnected == true
    }

    private fun registerNetworkMonitor() {
        unregisterNetworkMonitor()
        val cm = getSystemService(Context.CONNECTIVITY_SERVICE) as ConnectivityManager
        connectivityManager = cm
        val callback = object : ConnectivityManager.NetworkCallback() {
            override fun onAvailable(network: Network) {
                runOnUiThread {
                    networkChannel?.invokeMethod("onNetworkRestored", true)
                }
            }

            override fun onCapabilitiesChanged(network: Network, caps: NetworkCapabilities) {
                if (caps.hasCapability(NetworkCapabilities.NET_CAPABILITY_INTERNET) &&
                    (Build.VERSION.SDK_INT < Build.VERSION_CODES.M ||
                        caps.hasCapability(NetworkCapabilities.NET_CAPABILITY_VALIDATED))
                ) {
                    runOnUiThread {
                        networkChannel?.invokeMethod("onNetworkRestored", true)
                    }
                }
            }
        }
        networkCallback = callback
        try {
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.N) {
                cm.registerDefaultNetworkCallback(callback)
            } else {
                val req = NetworkRequest.Builder()
                    .addCapability(NetworkCapabilities.NET_CAPABILITY_INTERNET)
                    .build()
                cm.registerNetworkCallback(req, callback)
            }
        } catch (_: Exception) {
        }
    }

    private fun unregisterNetworkMonitor() {
        val cb = networkCallback ?: return
        try {
            connectivityManager?.unregisterNetworkCallback(cb)
        } catch (_: Exception) {
        }
        networkCallback = null
    }

    private fun scheduleNativeAlarm(epochMs: Long, stationId: String) {
        val alarmManager = getSystemService(Context.ALARM_SERVICE) as AlarmManager
        val intent = Intent(this, AlarmReceiver::class.java).apply {
            putExtra("alarm_station_id", stationId)
        }
        val flags = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        } else {
            PendingIntent.FLAG_UPDATE_CURRENT
        }
        val pendingIntent = PendingIntent.getBroadcast(this, 1001, intent, flags)
        val showIntent = PendingIntent.getActivity(
            this,
            1002,
            Intent(this, MainActivity::class.java),
            flags
        )
        val info = AlarmManager.AlarmClockInfo(epochMs, showIntent)
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S && !alarmManager.canScheduleExactAlarms()) {
            alarmManager.setAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, epochMs, pendingIntent)
        } else {
            alarmManager.setAlarmClock(info, pendingIntent)
        }
    }

    private fun cancelNativeAlarm() {
        val alarmManager = getSystemService(Context.ALARM_SERVICE) as AlarmManager
        val intent = Intent(this, AlarmReceiver::class.java)
        val flags = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        } else {
            PendingIntent.FLAG_UPDATE_CURRENT
        }
        val pendingIntent = PendingIntent.getBroadcast(this, 1001, intent, flags)
        alarmManager.cancel(pendingIntent)
    }
}
