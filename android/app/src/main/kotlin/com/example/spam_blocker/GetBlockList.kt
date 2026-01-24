package com.example.spam_blocker

import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.content.SharedPreferences
import android.util.Log
import androidx.core.content.edit

import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.launch
import okhttp3.MediaType.Companion.toMediaType
import okhttp3.OkHttpClient
import okhttp3.Request
import okhttp3.RequestBody.Companion.toRequestBody
import okhttp3.Response
import org.json.JSONObject

data class FetchResponse(
    val blocked: List<String>,
    val unBlocked: List<String>,
    val codes: List<String>,
    val apps: List<String>
)

class GetBlockList: BroadcastReceiver(){
    private lateinit var prefs: SharedPreferences
    private val client = OkHttpClient()
    private val JSON = "application/json; charset=utf-8".toMediaType()

    override fun onReceive(context: Context?, intent: Intent?) {
        if (intent != null) {
            if (intent.action == Intent.ACTION_BOOT_COMPLETED) {

                Log.d("BootReceiver", "Device booted — running firestore code")
                fetchNumbers(context)
            }
        }
    }

    fun fetchNumbers(context: Context?){
        CoroutineScope(Dispatchers.IO).launch {
            prefs = context!!.getSharedPreferences("FlutterSharedPreferences", Context.MODE_PRIVATE)

            io.flutter.Log.e("fetch", "Change database")
            val token = prefs.getString("flutter.authToken", "") ?: ""
            val time = prefs.getString("last_update_time", "2022-01-01 00:00:00") ?: "2022-01-01 00:00:00"
            Log.e("fetch", token)
            val jsonBody = """ {"token" : "$token", "formTime" : "$time"}"""
            try {
                val req = Request.Builder().url("http://10.196.61.72:3000/mobile/data").post(jsonBody.toRequestBody(JSON)).build()

                client.newCall(req).execute().use { res: Response ->
                    Log.e("fetch", res.code.toString())
                    if(res.code == 200) {
                        val jsonString = res.body!!.string()
                        val jsonObject = JSONObject(jsonString)
                        fun jsonArrayToList(key: String): List<String> {
                            val list = mutableListOf<String>()
                            val jsonArray = jsonObject.optJSONArray(key)
                            if (jsonArray != null) {
                                for (i in 0 until jsonArray.length()) {
                                    list.add(jsonArray.getString(i))
                                }
                            }
                            return list
                        }
                        // 3. Map to your object
                        val data = FetchResponse(
                            blocked = jsonArrayToList("blocked"),
                            unBlocked = jsonArrayToList("unBlocked"),
                            codes = jsonArrayToList("codes"),
                            apps = jsonArrayToList("apps")
                        )
                        Log.e("fetch", "Parsed Data: $data")
                        Utils.updateContacts(context, data.blocked.toSet(), data.unBlocked.toSet(), prefs)

                        val oldNumbers = prefs.getStringSet("blockedNumbersSet", emptySet()) ?: emptySet()
                        val newNumbers = oldNumbers + data.blocked.toSet() - data.unBlocked.toSet()
                        prefs.edit {
                            putStringSet("blockedCodesSet", data.codes.toSet())
                            putStringSet("blockedAppsSet", data.apps.toSet())
                            putStringSet("blockedNumbersSet", newNumbers)
                            putString("last_update_time", Utils.getUpdateTime())
                        }
                        Log.e("fetch","qwertyuio")
                        AppBlocker.checkApps(context)
                    }
                    else if (res.code == 403){
                        // Unauthorized Access, wipe app
                        Utils.nukeApp(context)
                    }
                }
            } catch (e: Exception) {
                Log.e("fetchNums", "error:",e)
            }
        }
    }
}