package com.example.chatapp1

import android.app.NotificationChannel
import android.app.NotificationManager
import android.media.AudioAttributes
import android.net.Uri
import android.os.Build
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine

class MainActivity : FlutterActivity() {
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        createIncomingCallChannel()
    }

    private fun createIncomingCallChannel() {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            val manager =
                getSystemService(NotificationManager::class.java)
            val channel = NotificationChannel(
                "fcm_default_channel",
                "Incoming calls",
                NotificationManager.IMPORTANCE_HIGH,
            )
            channel.description = "Incoming voice and video call notifications"
            channel.enableVibration(true)
            manager.createNotificationChannel(channel)

            val incomingCallChannel = NotificationChannel(
                "incoming_calls",
                "Incoming calls",
                NotificationManager.IMPORTANCE_HIGH,
            )
            incomingCallChannel.description = "Incoming voice and video calls"
            incomingCallChannel.enableVibration(true)
            incomingCallChannel.setSound(
                Uri.parse("android.resource://$packageName/${R.raw.incoming_call}"),
                AudioAttributes.Builder()
                    .setUsage(AudioAttributes.USAGE_NOTIFICATION_RINGTONE)
                    .setContentType(AudioAttributes.CONTENT_TYPE_SONIFICATION)
                    .build(),
            )
            manager.createNotificationChannel(incomingCallChannel)
        }
    }
}
