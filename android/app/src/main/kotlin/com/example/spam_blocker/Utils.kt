package com.example.spam_blocker

import android.Manifest
import android.content.ContentProviderOperation
import android.content.ContentUris
import android.util.Log
import android.content.Context
import android.content.SharedPreferences
import android.content.pm.PackageManager
import android.provider.ContactsContract
import androidx.core.content.ContextCompat
import androidx.core.content.edit
import com.google.firebase.messaging.FirebaseMessaging
import java.time.LocalDateTime
import java.time.format.DateTimeFormatter

object Utils {

    private const val CONTACT_NAME = "BlockedContact"

    fun updateContacts(context: Context, addedNumbers:Set<String>,deletedNumbers:Set<String>, prefs: SharedPreferences){
        val chunkSize = 250
        if(!context.hasContactPermissions()){
            Log.d("Utils", "Cant update contacts, no permissions")
            return
        }
        val contactId = contactExists(context)
        val ops = ArrayList<ContentProviderOperation>()

        if(contactId == null){ //create contact if does not exist
            Log.d("Utils", "Creating contact")
            ops += ContentProviderOperation.newInsert(ContactsContract.RawContacts.CONTENT_URI).withValue(ContactsContract.RawContacts.ACCOUNT_TYPE, null)
                .withValue(ContactsContract.RawContacts.ACCOUNT_NAME, null).build()

            ops += ContentProviderOperation.newInsert(ContactsContract.Data.CONTENT_URI).withValueBackReference(ContactsContract.Data.RAW_CONTACT_ID, 0)
                .withValue(
                    ContactsContract.Data.MIMETYPE,
                    ContactsContract.CommonDataKinds.StructuredName.CONTENT_ITEM_TYPE
                )
                .withValue(ContactsContract.CommonDataKinds.StructuredName.DISPLAY_NAME, CONTACT_NAME).build()

            addedNumbers.forEach { number ->
                ops += ContentProviderOperation.newInsert(ContactsContract.Data.CONTENT_URI).withValueBackReference(ContactsContract.Data.RAW_CONTACT_ID, 0)
                    .withValue(
                        ContactsContract.Data.MIMETYPE,
                        ContactsContract.CommonDataKinds.Phone.CONTENT_ITEM_TYPE
                    )
                    .withValue(ContactsContract.CommonDataKinds.Phone.NUMBER, number)
                    .withValue(
                        ContactsContract.CommonDataKinds.Phone.TYPE,
                        ContactsContract.CommonDataKinds.Phone.TYPE_MOBILE
                    )
                    .build()
            }
        }
        else{
            Log.d("Utils", "modifying contact")

            if(addedNumbers.isNotEmpty() || deletedNumbers.isNotEmpty()){
                deletedNumbers.forEach { number ->
                    ops += ContentProviderOperation.newDelete(ContactsContract.Data.CONTENT_URI)
                        .withSelection("${ContactsContract.Data.RAW_CONTACT_ID} = ? AND " + "${ContactsContract.Data.MIMETYPE} = ? AND " + "${ContactsContract.CommonDataKinds.Phone.NUMBER} = ?",
                            arrayOf(
                                contactId.toString(),
                                ContactsContract.CommonDataKinds.Phone.CONTENT_ITEM_TYPE,
                                number
                            )
                        ).build()
                }
                addedNumbers.forEach { number ->
                    ops += ContentProviderOperation.newInsert(ContactsContract.Data.CONTENT_URI).withValue(ContactsContract.Data.RAW_CONTACT_ID, contactId)

                        .withValue(ContactsContract.Data.MIMETYPE, ContactsContract.CommonDataKinds.Phone.CONTENT_ITEM_TYPE
                        )
                        .withValue(ContactsContract.CommonDataKinds.Phone.NUMBER, number)
                        .withValue(ContactsContract.CommonDataKinds.Phone.TYPE, ContactsContract.CommonDataKinds.Phone.TYPE_MOBILE
                        ).build()
                }

            }
        }
        try {
            for(i in ops.indices step chunkSize){
                val end = (i + chunkSize).coerceAtMost(ops.size)
                val chunk = ops.subList(i, end)
                context.contentResolver.applyBatch(ContactsContract.AUTHORITY, java.util.ArrayList(chunk))
            }
            Log.d("Utils", "changed numbers to “${CONTACT_NAME}”")
        } catch (e: Exception) {
            Log.e("Utils", "Failed to change numbers to $CONTACT_NAME", e)
        }


    }

    fun checkNumber(context: Context, num: String, onResult: (Boolean)->Unit){
        val prefs: SharedPreferences = context.getSharedPreferences("FlutterSharedPreferences", Context.MODE_PRIVATE)
        val isAllowed = prefs.getLong("flutter.userType", 1)
        val numSet = prefs.getStringSet("blockedNumbersSet", emptySet()) ?: emptySet()
        val codeSet = prefs.getStringSet("blockedCodesSet", emptySet()) ?: emptySet()

        Log.d("getNumber", "$numSet")
        Log.d("getNumber", "$codeSet")

        val isBlocked = numSet.contains(num) || codeSet.any{ code -> num.startsWith(code)}

        Log.d("getNumber", "checkNumber: is $num blocked? $isBlocked")
        onResult(isBlocked)
        AppBlocker.checkApps(context)
    }
    fun getUpdateTime(): String {
        val current = LocalDateTime.now()
        val twoMinutesAgo = current.minusMinutes(2)
        val formatter = DateTimeFormatter.ofPattern("yyyy-MM-dd HH:mm:ss")
        return twoMinutesAgo.format(formatter)
    }
    fun subscribe_to_fcm(){
        FirebaseMessaging.getInstance().subscribeToTopic("blockedUpdates").addOnCompleteListener{ task ->
            if(task.isSuccessful){
                Log.d("fcm", "Yaaaaaaaaaaay")
            }
            else{
                Log.d("fcm", "maa ka bhosada aaaaaaag")
            }
        }
    }

    fun nukeApp(context: Context){
        Log.d("Utils", "nuking app")
        val prefs = context.getSharedPreferences("FlutterSharedPreferences", Context.MODE_PRIVATE)
        prefs.edit { putString("flutter.authToken", null)
            putInt("flutter.userType",0)
            putString("flutter.userProfile", null)
            putString("flutter.reportedNumbers", null)
            putStringSet("blockedNumbersSet", emptySet())
            putStringSet("blockedCodesSet", emptySet())
        }
        updateContacts(context,emptySet(), prefs.getStringSet("blockedNumbersSet", emptySet()) ?: emptySet(),prefs)
//        if(context.hasContactPermissions()){
//            val contactId = contactExists(context)
//            Log.d("Utils, contacts: ", contactId.toString())
//            if(contactId != null){
//                val contentResolver = context.contentResolver
//                val contactUri = ContentUris.withAppendedId(ContactsContract.Contacts.CONTENT_URI, contactId)
//                val rowsDeleted = contentResolver.delete(contactUri, null, null)
//
//                if (rowsDeleted > 0) {
//                    println("Successfully deleted contact with ID: $contactId")
//                } else {
//                    println("Failed to delete contact with ID: $contactId (may be read-only or not found)")
//                }
//            }
//        }
    }
    private fun Context.hasContactPermissions(): Boolean {
        val readOk = ContextCompat.checkSelfPermission(
            this, Manifest.permission.READ_CONTACTS
        ) == PackageManager.PERMISSION_GRANTED

        val writeOk = ContextCompat.checkSelfPermission(
            this, Manifest.permission.WRITE_CONTACTS
        ) == PackageManager.PERMISSION_GRANTED

        return readOk && writeOk
    }
    private fun contactExists(context: Context): Long?{
        Log.d("Utils","Checking if contact exists")
        val uri = ContactsContract.Data.CONTENT_URI
        val projection = arrayOf(ContactsContract.Data.RAW_CONTACT_ID)
        val selection = "${ContactsContract.Data.MIMETYPE} = ? AND " + "${ContactsContract.CommonDataKinds.StructuredName.DISPLAY_NAME} = ?"
        val selectionArgs = arrayOf(ContactsContract.CommonDataKinds.StructuredName.CONTENT_ITEM_TYPE, CONTACT_NAME)
        context.contentResolver.query(uri, projection, selection, selectionArgs, null)?.use { cursor ->
            if (cursor.moveToFirst()) {
                // Found at least one matching name
                return cursor.getLong(cursor.getColumnIndexOrThrow(ContactsContract.Data.RAW_CONTACT_ID))
            }
        }
        return null
    }
}