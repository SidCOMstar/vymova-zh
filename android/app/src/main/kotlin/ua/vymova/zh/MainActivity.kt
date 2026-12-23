package ua.vymova.zh

import android.app.Activity
import android.content.ActivityNotFoundException
import android.content.Context
import android.content.Intent
import android.net.Uri
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.ByteArrayOutputStream
import java.io.IOException
import kotlin.concurrent.thread

/**
 * Прогрес у файл і назад. Файл вибирає сама людина в системному вікні
 * Android, тому дозвіл на доступ до файлів не потрібен.
 */
class MainActivity : FlutterActivity() {
    private var pending: MethodChannel.Result? = null
    private var textToSave: String? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "vymova/backup")
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "save" -> {
                        val intent = Intent(Intent.ACTION_CREATE_DOCUMENT)
                            .addCategory(Intent.CATEGORY_OPENABLE)
                            .setType("application/json")
                            .putExtra(Intent.EXTRA_TITLE, call.argument<String>("name"))
                        ask(intent, SAVE, result, call.argument<String>("text"))
                    }
                    "open" -> {
                        val intent = Intent(Intent.ACTION_OPEN_DOCUMENT)
                            .addCategory(Intent.CATEGORY_OPENABLE)
                            .setType("*/*")
                        ask(intent, OPEN, result, null)
                    }
                    "replaceInts" -> replaceInts(
                        call.argument<List<String>>("remove").orEmpty(),
                        call.argument<Map<String, Number>>("ints").orEmpty(),
                        result,
                    )
                    else -> result.notImplemented()
                }
            }
    }

    private fun ask(intent: Intent, code: Int, result: MethodChannel.Result, text: String?) {
        pending?.success(null)
        pending = result
        textToSave = text
        try {
            @Suppress("DEPRECATION")
            startActivityForResult(intent, code)
        } catch (e: ActivityNotFoundException) {
            pending = null
            textToSave = null
            result.error("no_picker", e.message, null)
        }
    }

    @Deprecated("Deprecated in Java")
    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        if (requestCode != SAVE && requestCode != OPEN) {
            @Suppress("DEPRECATION")
            super.onActivityResult(requestCode, resultCode, data)
            return
        }
        val result = pending ?: return
        val text = textToSave
        pending = null
        textToSave = null
        val uri = data?.data
        if (resultCode != Activity.RESULT_OK || uri == null) {
            result.success(null)
            return
        }
        // Файл може лежати в хмарі, тож не чекаємо на нього в головному потоці.
        thread {
            try {
                val answer: Any = if (requestCode == SAVE) {
                    write(uri, text.orEmpty())
                    true
                } else {
                    read(uri)
                }
                runOnUiThread { result.success(answer) }
            } catch (e: Exception) {
                runOnUiThread { result.error("file", e.message, null) }
            }
        }
    }

    private fun write(uri: Uri, text: String) {
        val out = contentResolver.openOutputStream(uri, "wt") ?: throw IOException("no stream")
        out.use { it.write(text.toByteArray(Charsets.UTF_8)) }
    }

    private fun read(uri: Uri): String {
        val input = contentResolver.openInputStream(uri) ?: throw IOException("no stream")
        input.use {
            val out = ByteArrayOutputStream()
            val buffer = ByteArray(64 * 1024)
            while (true) {
                val n = it.read(buffer)
                if (n < 0) break
                out.write(buffer, 0, n)
                if (out.size() > MAX_BYTES) throw IOException("too large")
            }
            return out.toString("UTF-8")
        }
    }

    /**
     * Тисячі чисел одним записом: shared_preferences пише весь файл
     * на кожне число окремо. Назва файлу і префікс ключів — його.
     */
    private fun replaceInts(remove: List<String>, ints: Map<String, Number>, result: MethodChannel.Result) {
        thread {
            val editor = getSharedPreferences("FlutterSharedPreferences", Context.MODE_PRIVATE).edit()
            for (key in remove) editor.remove("flutter.$key")
            for ((key, value) in ints) editor.putLong("flutter.$key", value.toLong())
            val ok = editor.commit()
            runOnUiThread { result.success(ok) }
        }
    }

    private companion object {
        const val SAVE = 4101
        const val OPEN = 4102
        const val MAX_BYTES = 4 * 1024 * 1024
    }
}
