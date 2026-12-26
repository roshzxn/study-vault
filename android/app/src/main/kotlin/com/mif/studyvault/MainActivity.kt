package com.mif.studyvault

import android.content.Intent
import android.net.Uri
import android.os.Build
import android.os.Bundle
import android.provider.OpenableColumns
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.File
import java.io.FileOutputStream
import java.util.UUID
import java.util.concurrent.Executors

class MainActivity : FlutterActivity() {
    private val channelName = "com.mif.studyvault/share_receiver"
    private val ioExecutor = Executors.newSingleThreadExecutor()
    private val urlRegex = Regex("""https?://[^\s<>"]+""", RegexOption.IGNORE_CASE)

    private var methodChannel: MethodChannel? = null
    private var initialSharedData: Map<String, Any?>? = null
    private var pendingWarmSharedData: Map<String, Any?>? = null
    private var isProcessingInitial = false
    private var dartReadyForInitial = false
    private var pendingInitialResult: MethodChannel.Result? = null

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        if (savedInstanceState == null) {
            intent?.let { handleIncomingIntent(it, isColdStart = true) }
        }
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        methodChannel = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, channelName).apply {
            setMethodCallHandler { call, result ->
                when (call.method) {
                    "getInitialSharedData" -> {
                        if (isProcessingInitial) {
                            dartReadyForInitial = true
                            pendingInitialResult = result
                        } else {
                            result.success(initialSharedData)
                            initialSharedData = null
                            pendingWarmSharedData?.let { warm ->
                                pendingWarmSharedData = null
                                invokeMethod("onNewSharedData", warm)
                            }
                        }
                    }
                    else -> result.notImplemented()
                }
            }
        }
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        setIntent(intent)
        handleIncomingIntent(intent, isColdStart = false)
    }

    override fun onDestroy() {
        ioExecutor.shutdown()
        super.onDestroy()
    }

    private fun handleIncomingIntent(intent: Intent, isColdStart: Boolean) {
        val action = intent.action ?: return
        if (action != Intent.ACTION_SEND &&
            action != Intent.ACTION_SEND_MULTIPLE &&
            action != Intent.ACTION_VIEW
        ) {
            return
        }

        // Ignore OAuth deep link callbacks (handled by app_links / Supabase).
        if (action == Intent.ACTION_VIEW) {
            val scheme = intent.data?.scheme?.lowercase()
            if (scheme != "content" && scheme != "file") {
                return
            }
        }

        if (isColdStart) {
            isProcessingInitial = true
        }

        val snapshotSubject = intent.getStringExtra(Intent.EXTRA_SUBJECT)
        val snapshotText = intent.getStringExtra(Intent.EXTRA_TEXT)
        val snapshotUris = extractUris(intent, action)
        val isOpenWith = action == Intent.ACTION_VIEW

        // Clear the intent action so activity recreation/rotation won't re-stage duplicates.
        intent.action = Intent.ACTION_MAIN

        ioExecutor.execute {
            val parsed = buildSharedPayload(
                action = action,
                uris = snapshotUris,
                text = snapshotText,
                subject = snapshotSubject,
                isOpenWith = isOpenWith,
            )

            runOnUiThread {
                if (isColdStart) {
                    isProcessingInitial = false
                    if (dartReadyForInitial && pendingInitialResult != null) {
                        pendingInitialResult?.success(parsed)
                        pendingInitialResult = null
                        dartReadyForInitial = false
                        initialSharedData = null
                    } else {
                        initialSharedData = parsed
                    }
                } else if (parsed != null) {
                    val channel = methodChannel
                    if (channel != null) {
                        channel.invokeMethod("onNewSharedData", parsed)
                    } else {
                        pendingWarmSharedData = parsed
                    }
                }
            }
        }
    }

    private fun extractUris(intent: Intent, action: String): List<Uri> {
        val collected = mutableListOf<Uri>()
        when (action) {
            Intent.ACTION_VIEW -> {
                intent.data?.let { collected.add(it) }
            }
            Intent.ACTION_SEND -> {
                val streamUri = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
                    intent.getParcelableExtra(Intent.EXTRA_STREAM, Uri::class.java)
                } else {
                    @Suppress("DEPRECATION")
                    intent.getParcelableExtra<Uri>(Intent.EXTRA_STREAM)
                }
                if (streamUri != null) collected.add(streamUri)
            }
            Intent.ACTION_SEND_MULTIPLE -> {
                val streamUris = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
                    intent.getParcelableArrayListExtra(Intent.EXTRA_STREAM, Uri::class.java)
                } else {
                    @Suppress("DEPRECATION")
                    intent.getParcelableArrayListExtra<Uri>(Intent.EXTRA_STREAM)
                }
                if (streamUris != null) collected.addAll(streamUris)
            }
        }

        // Fallback: many Android file managers & chat apps attach URIs via clipData.
        if (collected.isEmpty()) {
            val clip = intent.clipData
            if (clip != null) {
                for (i in 0 until clip.itemCount) {
                    clip.getItemAt(i).uri?.let { collected.add(it) }
                }
            }
        }
        return collected
    }

    private fun buildSharedPayload(
        action: String,
        uris: List<Uri>,
        text: String?,
        subject: String?,
        isOpenWith: Boolean,
    ): Map<String, Any?>? {
        if (uris.isNotEmpty()) {
            val files = mutableListOf<Map<String, Any?>>()
            for (uri in uris) {
                processUri(uri)?.let { files.add(it) }
            }
            if (files.isNotEmpty()) {
                return mapOf(
                    "type" to "files",
                    "files" to files,
                    "subject" to subject,
                    "caption" to text?.trim()?.takeIf { it.isNotEmpty() },
                    "source" to if (isOpenWith) "Open With" else "Shared File",
                )
            }
        }

        if (!text.isNullOrBlank() && action != Intent.ACTION_VIEW) {
            val trimmed = text.trim()
            val match = urlRegex.find(trimmed)
            if (match != null) {
                val extractedUrl = match.value.trimEnd('.', ',', ')', ';')
                val remainder = trimmed.replace(match.value, "").trim()
                val resolvedSubject = subject?.trim()?.takeIf { it.isNotEmpty() }
                    ?: remainder.takeIf { it.isNotEmpty() && it.length <= 80 }
                return mapOf(
                    "type" to "url",
                    "url" to extractedUrl,
                    "text" to trimmed,
                    "subject" to resolvedSubject,
                    "source" to "Shared Link",
                )
            }
            return mapOf(
                "type" to "text",
                "text" to trimmed,
                "subject" to subject,
                "source" to "Shared Text",
            )
        }

        return null
    }

    private fun sanitizeFileName(raw: String): String {
        val stripped = raw
            .replace("\\", "_")
            .replace("/", "_")
            .replace("..", "_")
            .replace(Regex("""[:*?"<>|\u0000-\u001F]"""), "_")
            .trim()
        return stripped.ifBlank { "shared_file_${UUID.randomUUID().toString().take(8)}" }.take(120)
    }

    private fun processUri(uri: Uri): Map<String, Any?>? {
        return try {
            val contentResolver = applicationContext.contentResolver
            var fileName = "shared_file_${UUID.randomUUID().toString().take(8)}"
            var fileSize = 0L

            contentResolver.query(uri, null, null, null, null)?.use { cursor ->
                if (cursor.moveToFirst()) {
                    val nameIndex = cursor.getColumnIndex(OpenableColumns.DISPLAY_NAME)
                    if (nameIndex != -1) {
                        val name = cursor.getString(nameIndex)
                        if (!name.isNullOrBlank()) {
                            fileName = name
                        }
                    }
                    val sizeIndex = cursor.getColumnIndex(OpenableColumns.SIZE)
                    if (sizeIndex != -1 && !cursor.isNull(sizeIndex)) {
                        fileSize = cursor.getLong(sizeIndex)
                    }
                }
            }

            val safeName = sanitizeFileName(fileName)
            val mimeType = contentResolver.getType(uri) ?: "application/octet-stream"
            val importsDir = File(cacheDir, "shared_imports").apply { mkdirs() }
            val destFile = File(importsDir, "${UUID.randomUUID()}_$safeName")

            contentResolver.openInputStream(uri)?.use { input ->
                FileOutputStream(destFile).use { output ->
                    input.copyTo(output)
                }
            } ?: return null

            if (fileSize <= 0 && destFile.exists()) {
                fileSize = destFile.length()
            }

            mapOf(
                "fileName" to safeName,
                "filePath" to destFile.absolutePath,
                "fileSize" to fileSize,
                "mimeType" to mimeType,
            )
        } catch (e: Exception) {
            e.printStackTrace()
            null
        }
    }
}
