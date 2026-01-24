package com.example.spam_blocker

import android.content.Context
import com.google.firebase.messaging.FirebaseMessagingService
import com.google.firebase.messaging.FirebaseMessaging
import com.google.firebase.messaging.RemoteMessage
import io.flutter.Log

class MyFirebaseMessagingService : FirebaseMessagingService() {
    override fun onMessageReceived(msg: RemoteMessage) {
        Log.d("fcm","triggered")
        GetBlockList().fetchNumbers(this)
    }

    override fun onNewToken(token: String) {
        super.onNewToken(token)
        Log.d("fcm", "token")
        // Re-subscribe on token rotation
        FirebaseMessaging.getInstance().subscribeToTopic("blockedUpdates")
    }
}
