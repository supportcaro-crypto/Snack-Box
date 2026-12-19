package app.supportcaro.wassel

import android.app.NotificationChannel
import android.app.NotificationManager
import android.content.Intent
import android.provider.Settings
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        getSystemService(NotificationManager::class.java).createNotificationChannels(
            listOf(
                NotificationChannel("wassel_orders", "الطلبات", NotificationManager.IMPORTANCE_HIGH),
                NotificationChannel("wassel_support", "الدعم", NotificationManager.IMPORTANCE_DEFAULT),
            ),
        )
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "wassel/notifications")
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "openSettings" -> {
                        val intent = Intent(Settings.ACTION_APP_NOTIFICATION_SETTINGS)
                            .putExtra(Settings.EXTRA_APP_PACKAGE, packageName)
                        startActivity(intent)
                        result.success(null)
                    }
                    else -> result.notImplemented()
                }
            }
    }
}
