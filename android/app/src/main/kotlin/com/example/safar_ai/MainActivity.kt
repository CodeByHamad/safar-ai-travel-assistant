package com.example.safar_ai

import android.content.ActivityNotFoundException
import android.content.ContentValues
import android.content.Intent
import android.graphics.Canvas
import android.graphics.Color
import android.graphics.Paint
import android.graphics.RectF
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
                if (call.method == "contactProvider") {
                    val details = call.arguments as? Map<*, *>
                    val phone = details?.get("phone") as? String ?: ""
                    val action = details?.get("action") as? String
                    if (!Regex("^\\+[1-9]\\d{7,14}$").matches(phone) || action !in listOf("call", "whatsapp")) {
                        result.error("invalid_phone", "A valid provider phone number is required", null)
                        return@setMethodCallHandler
                    }
                    try {
                        if (action == "call") {
                            startActivity(Intent(Intent.ACTION_DIAL, Uri.fromParts("tel", phone, null)))
                        } else {
                            val digits = phone.removePrefix("+")
                            val message = details?.get("message") as? String ?: "Hello!"
                            val link = Uri.parse("https://wa.me/" + digits).buildUpon().appendQueryParameter("text", message).build()
                            startActivity(Intent(Intent.ACTION_VIEW, link))
                        }
                        result.success(null)
                    } catch (_: ActivityNotFoundException) {
                        result.error("unavailable", "No compatible contact app is installed", null)
                    }
                    return@setMethodCallHandler
                }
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
                if (call.method !in listOf("downloadPdf", "downloadAgencyPdf", "downloadGuestHousePdf", "downloadTravelerPdf")) {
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
                        val name = when (call.method) {
                            "downloadTravelerPdf" -> saveTravelerSlip(details)
                            "downloadAgencyPdf" -> saveAgencySlip(details)
                            "downloadGuestHousePdf" -> saveGuestHouseSlip(details)
                            else -> saveRentalSlip(details)
                        }
                        runOnUiThread { result.success(name) }
                    } catch (exception: Exception) {
                        runOnUiThread {
                            result.error("pdf_error", exception.message ?: "The PDF could not be saved.", null)
                        }
                    }
                }.start()
            }
    }

    private fun saveTravelerSlip(details: Map<*, *>): String {
        val rows = details["rows"] as? List<*> ?: error("Receipt details are missing.")
        val bytes = details["qrPng"] as? ByteArray ?: error("Booking QR is missing.")
        val qr = BitmapFactory.decodeByteArray(bytes, 0, bytes.size)
            ?: error("Booking QR could not be decoded.")
        val document = PdfDocument()
        val ink = Color.rgb(24, 45, 54)
        val teal = Color.rgb(0, 125, 121)
        val paint = android.text.TextPaint(Paint.ANTI_ALIAS_FLAG)
        var pageNumber = 1
        var page = document.startPage(PdfDocument.PageInfo.Builder(595, 842, pageNumber).create())
        var y = 0f
        fun drawText(value: String, top: Float, size: Float, color: Int, bold: Boolean): Float {
            paint.textSize = size
            paint.color = color
            paint.typeface = Typeface.create("sans-serif", if (bold) Typeface.BOLD else Typeface.NORMAL)
            val layout = android.text.StaticLayout.Builder.obtain(value, 0, value.length, paint, 499)
                .setIncludePad(false).build()
            page.canvas.save()
            page.canvas.translate(48f, top)
            layout.draw(page.canvas)
            page.canvas.restore()
            return layout.height.toFloat()
        }
        fun header() {
            page.canvas.drawColor(Color.WHITE)
            y = 35f
            y += drawText("Safar • Booking Slip", y, 22f, teal, true) + 10f
            y += drawText(details["bookingId"]?.toString().orEmpty(), y, 11f, ink, false) + 16f
        }
        fun nextPage() {
            document.finishPage(page)
            pageNumber += 1
            page = document.startPage(PdfDocument.PageInfo.Builder(595, 842, pageNumber).create())
            header()
        }
        try {
            header()
            page.canvas.drawBitmap(qr, null, RectF(225f, y, 370f, y + 145f), Paint(Paint.FILTER_BITMAP_FLAG))
            y += 165f
            for (entry in rows) {
                val row = entry as? Map<*, *> ?: continue
                // Wrap complete values across pages instead of truncating guest notes.
                val label = row["label"]?.toString().orEmpty()
                val value = row["value"]?.toString().orEmpty()
                paint.textSize = 11f
                paint.typeface = Typeface.create("sans-serif", Typeface.NORMAL)
                val wrapped = android.text.StaticLayout.Builder.obtain(value, 0, value.length, paint, 499)
                    .setIncludePad(false).build()
                val lines = (0 until wrapped.lineCount).map { line ->
                    value.substring(wrapped.getLineStart(line), wrapped.getLineEnd(line)).trimEnd()
                }
                if (y > 750f) nextPage()
                y += drawText(label, y, 10f, teal, true) + 5f
                for (line in lines) {
                    if (y > 780f) nextPage()
                    y += drawText(line, y, 11f, ink, false) + 3f
                }
                y += 10f
            }
            document.finishPage(page)
            val tag = details["bookingId"]?.toString().orEmpty().replace(Regex("[^A-Za-z0-9_-]"), "")
            val name = "Safar_Booking_$tag.pdf"
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
                val values = ContentValues().apply {
                    put(MediaStore.MediaColumns.DISPLAY_NAME, name)
                    put(MediaStore.MediaColumns.MIME_TYPE, "application/pdf")
                    put(MediaStore.MediaColumns.RELATIVE_PATH, "${Environment.DIRECTORY_DOWNLOADS}/Safar")
                    put(MediaStore.MediaColumns.IS_PENDING, 1)
                }
                val uri = contentResolver.insert(MediaStore.Downloads.EXTERNAL_CONTENT_URI, values)
                    ?: error("Could not create receipt file.")
                try {
                    contentResolver.openOutputStream(uri)?.use { document.writeTo(it) }
                        ?: error("Could not save receipt.")
                    contentResolver.update(uri, ContentValues().apply {
                        put(MediaStore.MediaColumns.IS_PENDING, 0)
                    }, null, null)
                } catch (error: Exception) {
                    contentResolver.delete(uri, null, null)
                    throw error
                }
                return name
            }
            val directory = File(getExternalFilesDir(Environment.DIRECTORY_DOWNLOADS), "Safar").apply { mkdirs() }
            val target = File(directory, name)
            target.outputStream().use { document.writeTo(it) }
            return target.absolutePath
        } finally {
            qr.recycle()
            document.close()
        }
    }

    private fun saveGuestHouseSlip(details: Map<*, *>): String {
        fun value(key: String, fallback: String = "—") = details[key]?.toString()?.takeIf { it.isNotBlank() } ?: fallback
        fun amount(key: String) = details[key]?.toString()?.toLongOrNull() ?: 0L
        fun money(value: Long) = "PKR ${String.format("%,d", value)}"

        val document = PdfDocument()
        val page = document.startPage(PdfDocument.PageInfo.Builder(595, 842, 1).create())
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
            canvas.drawText(value.take(78), x, y, paint)
        }
        fun row(label: String, content: String, y: Float, bold: Boolean = false) {
            text(label, 48f, y, 10.5f, muted)
            text(content, 230f, y, 11f, if (bold) teal else ink, bold)
        }

        paint.color = teal
        canvas.drawRoundRect(24f, 24f, 571f, 174f, 22f, 22f, paint)
        text(value("property", "Safar Guest House"), 48f, 60f, 20f, Color.WHITE, true)
        text("WALK-IN GUEST  •  BOOKING RECEIPT", 48f, 90f, 10f, Color.rgb(205, 239, 235), true)
        text("Booking ${value("bookingId")}", 48f, 124f, 16f, Color.WHITE, true)
        text("Contact  ${value("phone")}", 48f, 151f, 11f, Color.WHITE)

        text("GUEST DETAILS", 42f, 214f, 14f, teal, true)
        row("Guest name", value("guest"), 240f)
        row("Contact number", value("guestPhone"), 264f)
        text("ROOM & STAY", 42f, 310f, 14f, teal, true)
        row("Room type", value("room"), 336f)
        row("Room number(s)", value("roomNumbers"), 360f)
        row("Check-in", value("checkIn"), 384f)
        row("Check-out", value("checkOut"), 408f)
        row("Guests / rooms", "${value("guests")} guests / ${value("rooms")} room(s)", 432f)
        row("Nights", value("nights"), 456f)
        text("PAYMENT SUMMARY", 42f, 506f, 14f, teal, true)
        row("Payment method", value("payment"), 532f)
        row("Total paid", money(amount("total")), 558f, true)
        text("Scan to verify this reservation", 48f, 742f, 10f, muted, true)
        text(value("bookingId"), 48f, 762f, 10f, teal, true)
        (details["qrPng"] as? ByteArray)?.let { bytes ->
            val qr = BitmapFactory.decodeByteArray(bytes, 0, bytes.size)
                ?: error("The booking QR image could not be decoded.")
            canvas.drawBitmap(qr, null, RectF(410f, 646f, 536f, 772f), Paint(Paint.ANTI_ALIAS_FLAG or Paint.FILTER_BITMAP_FLAG))
            qr.recycle()
        }
        document.finishPage(page)

        val bookingTag = value("bookingId", "booking").replace(Regex("[^A-Za-z0-9_-]"), "")
        val displayName = "Safar_Guest_House_Receipt_$bookingTag.pdf"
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
                    ?: error("Could not write the PDF receipt.")
                return displayName
            }
            val folder = File(getExternalFilesDir(Environment.DIRECTORY_DOWNLOADS), "Safar").apply { mkdirs() }
            File(folder, displayName).outputStream().use { document.writeTo(it) }
            return "${folder.absolutePath}/$displayName"
        } finally {
            document.close()
        }
    }

    private fun saveAgencySlip(details: Map<*, *>): String {
        fun value(key: String, fallback: String = "—") = details[key]?.toString()?.takeIf { it.isNotBlank() } ?: fallback
        fun amount(key: String) = details[key]?.toString()?.toLongOrNull() ?: 0L
        fun money(value: Long) = "Rs ${String.format("%,d", value)}"

        val document = PdfDocument()
        val pageInfo = PdfDocument.PageInfo.Builder(595, 842, 1).create()
        val page = document.startPage(pageInfo)
        val canvas = page.canvas
        canvas.drawColor(Color.rgb(247, 250, 250))
        val ink = Color.rgb(24, 45, 54)
        val muted = Color.rgb(103, 121, 128)
        val teal = Color.rgb(0, 125, 121)
        val paint = Paint(Paint.ANTI_ALIAS_FLAG)

        fun drawText(content: String, x: Float, y: Float, size: Float = 12f, color: Int = ink, bold: Boolean = false) {
            paint.color = color
            paint.textSize = size
            paint.typeface = if (bold) Typeface.create("sans-serif", Typeface.BOLD) else Typeface.create("sans-serif", Typeface.NORMAL)
            canvas.drawText(content.take(82), x, y, paint)
        }
        fun section(title: String, y: Float, height: Float): Float {
            paint.color = Color.WHITE
            canvas.drawRoundRect(34f, y - 22f, 561f, y + height, 14f, 14f, paint)
            drawText(title, 54f, y + 4f, 15f, teal, true)
            return y + 32f
        }
        fun row(label: String, content: String, y: Float, bold: Boolean = false): Float {
            drawText(label, 54f, y, 10.5f, muted)
            drawText(content, 260f, y, 11f, if (bold) teal else ink, bold)
            return y + 23f
        }

        paint.color = teal
        canvas.drawRoundRect(24f, 24f, 571f, 190f, 22f, 22f, paint)
        drawText(value("agency", "Safar Travel Agency"), 48f, 60f, 20f, Color.WHITE, true)
        drawText("WALK-IN TRIP BOOKING  •  RECEIPT", 48f, 91f, 10f, Color.rgb(205, 239, 235), true)
        drawText("Booking ${value("bookingId")}", 48f, 125f, 17f, Color.WHITE, true)
        drawText("Contact  ${value("agencyPhone")}", 48f, 155f, 11f, Color.WHITE)

        var y = section("TRAVELER", 178f, 94f)
        y = row("Customer name", value("customer"), y)
        y = row("Contact number", value("phone"), y)
        y = row("Email", value("email"), y)
        y = row("Travelers", value("travelers"), y)

        y = section("TRIP DETAILS", 330f, 118f)
        y = row("Package", value("package"), y)
        y = row("Destination", value("destination"), y)
        y = row("Departure", value("departure"), y)
        y = row("Return", value("returnDate"), y)

        y = section("PAYMENT SUMMARY", 500f, 142f)
        y = row("Price per traveler", money(amount("unitPrice")), y)
        y = row("Subtotal", money(amount("subtotal")), y)
        if (amount("discount") > 0) y = row("Deal savings", "- ${money(amount("discount"))}", y)
        y = row("Grand total", money(amount("total")), y, true)
        y = row("Payment method", value("paymentMethod"), y)
        y = row("Payment status", value("paymentStatus"), y)
        if (value("paymentReference", "").isNotEmpty()) y = row("Transfer reference", value("paymentReference"), y)
        value("deal", "").takeIf { it.isNotEmpty() }?.let { row("Deal applied", it, y) }
        drawText("Scan to verify this booking", 54f, 770f, 10f, muted, true)
        drawText(value("bookingId"), 54f, 789f, 10f, teal, true)
        (details["qrPng"] as? ByteArray)?.let { bytes ->
            val qr = BitmapFactory.decodeByteArray(bytes, 0, bytes.size)
            if (qr != null) {
                canvas.drawBitmap(
                    qr,
                    null,
                    RectF(430f, 708f, 536f, 814f),
                    Paint(Paint.ANTI_ALIAS_FLAG or Paint.FILTER_BITMAP_FLAG),
                )
            }
        }
        document.finishPage(page)

        val bookingTag = value("bookingId", "booking").replace(Regex("[^A-Za-z0-9_-]"), "")
        val displayName = "Safar_Travel_Booking_$bookingTag.pdf"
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
        (details["qrPng"] as? ByteArray)?.let { bytes ->
            val qr = BitmapFactory.decodeByteArray(bytes, 0, bytes.size)
                ?: error("The booking QR image could not be decoded.")
            paint.color = Color.WHITE
            canvas.drawRoundRect(448f, 38f, 552f, 142f, 8f, 8f, paint)
            canvas.drawBitmap(qr, null, RectF(452f, 42f, 548f, 138f), paint)
            qr.recycle()
        }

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
                            check(total <= 9 * 1024 * 1024) { "Choose a photo smaller than 9 MB." }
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
