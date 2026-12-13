package com.example.safar_ai

import android.content.ActivityNotFoundException
import android.content.ContentValues
import android.content.Intent
import android.graphics.Canvas
import android.graphics.Color
import android.graphics.Paint
import android.graphics.Typeface
import android.graphics.pdf.PdfDocument
import android.graphics.BitmapFactory
import android.net.Uri
import android.os.Build
import android.os.Environment
import android.provider.MediaStore
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.File

class MainActivity : FlutterActivity() {
    private var pendingRoomPhoto: MethodChannel.Result? = null
    private val roomPhotoRequest = 401

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "safar/onboarding")
            .setMethodCallHandler { call, result ->
                val preferences = getSharedPreferences("safar_onboarding", MODE_PRIVATE)
                when (call.method) {
                    "isComplete" -> result.success(preferences.getBoolean("intro_complete", false))
                    "complete" -> {
                        preferences.edit().putBoolean("intro_complete", true).apply()
                        result.success(null)
                    }
                    else -> result.notImplemented()
                }
            }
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
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "safar/rental_slip")
            .setMethodCallHandler { call, result ->
                if (call.method != "downloadPdf") {
                    result.notImplemented()
                    return@setMethodCallHandler
                }
                val details = call.arguments as? Map<*, *>
                if (details == null) {
                    result.error("invalid_data", "Booking details are missing.", null)
                    return@setMethodCallHandler
                }
                Thread {
                    try {
                        val name = saveRentalSlip(details)
                        runOnUiThread { result.success(name) }
                    } catch (exception: Exception) {
                        runOnUiThread {
                            result.error("pdf_error", exception.message ?: "The PDF could not be saved.", null)
                        }
                    }
                }.start()
            }
    }

    private fun saveRentalSlip(details: Map<*, *>): String {
        fun value(key: String, fallback: String = "—") = details[key]?.toString()?.takeIf { it.isNotBlank() } ?: fallback
        fun money(key: String) = "Rs ${details[key]?.toString()?.toLongOrNull()?.let { String.format("%,d", it) } ?: "0"}"

        val document = PdfDocument()
        val pageInfo = PdfDocument.PageInfo.Builder(595, 842, 1).create()
        val page = document.startPage(pageInfo)
        val canvas = page.canvas
        canvas.drawColor(Color.rgb(247, 250, 250))
        val ink = Color.rgb(24, 45, 54)
        val muted = Color.rgb(103, 121, 128)
        val teal = Color.rgb(0, 125, 121)
        val paint = Paint(Paint.ANTI_ALIAS_FLAG)

        fun text(value: String, x: Float, y: Float, size: Float = 12f, color: Int = ink, bold: Boolean = false) {
            paint.color = color
            paint.textSize = size
            paint.typeface = if (bold) Typeface.create("sans-serif", Typeface.BOLD) else Typeface.create("sans-serif", Typeface.NORMAL)
            canvas.drawText(value.take(82), x, y, paint)
        }
        fun section(title: String, y: Float, height: Float): Float {
            paint.color = Color.WHITE
            canvas.drawRoundRect(34f, y - 22f, 561f, y + height, 14f, 14f, paint)
            text(title, 54f, y + 4f, 15f, teal, true)
            return y + 32f
        }
        fun row(label: String, value: String, y: Float, bold: Boolean = false): Float {
            text(label, 54f, y, 10.5f, muted)
            text(value, 260f, y, 11f, if (bold) teal else ink, bold)
            return y + 24f
        }

        paint.color = teal
        canvas.drawRoundRect(24f, 24f, 571f, 190f, 22f, 22f, paint)
        text(value("company", "Safar Rental"), 48f, 60f, 20f, Color.WHITE, true)
        text("WALK-IN RENTAL  •  BOOKING SLIP", 48f, 91f, 10f, Color.rgb(205, 239, 235), true)
        text("Booking ${value("bookingId")}", 48f, 125f, 17f, Color.WHITE, true)
        text("Contact  ${value("companyPhone")}", 48f, 155f, 11f, Color.WHITE)

        var y = section("CUSTOMER", 178f, 72f)
        y = row("Customer name", value("customer"), y)
        y = row("Contact number", value("phone"), y)

        y = section("VEHICLE", 286f, 126f)
        y = row("Vehicle", value("vehicle"), y)
        y = row("Make / model", "${value("make")} ${value("model")}", y)
        y = row("Registration", value("registration"), y)
        y = row("Drive option", if (value("withDriver", "false") == "true") "With driver" else "Self drive", y)

        y = section("HANDOVER & RETURN", 462f, 126f)
        y = row("Handover", value("pickupDate"), y)
        y = row("Pickup point", value("pickup"), y)
        y = row("Return", value("returnDate"), y)
        y = row("Return point", value("dropoff"), y)

        y = section("PAYMENT SUMMARY", 638f, 126f)
        y = row("Rent per day", money("dailyRate"), y)
        y = row("Rental (${value("days")} days)", money("rentalTotal"), y)
        y = row("Security deposit", money("deposit"), y)
        y = row("Grand total", money("grandTotal"), y, true)
        text("Payment: ${value("paymentMethod")}  •  Advance received", 54f, 817f, 9f, muted)
        document.finishPage(page)

        val bookingTag = value("bookingId", "booking").replace(Regex("[^A-Za-z0-9_-]"), "")
        val displayName = "Safar_Rental_Slip_$bookingTag.pdf"
        try {
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
                val contentValues = ContentValues().apply {
                    put(MediaStore.MediaColumns.DISPLAY_NAME, displayName)
                    put(MediaStore.MediaColumns.MIME_TYPE, "application/pdf")
                    put(MediaStore.MediaColumns.RELATIVE_PATH, "${Environment.DIRECTORY_DOWNLOADS}/Safar")
                }
                val uri = contentResolver.insert(MediaStore.Downloads.EXTERNAL_CONTENT_URI, contentValues)
                    ?: error("Could not create a file in Downloads.")
                contentResolver.openOutputStream(uri)?.use { document.writeTo(it) }
                    ?: error("Could not write the PDF file.")
                return displayName
            }
            val folder = File(getExternalFilesDir(Environment.DIRECTORY_DOWNLOADS), "Safar").apply { mkdirs() }
            File(folder, displayName).outputStream().use { document.writeTo(it) }
            return "${folder.absolutePath}/$displayName"
        } finally {
            document.close()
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
                val uploadDirectory = File(filesDir, "safar_uploads").apply { mkdirs() }
                val target = File.createTempFile("safar-photo-", ".img", uploadDirectory)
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
