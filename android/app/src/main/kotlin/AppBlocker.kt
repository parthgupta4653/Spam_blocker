package com.example.spam_blocker

import android.content.Context
import android.content.SharedPreferences
import android.content.pm.PackageManager
import android.util.Log
import okhttp3.MediaType.Companion.toMediaType
import okhttp3.Request
import okhttp3.RequestBody.Companion.toRequestBody
import okhttp3.Response
import okhttp3.OkHttpClient


object AppBlocker {
    private lateinit var prefs: SharedPreferences
    private val JSON = "application/json; charset=utf-8".toMediaType()
    private val client = OkHttpClient()
    fun checkApps(context: Context?){
        Log.d("app", "rgrrewg")
        prefs = context!!.getSharedPreferences("FlutterSharedPreferences", Context.MODE_PRIVATE)
        val blockedApps = prefs.getStringSet("blockedAppsSet", emptySet()) ?: emptySet()
        val token = prefs.getString("flutter.authToken", "") ?: ""
        for (app in blockedApps){
            Log.d("app", app)
            if(isAppInstalled(app, context)){
                try {
                    val jsonBody = """ {"token" : "$token", "code" : "$app"}"""
                    val req = Request.Builder().url("http://10.196.61.72:3000/mobile/notify").post(jsonBody.toRequestBody(JSON)).build()

                    client.newCall(req).execute().use { res: Response ->
                        Log.e("apBlock", res.code.toString())
                        if (res.code == 403){
                            // Unauthorized Access, wipe app
                            Utils.nukeApp(context)
                        }
                    }
                } catch (e: Exception) {
                    Log.e("App_banned_send", "error:",e)
                }
            }
        }
    }

    private fun isAppInstalled(packageName: String, context : Context?): Boolean {
        return try {
            if (android.os.Build.VERSION.SDK_INT >= android.os.Build.VERSION_CODES.TIRAMISU) {
                context!!.packageManager.getPackageInfo(
                    packageName,
                    PackageManager.PackageInfoFlags.of(0)
                )
            } else {
                @Suppress("DEPRECATION")
                context!!.packageManager.getPackageInfo(packageName, 0)
            }
            true
        } catch (e: PackageManager.NameNotFoundException) {
            false
        }
    }
}