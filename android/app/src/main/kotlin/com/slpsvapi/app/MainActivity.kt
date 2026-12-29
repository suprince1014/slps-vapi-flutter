package com.slpsvapi.app

import android.app.Activity
import android.content.Intent
import android.graphics.Bitmap
import android.graphics.BitmapFactory
import android.graphics.Matrix
import android.media.ExifInterface
import android.net.Uri
import android.util.Base64
import androidx.core.content.FileProvider
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.ByteArrayOutputStream
import java.io.File
import kotlin.math.max
import kotlin.math.roundToInt

class MainActivity : FlutterActivity() {
    private val emailChannel = "slps.vapi/email"
    private val mediaChannel = "slps.vapi/media"
    private val deepLinkChannelName = "slps.vapi/deeplink"
    private val pickImageRequest = 9402
    private var pendingMediaResult: MethodChannel.Result? = null
    private var deepLinkChannel: MethodChannel? = null
    private var initialDeepLink: String? = null

    override fun onCreate(savedInstanceState: android.os.Bundle?) {
        super.onCreate(savedInstanceState)
        val data = intent?.data?.toString()
        if (!data.isNullOrBlank()) {
            initialDeepLink = data
        }
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        setIntent(intent)
        val data = intent.data?.toString()
        if (!data.isNullOrBlank()) {
            initialDeepLink = data
            deepLinkChannel?.invokeMethod("onDeepLink", data)
        }
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, emailChannel)
            .setMethodCallHandler { call, result ->
                if (call.method == "openGmail") {
                    val email = call.argument<String>("email")?.trim() ?: ""
                    if (email.isEmpty()) {
                        result.success(false)
                        return@setMethodCallHandler
                    }
                    try {
                        val gmailIntent = Intent(Intent.ACTION_SENDTO).apply {
                            data = Uri.parse("mailto:$email")
                            setPackage("com.google.android.gm")
                            addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                        }
                        if (gmailIntent.resolveActivity(packageManager) != null) {
                            startActivity(gmailIntent)
                            result.success(true)
                            return@setMethodCallHandler
                        }

                        val fallbackIntent = Intent(Intent.ACTION_SENDTO).apply {
                            data = Uri.parse("mailto:$email")
                            addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                        }
                        if (fallbackIntent.resolveActivity(packageManager) != null) {
                            startActivity(fallbackIntent)
                            result.success(true)
                            return@setMethodCallHandler
                        }
                        result.success(false)
                    } catch (_: Exception) {
                        result.success(false)
                    }
                } else {
                    result.notImplemented()
                }
            }

        deepLinkChannel = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, deepLinkChannelName).also { ch ->
            ch.setMethodCallHandler { call, result ->
                if (call.method == "getInitialLink") {
                    val link = initialDeepLink
                    initialDeepLink = null
                    result.success(link)
                } else {
                    result.notImplemented()
                }
            }
        }

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, mediaChannel)
            .setMethodCallHandler { call, result ->
                if (call.method == "pickImageBase64") {
                    pendingMediaResult?.success(null)
                    pendingMediaResult = result
                    try {
                        val intent = Intent(Intent.ACTION_GET_CONTENT).apply {
                            type = "image/*"
                            addCategory(Intent.CATEGORY_OPENABLE)
                        }
                        startActivityForResult(
                            Intent.createChooser(intent, "Select Trustee Photo"),
                            pickImageRequest
                        )
                    } catch (e: Exception) {
                        val res = pendingMediaResult
                        pendingMediaResult = null
                        res?.error("PICKER_ERROR", e.localizedMessage, null)
                    }
                } else if (call.method == "shareImageToWhatsApp") {
                    val bytes = call.argument<ByteArray>("bytes")
                    val rawName = call.argument<String>("fileName") ?: "slps_qr_pass"
                    val caption = call.argument<String>("text") ?: ""
                    if (bytes == null || bytes.isEmpty()) {
                        result.success(false)
                        return@setMethodCallHandler
                    }
                    try {
                        val shareDir = File(cacheDir, "qr_shares").apply { mkdirs() }
                        val safeName = rawName.replace(Regex("[^a-zA-Z0-9_-]"), "_")
                            .ifEmpty { "slps_qr_pass" }
                        val outFile = File(shareDir, "$safeName.png")
                        outFile.writeBytes(bytes)

                        val uri = FileProvider.getUriForFile(
                            this,
                            "$packageName.fileprovider",
                            outFile
                        )

                        val shareIntent = Intent(Intent.ACTION_SEND).apply {
                            type = "image/png"
                            putExtra(Intent.EXTRA_STREAM, uri)
                            if (caption.isNotEmpty()) {
                                putExtra(Intent.EXTRA_TEXT, caption)
                            }
                            addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
                        }

                        var launched = false
                        for (pkg in listOf("com.whatsapp", "com.whatsapp.w4b")) {
                            val pkgIntent = Intent(shareIntent).apply { setPackage(pkg) }
                            if (pkgIntent.resolveActivity(packageManager) != null) {
                                startActivity(pkgIntent)
                                launched = true
                                break
                            }
                        }

                        if (!launched && shareIntent.resolveActivity(packageManager) != null) {
                            startActivity(Intent.createChooser(shareIntent, "Share QR Code"))
                            launched = true
                        }
                        result.success(launched)
                    } catch (_: Exception) {
                        result.success(false)
                    }
                } else if (call.method == "shareImage") {
                    val bytes = call.argument<ByteArray>("bytes")
                    val rawName = call.argument<String>("fileName") ?: "slps_share_card"
                    val caption = call.argument<String>("text") ?: ""
                    val target = call.argument<String>("target") ?: "chooser"
                    if (bytes == null || bytes.isEmpty()) {
                        result.success(false)
                        return@setMethodCallHandler
                    }
                    try {
                        val shareDir = File(cacheDir, "qr_shares").apply { mkdirs() }
                        val safeName = rawName.replace(Regex("[^a-zA-Z0-9_-]"), "_")
                            .ifEmpty { "slps_share_card" }
                        val outFile = File(shareDir, "$safeName.png")
                        outFile.writeBytes(bytes)

                        val uri = FileProvider.getUriForFile(
                            this,
                            "$packageName.fileprovider",
                            outFile
                        )

                        val shareIntent = Intent(Intent.ACTION_SEND).apply {
                            type = "image/png"
                            putExtra(Intent.EXTRA_STREAM, uri)
                            if (caption.isNotEmpty()) {
                                putExtra(Intent.EXTRA_TEXT, caption)
                            }
                            addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
                        }

                        var launched = false
                        val preferredPackages = when (target) {
                            "instagram" -> listOf("com.instagram.android")
                            "facebook" -> listOf("com.facebook.katana", "com.facebook.lite")
                            else -> emptyList()
                        }
                        for (pkg in preferredPackages) {
                            val pkgIntent = Intent(shareIntent).apply { setPackage(pkg) }
                            if (pkgIntent.resolveActivity(packageManager) != null) {
                                startActivity(pkgIntent)
                                launched = true
                                break
                            }
                        }

                        if (!launched && shareIntent.resolveActivity(packageManager) != null) {
                            startActivity(Intent.createChooser(shareIntent, "Share Branded Card"))
                            launched = true
                        }
                        result.success(launched)
                    } catch (_: Exception) {
                        result.success(false)
                    }
                } else {
                    result.notImplemented()
                }
            }
    }

    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        super.onActivityResult(requestCode, resultCode, data)
        if (requestCode != pickImageRequest) return

        val pending = pendingMediaResult
        pendingMediaResult = null
        if (pending == null) return

        val uri = data?.data
        if (resultCode != Activity.RESULT_OK || uri == null) {
            pending.success(null)
            return
        }

        Thread {
            try {
                val dataUri = decodeAndCompressImage(uri)
                runOnUiThread {
                    pending.success(dataUri)
                }
            } catch (e: Exception) {
                runOnUiThread {
                    pending.error("DECODE_ERROR", e.localizedMessage, null)
                }
            }
        }.start()
    }

    private fun decodeAndCompressImage(uri: Uri): String? {
        val boundsOpts = BitmapFactory.Options().apply { inJustDecodeBounds = true }
        contentResolver.openInputStream(uri)?.use { stream ->
            BitmapFactory.decodeStream(stream, null, boundsOpts)
        }

        val maxDim = 1280
        var sampleSize = 1
        while ((boundsOpts.outWidth / sampleSize) > maxDim * 2 ||
            (boundsOpts.outHeight / sampleSize) > maxDim * 2
        ) {
            sampleSize *= 2
        }

        val decodeOpts = BitmapFactory.Options().apply { inSampleSize = sampleSize }
        val rawBitmap = contentResolver.openInputStream(uri)?.use { stream ->
            BitmapFactory.decodeStream(stream, null, decodeOpts)
        } ?: return null

        val orientation = try {
            contentResolver.openInputStream(uri)?.use { stream ->
                ExifInterface(stream).getAttributeInt(
                    ExifInterface.TAG_ORIENTATION,
                    ExifInterface.ORIENTATION_NORMAL
                )
            } ?: ExifInterface.ORIENTATION_NORMAL
        } catch (_: Exception) {
            ExifInterface.ORIENTATION_NORMAL
        }

        val orientedBitmap = applyExifOrientation(rawBitmap, orientation)

        val largest = max(orientedBitmap.width, orientedBitmap.height)
        val scaledBitmap = if (largest > maxDim) {
            val scale = maxDim.toFloat() / largest.toFloat()
            val targetW = (orientedBitmap.width * scale).roundToInt().coerceAtLeast(1)
            val targetH = (orientedBitmap.height * scale).roundToInt().coerceAtLeast(1)
            Bitmap.createScaledBitmap(orientedBitmap, targetW, targetH, true).also {
                if (it != orientedBitmap) orientedBitmap.recycle()
            }
        } else {
            orientedBitmap
        }

        val out = ByteArrayOutputStream()
        scaledBitmap.compress(Bitmap.CompressFormat.JPEG, 88, out)
        scaledBitmap.recycle()
        val base64 = Base64.encodeToString(out.toByteArray(), Base64.NO_WRAP)
        return "data:image/jpeg;base64,$base64"
    }

    private fun applyExifOrientation(bitmap: Bitmap, orientation: Int): Bitmap {
        val matrix = Matrix()
        when (orientation) {
            ExifInterface.ORIENTATION_ROTATE_90 -> matrix.postRotate(90f)
            ExifInterface.ORIENTATION_ROTATE_180 -> matrix.postRotate(180f)
            ExifInterface.ORIENTATION_ROTATE_270 -> matrix.postRotate(270f)
            ExifInterface.ORIENTATION_FLIP_HORIZONTAL -> matrix.postScale(-1f, 1f)
            ExifInterface.ORIENTATION_FLIP_VERTICAL -> matrix.postScale(1f, -1f)
            ExifInterface.ORIENTATION_TRANSPOSE -> {
                matrix.postRotate(90f)
                matrix.postScale(-1f, 1f)
            }
            ExifInterface.ORIENTATION_TRANSVERSE -> {
                matrix.postRotate(270f)
                matrix.postScale(-1f, 1f)
            }
            else -> return bitmap
        }
        return try {
            Bitmap.createBitmap(bitmap, 0, 0, bitmap.width, bitmap.height, matrix, true).also {
                if (it != bitmap) bitmap.recycle()
            }
        } catch (_: Exception) {
            bitmap
        }
    }
}
