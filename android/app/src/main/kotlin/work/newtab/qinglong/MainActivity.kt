package work.newtab.qinglong

import android.content.ContentValues
import android.os.Build
import android.os.Environment
import android.provider.MediaStore
import android.webkit.MimeTypeMap
import io.flutter.embedding.android.FlutterFragmentActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.File

class MainActivity : FlutterFragmentActivity() {
    private val storageChannel = "qinglong_app/storage"

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            storageChannel,
        ).setMethodCallHandler { call, result ->
            when (call.method) {
                "saveToDownloads" -> {
                    val fileName = call.argument<String>("fileName")
                    val content = call.argument<String>("content")
                    val subDir = call.argument<String>("subDir") ?: "qinglong"
                    if (fileName.isNullOrEmpty() || content == null) {
                        result.error("bad_args", "fileName and content are required", null)
                    } else {
                        try {
                            result.success(saveToDownloads(fileName, content, subDir))
                        } catch (e: Exception) {
                            result.error("save_failed", e.message ?: "保存失败", null)
                        }
                    }
                }

                else -> result.notImplemented()
            }
        }
    }

    /**
     * 保存文本文件到公共下载目录：
     * Android 10+ 走 MediaStore（无需存储权限），文件出现在「下载/qinglong/」；
     * Android 9 及以下回退公共 Downloads 目录（需要旧版写权限）。
     */
    private fun saveToDownloads(fileName: String, content: String, subDir: String): String {
        val safeName = fileName.replace("/", "_").replace("\\", "_")
        val relativeDir = "${Environment.DIRECTORY_DOWNLOADS}/$subDir/"
        val bytes = content.toByteArray(Charsets.UTF_8)

        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
            val values = ContentValues().apply {
                put(MediaStore.Downloads.DISPLAY_NAME, safeName)
                put(MediaStore.Downloads.MIME_TYPE, mimeTypeOf(safeName))
                put(MediaStore.Downloads.RELATIVE_PATH, relativeDir)
                put(MediaStore.Downloads.IS_PENDING, 1)
            }
            val uri = contentResolver.insert(
                MediaStore.Downloads.EXTERNAL_CONTENT_URI,
                values,
            ) ?: throw IllegalStateException("无法创建下载文件")

            try {
                contentResolver.openOutputStream(uri)?.use { it.write(bytes) }
                    ?: throw IllegalStateException("无法写入下载文件")
                values.clear()
                values.put(MediaStore.Downloads.IS_PENDING, 0)
                contentResolver.update(uri, values, null, null)
            } catch (e: Exception) {
                contentResolver.delete(uri, null, null)
                throw e
            }
            return "下载/$subDir"
        }

        @Suppress("DEPRECATION")
        val dir = File(
            Environment.getExternalStoragePublicDirectory(Environment.DIRECTORY_DOWNLOADS),
            subDir,
        )
        if (!dir.exists() && !dir.mkdirs()) {
            throw IllegalStateException("无法创建下载目录")
        }
        File(dir, safeName).writeBytes(bytes)
        return "下载/$subDir"
    }

    /**
     * MediaStore 会在「扩展名对应的 MIME 主扩展名不一致」时自动补扩展名，
     * 例如 .py 配 text/plain 会变成 .py.txt。
     * 这里优先使用与扩展名匹配的 MIME；匹配不上时用无扩展映射的自定义类型，
     * 保证文件名原样保存。
     */
    private fun mimeTypeOf(fileName: String): String {
        val ext = fileName.substringAfterLast('.', "").lowercase()
        if (ext.isEmpty()) {
            return "application/octet-stream"
        }
        val map = MimeTypeMap.getSingleton()
        val mime = map.getMimeTypeFromExtension(ext)
        if (!mime.isNullOrEmpty()) {
            val canonicalExt = map.getExtensionFromMimeType(mime)
            if (canonicalExt.equals(ext, ignoreCase = true)) {
                return mime
            }
        }
        return "application/x-qinglong"
    }
}
