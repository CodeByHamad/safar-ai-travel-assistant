package com.example.safar_ai

import android.content.ActivityNotFoundException
import android.content.Intent
import android.graphics.BitmapFactory
import android.net.Uri
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.File

class MainActivity : FlutterActivity() {
    private var pendingRoomPhoto: MethodChannel.Result? = null
    private val roomPhotoRequest = 401

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "safar/room_photos")
            .setMethodCallHandler { call, result ->
                if (call.method != "pickRoomPhoto") {
                    result.notImplemented()
                } else if (pendingRoomPhoto != null) {
                    result.error("busy", "Close the current photo picker first.", null)
                } else {
                    pendingRoomPhoto = result
                    try {
                        val picker = Intent(Intent.ACTION_OPEN_DOCUMENT).apply {
                            addCategory(Intent.CATEGORY_OPENABLE)
                            type = "image/*"
                        }
                        startActivityForResult(picker, roomPhotoRequest)
                    } catch (_: ActivityNotFoundException) {
                        pendingRoomPhoto = null
                        result.error("unavailable", "The photo picker is unavailable.", null)
                    }
                }
            }
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "safar/maps")
            .setMethodCallHandler { call, result ->
                if (call.method != "openPickupMap") {
                    result.notImplemented()
                    return@setMethodCallHandler
                }
                val query = (call.arguments as? String).orEmpty().ifBlank { "Gilgit, Pakistan" }
                val appLink = Uri.parse("geo:0,0?q=${Uri.encode(query)}")
                val webLink = Uri.parse("https://www.google.com/maps/search/").buildUpon()
                    .appendQueryParameter("api", "1")
                    .appendQueryParameter("query", query)
                    .build()
                try {
                    try {
                        startActivity(Intent(Intent.ACTION_VIEW, appLink).setPackage("com.google.android.apps.maps"))
                    } catch (_: ActivityNotFoundException) {
                        startActivity(Intent(Intent.ACTION_VIEW, webLink))
                    }
                    result.success(null)
                } catch (_: ActivityNotFoundException) {
                    result.error("unavailable", "Google Maps could not be opened", null)
                }
            }
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "safar/contact")
            .setMethodCallHandler { call, result ->
                if (call.method != "openWhatsApp") {
                    result.notImplemented()
                    return@setMethodCallHandler
                }

                val message = call.arguments as? String
                if (message.isNullOrBlank()) {
                    result.error("invalid_message", "A message is required", null)
                    return@setMethodCallHandler
                }

                val appLink = Uri.parse("whatsapp://send").buildUpon()
                    .appendQueryParameter("text", message).build()
                val webLink = Uri.parse("https://wa.me/").buildUpon()
                    .appendQueryParameter("text", message).build()

                try {
                    try {
                        startActivity(Intent(Intent.ACTION_VIEW, appLink))
                    } catch (_: ActivityNotFoundException) {
                        startActivity(Intent(Intent.ACTION_VIEW, webLink))
                    }
                    result.success(null)
                } catch (_: ActivityNotFoundException) {
                    result.error("unavailable", "WhatsApp could not be opened", null)
                }
            }
    }

    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        super.onActivityResult(requestCode, resultCode, data)
        if (requestCode != roomPhotoRequest) return
        val result = pendingRoomPhoto ?: return
        val uri = data?.data
        if (resultCode != RESULT_OK || uri == null) {
            pendingRoomPhoto = null
            result.success(null)
            return
        }
        Thread {
            var photo: File? = null
            try {
                val target = File.createTempFile("safar-room-", ".img", cacheDir)
                photo = target
                val input = contentResolver.openInputStream(uri)
                    ?: error("This file could not be read.")
                input.use { source ->
                    target.outputStream().use { output ->
                        val buffer = ByteArray(8192)
                        var total = 0
                        while (true) {
                            val size = source.read(buffer)
                            if (size < 0) break
                            total += size
                            check(total <= 12 * 1024 * 1024) { "Choose a photo smaller than 12 MB." }
                            output.write(buffer, 0, size)
                        }
                    }
                }
                val bounds = BitmapFactory.Options().apply { inJustDecodeBounds = true }
                BitmapFactory.decodeFile(target.absolutePath, bounds)
                check(bounds.outWidth > 0 && bounds.outHeight > 0) { "Choose a readable image file." }
                runOnUiThread {
                    pendingRoomPhoto = null
                    result.success(target.absolutePath)
                }
            } catch (exception: Exception) {
                photo?.delete()
                runOnUiThread {
                    pendingRoomPhoto = null
                    result.error("photo_error", exception.message ?: "The photo could not be added.", null)
                }
            }
        }.start()
    }
}
