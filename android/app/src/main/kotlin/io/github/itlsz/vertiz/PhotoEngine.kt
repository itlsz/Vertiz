package io.github.itlsz.vertiz

import android.content.Context
import org.json.JSONObject
import java.io.File
import java.io.IOException
import java.io.InputStream
import java.net.HttpURLConnection
import java.net.URL
import java.security.MessageDigest
import java.util.Collections
import kotlin.concurrent.thread

/**
 * gallery-dl, el motor de fotos. Es solo código de Python: se baja de su sitio
 * oficial y corre con el Python que ya trae yt-dlp, sin descomprimirlo.
 */
object PhotoEngine {
    private const val NAME = "gallery-dl"

    /** Lo que necesita gallery-dl. Con versión fija, para que no cambie solo. */
    private val libraries = listOf(
        "requests/2.34.2",
        "urllib3/2.8.1",
        "idna/3.22",
        "certifi/2026.11.20",
        "charset-normalizer/3.5.3",
    )

    private val running: MutableMap<String, Process> = Collections.synchronizedMap(mutableMapOf())

    private class Wheel(val name: String, val url: String, val sha256: String)

    private fun folder(context: Context) = File(context.noBackupFilesDir, NAME)

    private fun wheels(context: Context): List<File> =
        folder(context).listFiles { file -> file.extension == "whl" }.orEmpty().toList()

    /** La versión instalada, o null si aún no se han descargado fotos. */
    fun version(context: Context): String? =
        wheels(context).firstOrNull { it.name.startsWith("gallery_dl-") }?.name?.split("-")?.get(1)

    /** Instala el motor, o lo pone al día. */
    @Synchronized
    fun update(context: Context) {
        try {
            val latest = (listOf(NAME) + libraries).map(::find)
            val folder = folder(context).apply { mkdirs() }
            for (wheel in latest) {
                val file = File(folder, wheel.name)
                if (!file.exists()) download(wheel, file)
            }
            val names = latest.map { it.name }
            folder.listFiles().orEmpty().filter { it.name !in names }.forEach { it.delete() }
        } catch (e: IOException) {
            throw IOException("No se pudo preparar el motor de fotos. Revisa tu internet y reintenta.", e)
        }
    }

    private fun find(project: String): Wheel {
        val data = JSONObject(open("https://pypi.org/pypi/$project/json").decodeToString())
        val files = data.getJSONArray("urls")
        for (i in 0 until files.length()) {
            val file = files.getJSONObject(i)
            val name = file.getString("filename")
            if (name.endsWith("-none-any.whl")) {
                return Wheel(name, file.getString("url"), file.getJSONObject("digests").getString("sha256"))
            }
        }
        throw IOException("$project no se puede usar aquí")
    }

    private fun download(wheel: Wheel, file: File) {
        val bytes = open(wheel.url)
        val sum = MessageDigest.getInstance("SHA-256").digest(bytes).joinToString("") { "%02x".format(it) }
        if (sum != wheel.sha256) throw IOException("${wheel.name} llegó dañado")
        // Primero aparte: si algo se corta a medias, no queda uno incompleto.
        val draft = File(file.path + ".tmp")
        draft.writeBytes(bytes)
        if (!draft.renameTo(file)) throw IOException("No se pudo guardar ${wheel.name}")
    }

    private fun open(url: String): ByteArray {
        val connection = URL(url).openConnection() as HttpURLConnection
        connection.connectTimeout = 15_000
        connection.readTimeout = 30_000
        try {
            return connection.inputStream.use { it.readBytes() }
        } finally {
            connection.disconnect()
        }
    }

    /** Ejecuta gallery-dl. Devuelve si terminó bien y lo que dijo de errores. */
    fun run(
        context: Context,
        id: String,
        args: List<String>,
        cancelled: () -> Boolean,
        onLine: (String) -> Unit,
    ): Pair<Boolean, String> {
        // Dos descargas a la vez no deben instalarlo las dos.
        synchronized(this) { if (version(context) == null) update(context) }
        val tools = File(context.applicationInfo.nativeLibraryDir)
        val python = File(context.noBackupFilesDir, "youtubedl-android/packages/python/usr")
        val process = ProcessBuilder(listOf(File(tools, "libpython.so").path, "-m", "gallery_dl") + args).apply {
            environment().putAll(
                mapOf(
                    "PYTHONHOME" to python.path,
                    "PYTHONPATH" to wheels(context).joinToString(":") { it.path },
                    "PYTHONIOENCODING" to "utf-8",
                    "PYTHONUNBUFFERED" to "1",
                    "LD_LIBRARY_PATH" to "$python/lib",
                    "SSL_CERT_FILE" to "$python/etc/tls/cert.pem",
                    "HOME" to context.cacheDir.path,
                    "TMPDIR" to context.cacheDir.path,
                ),
            )
        }.start()
        running[id] = process
        // Se pudo cancelar mientras se bajaba el motor.
        if (cancelled()) process.destroy()
        try {
            val errors = StringBuilder()
            val reader = thread { read(process.errorStream) { errors.appendLine(it) } }
            read(process.inputStream, onLine)
            reader.join()
            return Pair(process.waitFor() == 0, errors.toString())
        } finally {
            running.remove(id)
        }
    }

    private fun read(stream: InputStream, onLine: (String) -> Unit) {
        try {
            stream.bufferedReader().forEachLine(onLine)
        } catch (e: IOException) {
            // Al cancelar, la salida se cierra a medias.
        }
    }

    fun cancel(id: String) {
        running[id]?.destroy()
    }
}
