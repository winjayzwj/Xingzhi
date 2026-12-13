package com.winjay.xingzhi

import android.app.AlarmManager
import android.app.Activity
import android.content.Intent
import android.net.Uri
import android.os.Build
import android.provider.OpenableColumns
import android.provider.Settings
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.ByteArrayOutputStream
import java.nio.ByteBuffer
import java.nio.charset.CodingErrorAction
import java.util.TimeZone
import java.util.UUID
import java.util.concurrent.Executors

class MainActivity : FlutterActivity() {
    private class FileOperation(
        val result: MethodChannel.Result,
        val requestCode: Int,
        val filename: String? = null,
        var bytes: ByteArray? = null,
        var awaitingPicker: Boolean = false,
    )

    private class FileFailure(val code: String, message: String) : Exception(message)

    private val fileExecutor = Executors.newSingleThreadExecutor()
    private var pendingFile: FileOperation? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "xingzhi/system")
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "getAppVersion" -> {
                        try {
                            result.success(appVersion())
                        } catch (error: Exception) {
                            result.error("version_unavailable", "无法获取当前版本", null)
                        }
                    }
                    "openGitHubDownload" -> {
                        try {
                            val version = requireNotNull(call.argument<String>("version"))
                            val code = requireNotNull(call.argument<Int>("code"))
                            require(version.length <= 32 && version.matches(Regex("[0-9]+[.][0-9]+[.][0-9]+")))
                            require(code in 1..2100000000)
                            val base = "https://github.com/winjayzwj/Xingzhi/releases/download"
                            val url = Uri.parse("$base/android-v$version-$code/SmallHabits-$version-$code-arm64.apk")
                            startActivity(Intent(Intent.ACTION_VIEW, url).addCategory(Intent.CATEGORY_BROWSABLE))
                            result.success(true)
                        } catch (error: Exception) {
                            result.error("browser_unavailable", "无法打开浏览器", null)
                        }
                    }
                    "openUpdateDownload" -> {
                        try {
                            // Accept only a canonical release ID, never an arbitrary URL or intent.
                            val id = requireNotNull(call.argument<String>("id"))
                            require(UUID.fromString(id).toString() == id)
                            val base = if (requireNotNull(call.argument<Boolean>("legacy"))) {
                                "https://xiaoxiguan.winjayzwj.workers.dev/api/android"
                            } else {
                                "https://xingzhi-releases-winjayzwj.pages.dev/api/apps/xiaoxiguan"
                            }
                            val url = Uri.parse("$base/download/$id")
                            startActivity(Intent(Intent.ACTION_VIEW, url).addCategory(Intent.CATEGORY_BROWSABLE))
                            result.success(true)
                        } catch (error: Exception) {
                            result.error("browser_unavailable", "无法打开浏览器", null)
                        }
                    }
                    "getTimeZone" -> result.success(TimeZone.getDefault().id)
                    "canScheduleExactAlarms" -> result.success(canScheduleExactAlarms())
                    "requestExactAlarm" -> {
                        try {
                            requestExactAlarm()
                            result.success(canScheduleExactAlarms())
                        } catch (error: Exception) {
                            result.error("settings_unavailable", "无法打开精确闹钟设置", null)
                        }
                    }
                    "openNotificationSettings" -> {
                        try {
                            val intent = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                                Intent(Settings.ACTION_APP_NOTIFICATION_SETTINGS)
                                    .putExtra(Settings.EXTRA_APP_PACKAGE, packageName)
                            } else {
                                Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS)
                                    .setData(Uri.parse("package:$packageName"))
                            }
                            startActivity(intent)
                            result.success(true)
                        } catch (error: Exception) {
                            result.error("settings_unavailable", "无法打开通知设置", null)
                        }
                    }
                    else -> result.notImplemented()
                }
            }

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "xingzhi/data")
            .setMethodCallHandler { call, result ->
                if (call.method != "saveText" && call.method != "pickText") {
                    result.notImplemented()
                    return@setMethodCallHandler
                }
                if (pendingFile != null) {
                    result.error("busy", "请先完成当前文件操作", null)
                    return@setMethodCallHandler
                }
                if (call.method == "pickText") {
                    val operation = FileOperation(result, OPEN_DOCUMENT)
                    pendingFile = operation
                    showPicker(operation, Intent(Intent.ACTION_OPEN_DOCUMENT).apply {
                        addCategory(Intent.CATEGORY_OPENABLE)
                        type = "*/*"
                        addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
                        putExtra(Intent.EXTRA_ALLOW_MULTIPLE, false)
                    })
                    return@setMethodCallHandler
                }
                val arguments = call.arguments as? Map<*, *>
                val name = (arguments?.get("filename") as? String)?.trim()
                val content = arguments?.get("content") as? String
                val mime = arguments?.get("mimeType") as? String
                if (name.isNullOrEmpty() || name == "." || name == ".." ||
                    name.any { it == '/' || it == '\\' || it.code < 32 || it.code == 127 } ||
                    content == null || mime == null || !MIME_PATTERN.matches(mime)) {
                    result.error("invalid_arguments", "文件名、文本或 MIME 类型无效", null)
                    return@setMethodCallHandler
                }
                if (content.length > MAX_FILE_BYTES) {
                    result.error("file_too_large", "文件不能超过 10 MiB", null)
                    return@setMethodCallHandler
                }
                val operation = FileOperation(result, CREATE_DOCUMENT, name)
                pendingFile = operation
                runFileWork(operation) {
                    val bytes = content.toByteArray(Charsets.UTF_8)
                    if (bytes.size > MAX_FILE_BYTES) {
                        throw FileFailure("file_too_large", "文件不能超过 10 MiB")
                    }
                    runOnUiThread {
                        if (pendingFile === operation) {
                            operation.bytes = bytes
                            showPicker(operation, Intent(Intent.ACTION_CREATE_DOCUMENT).apply {
                                addCategory(Intent.CATEGORY_OPENABLE)
                                type = mime
                                putExtra(Intent.EXTRA_TITLE, name)
                                addFlags(Intent.FLAG_GRANT_WRITE_URI_PERMISSION)
                            })
                        }
                    }
                }
            }
    }

    @Suppress("DEPRECATION")
    private fun appVersion(): Map<String, Any> {
        val info = packageManager.getPackageInfo(packageName, 0)
        val code = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.P) {
            info.longVersionCode
        } else {
            info.versionCode.toLong()
        }
        return mapOf("name" to checkNotNull(info.versionName), "code" to code)
    }

    @Suppress("DEPRECATION")
    private fun showPicker(operation: FileOperation, intent: Intent) {
        try {
            operation.awaitingPicker = true
            startActivityForResult(intent, operation.requestCode)
        } catch (error: Exception) {
            finishFile(operation, error = FileFailure("picker_unavailable", "无法打开系统文件选择器"))
        }
    }

    @Deprecated("Flutter activity forwards results to plugins")
    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        super.onActivityResult(requestCode, resultCode, data)
        val operation = pendingFile ?: return
        if (operation.requestCode != requestCode || !operation.awaitingPicker) return
        operation.awaitingPicker = false
        if (resultCode == Activity.RESULT_CANCELED) {
            finishFile(operation)
            return
        }
        val uri = data?.data
        if (resultCode != Activity.RESULT_OK || uri == null || uri.scheme != "content") {
            finishFile(operation, error = FileFailure("invalid_selection", "未收到有效的所选文件"))
            return
        }
        runFileWork(operation) {
            val value = if (requestCode == CREATE_DOCUMENT) {
                saveSelectedFile(uri, operation)
            } else {
                readSelectedFile(uri)
            }
            runOnUiThread { finishFile(operation, value) }
        }
    }

    private fun runFileWork(operation: FileOperation, work: () -> Unit) {
        try {
            fileExecutor.execute {
                try {
                    work()
                } catch (error: Exception) {
                    runOnUiThread {
                        val failure = error as? FileFailure
                            ?: FileFailure("file_io", "文件读写失败，请检查权限和存储空间后重试")
                        finishFile(operation, error = failure)
                    }
                }
            }
        } catch (error: Exception) {
            finishFile(operation, error = FileFailure("file_io", "无法开始文件读写"))
        }
    }

    private fun saveSelectedFile(uri: Uri, operation: FileOperation): String {
        val bytes = operation.bytes ?: throw FileFailure("file_io", "待保存内容已丢失")
        // CREATE_DOCUMENT creates a new document. Never truncate a provider's
        // unexpected nonempty result, which could refer to existing user data.
        if ((documentSize(uri) ?: 0) > 0) {
            throw FileFailure("unsafe_destination", "目标文件已有内容，请创建新文件保存")
        }
        val stream = contentResolver.openOutputStream(uri, "wt")
            ?: throw FileFailure("file_io", "无法写入所选位置")
        stream.use {
            it.write(bytes)
            it.flush()
        }
        val savedName = try { documentName(uri) } catch (error: Exception) { null }
        return savedName ?: operation.filename ?: "已保存文件"
    }

    private fun readSelectedFile(uri: Uri): String {
        if ((documentSize(uri) ?: 0) > MAX_FILE_BYTES) {
            throw FileFailure("file_too_large", "文件不能超过 10 MiB")
        }
        val stream = contentResolver.openInputStream(uri)
            ?: throw FileFailure("file_io", "无法读取所选文件")
        val bytes = stream.use { input ->
            val output = ByteArrayOutputStream()
            val buffer = ByteArray(8192)
            while (true) {
                val read = input.read(buffer)
                if (read == -1) break
                if (output.size() + read > MAX_FILE_BYTES) {
                    throw FileFailure("file_too_large", "文件不能超过 10 MiB")
                }
                output.write(buffer, 0, read)
            }
            output.toByteArray()
        }
        return try {
            Charsets.UTF_8.newDecoder()
                .onMalformedInput(CodingErrorAction.REPORT)
                .onUnmappableCharacter(CodingErrorAction.REPORT)
                .decode(ByteBuffer.wrap(bytes)).toString().removePrefix("\uFEFF")
        } catch (error: java.nio.charset.CharacterCodingException) {
            throw FileFailure("invalid_encoding", "请选择 UTF-8 文本文件")
        }
    }

    private fun documentSize(uri: Uri): Long? = contentResolver.query(
        uri, arrayOf(OpenableColumns.SIZE), null, null, null,
    )?.use { cursor ->
        if (cursor.moveToFirst() && !cursor.isNull(0)) cursor.getLong(0) else null
    }

    private fun documentName(uri: Uri): String? = contentResolver.query(
        uri, arrayOf(OpenableColumns.DISPLAY_NAME), null, null, null,
    )?.use { cursor ->
        if (cursor.moveToFirst() && !cursor.isNull(0)) cursor.getString(0) else null
    }

    // Only this main-thread gate completes the channel result, including
    // duplicate picker callbacks, lifecycle interruption and worker failures.
    private fun finishFile(
        operation: FileOperation,
        value: String? = null,
        error: FileFailure? = null,
    ) {
        if (pendingFile !== operation) return
        pendingFile = null
        if (error == null) operation.result.success(value)
        else operation.result.error(error.code, error.message, null)
    }

    override fun onDestroy() {
        pendingFile?.let {
            finishFile(it, error = FileFailure("interrupted", "文件操作已中断，请重试"))
        }
        // Let an already-started write close normally instead of interrupting it.
        fileExecutor.shutdown()
        super.onDestroy()
    }

    private fun canScheduleExactAlarms(): Boolean {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.S) return true
        return getSystemService(AlarmManager::class.java).canScheduleExactAlarms()
    }

    private fun requestExactAlarm() {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.S || canScheduleExactAlarms()) return
        val intent = Intent(Settings.ACTION_REQUEST_SCHEDULE_EXACT_ALARM).apply {
            data = Uri.parse("package:$packageName")
        }
        startActivity(intent)
    }

    companion object {
        private const val CREATE_DOCUMENT = 57101
        private const val OPEN_DOCUMENT = 57102
        private const val MAX_FILE_BYTES = 10 * 1024 * 1024
        private val MIME_PATTERN = Regex("^[\\w!#$&^.+-]+/[\\w!#$&^.+-]+$")
    }
}
