package com.forhan.medimate_app

import android.content.ClipData
import android.content.Intent
import androidx.core.content.FileProvider
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.File
import java.util.UUID

class MainActivity : FlutterActivity() {
    private val channelName = "com.forhan.medimate/secure_share"
    private val maxBytes = 10 * 1024 * 1024
    private val shareRetentionMillis = 7L * 24 * 60 * 60 * 1000

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        DoseReminderBridge.attach(this, flutterEngine.dartExecutor.binaryMessenger)

        cleanupExpiredShareSessions()

        MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            channelName
        ).setMethodCallHandler { call, result ->
            if (call.method != "shareDocument") {
                result.notImplemented()
                return@setMethodCallHandler
            }

            try {
                val bytes = call.argument<ByteArray>("bytes")
                    ?: throw IllegalArgumentException("Missing document bytes")
                val fileName = call.argument<String>("fileName")
                    ?: throw IllegalArgumentException("Missing file name")
                val mimeType = call.argument<String>("mimeType")
                    ?: throw IllegalArgumentException("Missing MIME type")

                validateDocument(bytes, fileName, mimeType)
                openSecureShareSheet(bytes, fileName, mimeType)

                // The chooser opened; this is not proof that a file
                // was delivered or retained by the recipient.
                result.success("opened")
            } catch (e: IllegalArgumentException) {
                result.error("INVALID_DOCUMENT", e.message, null)
            } catch (e: Exception) {
                result.error(
                    "SHARE_FAILED",
                    "Unable to open secure document sharing",
                    null
                )
            }
        }
    }

    private fun validateDocument(
        bytes: ByteArray,
        fileName: String,
        mimeType: String
    ) {
        require(bytes.isNotEmpty() && bytes.size <= maxBytes) {
            "Invalid document size"
        }

        require(
            fileName.matches(Regex("[A-Za-z0-9._-]{1,160}")) &&
            fileName != "." &&
            fileName != ".." &&
            !fileName.startsWith(".")
        ) {
            "Invalid document filename"
        }

        val extension = when (mimeType) {
            "application/pdf" -> ".pdf"
            "image/jpeg" -> ".jpg"
            "image/png" -> ".png"
            else -> throw IllegalArgumentException("Unsupported MIME type")
        }

        require(fileName.lowercase().endsWith(extension)) {
            "Filename and MIME type mismatch"
        }

        val signature = when (mimeType) {
            "application/pdf" -> byteArrayOf(
                0x25, 0x50, 0x44, 0x46, 0x2D
            )
            "image/jpeg" -> byteArrayOf(
                0xFF.toByte(), 0xD8.toByte(), 0xFF.toByte()
            )
            else -> byteArrayOf(
                0x89.toByte(), 0x50, 0x4E, 0x47,
                0x0D, 0x0A, 0x1A, 0x0A
            )
        }

        require(
            bytes.size >= signature.size &&
            signature.indices.all { bytes[it] == signature[it] }
        ) {
            "Invalid document signature"
        }
    }

    private fun cleanupExpiredShareSessions() {
        val root = File(cacheDir, "medimate_secure_shares")
        if (!root.isDirectory) return

        val now = System.currentTimeMillis()
        val cutoff = now - shareRetentionMillis

        // Only sessions created by this bridge are eligible.
        val sessionPattern = Regex(
            "[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-" +
                "[0-9a-f]{4}-[0-9a-f]{12}"
        )

        val canonicalRoot = root.canonicalFile
        val sessions = root.listFiles() ?: return

        sessions.forEach { session ->
            try {
                if (!sessionPattern.matches(session.name)) {
                    return@forEach
                }

                if (!session.isDirectory) {
                    return@forEach
                }

                // Do not traverse outside the dedicated share directory.
                if (
                    java.nio.file.Files.isSymbolicLink(session.toPath()) ||
                    session.canonicalFile.parentFile != canonicalRoot
                ) {
                    return@forEach
                }

                val modified = session.lastModified()

                // Ignore unknown timestamps and recent sessions.
                if (modified <= 0L || modified > cutoff) {
                    return@forEach
                }

                // A session created by this bridge contains only
                // direct regular files. Never recursively traverse
                // nested directories or symbolic links.
                val canonicalSession = session.canonicalFile
                val entries = session.listFiles() ?: return@forEach

                val safeEntries = entries.all { entry ->
                    entry.isFile &&
                        !java.nio.file.Files.isSymbolicLink(entry.toPath()) &&
                        entry.canonicalFile.parentFile == canonicalSession
                }

                if (!safeEntries) {
                    return@forEach
                }

                // Delete only verified direct files. If any deletion
                // fails, keep the session for a future cleanup attempt.
                val allFilesDeleted = entries.all { entry ->
                    entry.delete()
                }

                if (allFilesDeleted) {
                    session.delete()
                }
            } catch (_: Exception) {
                // Cache cleanup must not prevent the app from opening.
                // Failed deletions remain eligible for a future attempt.
            }
        }
    }

    private fun openSecureShareSheet(
        bytes: ByteArray,
        fileName: String,
        mimeType: String
    ) {
        cleanupExpiredShareSessions()

        val root = File(cacheDir, "medimate_secure_shares")
        if (!root.exists() && !root.mkdirs()) {
            throw IllegalStateException("Cannot create sharing directory")
        }

        // A fresh random directory prevents filename collisions.
        // Do not remove this file when the chooser closes:
        // the receiving app may still need to read it.
        val session = File(root, UUID.randomUUID().toString())
        if (!session.mkdir()) {
            throw IllegalStateException("Cannot create share session")
        }

        val document = File(session, fileName)

        try {
            document.outputStream().use { output ->
                output.write(bytes)
                output.flush()
            }

            val uri = FileProvider.getUriForFile(
                this,
                "$packageName.medimate.secure_share_provider",
                document
            )

            val sendIntent = Intent(Intent.ACTION_SEND).apply {
                type = mimeType
                putExtra(Intent.EXTRA_STREAM, uri)
                clipData = ClipData.newRawUri(fileName, uri)
                addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
            }

            val chooser = Intent.createChooser(
                sendIntent,
                "Share prescription"
            )

            chooser.addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
            startActivity(chooser)
        } catch (e: Exception) {
            // This session was not successfully offered for sharing.
            session.deleteRecursively()
            throw e
        }
    }
}
