package io.github.itlsz.vertiz

import android.Manifest
import android.content.Context
import android.content.ActivityNotFoundException
import android.content.Intent
import android.content.pm.PackageManager
import android.media.MediaScannerConnection
import android.net.Uri
import android.os.Build
import android.os.Bundle
import android.os.Environment
import com.yausername.ffmpeg.FFmpeg
import com.yausername.youtubedl_android.YoutubeDL
import com.yausername.youtubedl_android.YoutubeDLRequest
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.embedding.engine.FlutterEngineCache
import io.flutter.embedding.engine.dart.DartExecutor
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import java.io.File
import java.util.Collections
import java.util.concurrent.Executors

/** Puente entre la app y el motor: yt-dlp y FFmpeg van dentro del APK. */
class MainActivity : FlutterActivity() {
    private lateinit var channel: MethodChannel
    private var shared: String? = null

    /** Quién espera a que se entre en Instagram. */
    private var login: MethodChannel.Result? = null

    /** La cola vive en este motor: no se apaga al cerrar la pantalla. */
    override fun provideFlutterEngine(context: Context): FlutterEngine {
        val cache = FlutterEngineCache.getInstance()
        reused = cache.contains(ENGINE)
        return cache.get(ENGINE) ?: FlutterEngine(context.applicationContext).also {
            it.dartExecutor.executeDartEntrypoint(DartExecutor.DartEntrypoint.createDefault())
            cache.put(ENGINE, it)
        }
    }

    override fun shouldDestroyEngineWithHost() = false

    private var reused = false

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        // Al girar o volver de recientes no se repite lo compartido.
        val fromHistory = intent.flags and Intent.FLAG_ACTIVITY_LAUNCHED_FROM_HISTORY != 0
        if (savedInstanceState == null && !fromHistory) shared = sharedText(intent)
        // Con la app ya en marcha, Dart no vuelve a preguntar: se le envía.
        if (reused) shared?.let { channel.invokeMethod("shared", it) }
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU &&
            checkSelfPermission(Manifest.permission.POST_NOTIFICATIONS) != PackageManager.PERMISSION_GRANTED
        ) {
            requestPermissions(arrayOf(Manifest.permission.POST_NOTIFICATIONS), 2)
        }
        // Hasta Android 10 hay que pedir permiso para escribir en Descargas.
        val permission = Manifest.permission.WRITE_EXTERNAL_STORAGE
        if (Build.VERSION.SDK_INT <= Build.VERSION_CODES.Q &&
            checkSelfPermission(permission) != PackageManager.PERMISSION_GRANTED
        ) {
            requestPermissions(arrayOf(permission), 1)
        }
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        sharedText(intent)?.let { channel.invokeMethod("shared", it) }
    }

    private fun sharedText(intent: Intent): String? =
        if (intent.action == Intent.ACTION_SEND) intent.getStringExtra(Intent.EXTRA_TEXT) else null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        channel = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "vertiz/engine")
        channel.setMethodCallHandler(::handle)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "vertiz/links").setMethodCallHandler { call, result ->
            if (call.method == "copied") result.success(CopiedLink.find(applicationContext)) else result.notImplemented()
        }
        DownloadService.onCancel = { channel.invokeMethod("cancel", null) }
    }

    private fun handle(call: MethodCall, result: MethodChannel.Result) {
        when (call.method) {
            "start" -> {
                val downloads =
                    Environment.getExternalStoragePublicDirectory(Environment.DIRECTORY_DOWNLOADS)
                result.success(
                    mapOf(
                        "downloads" to File(downloads, "Vertiz").path,
                        "files" to filesDir.path,
                        "shared" to shared,
                    ),
                )
                shared = null
            }
            "run" -> run(call.argument("id")!!, call.argument("args")!!, call.argument("photos")!!, result)
            "cancel" -> {
                val id: String = call.argument("id")!!
                cancelled.add(id)
                YoutubeDL.getInstance().destroyProcessById(id)
                PhotoEngine.cancel(id)
                result.success(null)
            }
            "update" -> {
                val photos: Boolean = call.argument("photos")!!
                background(result) {
                    if (photos) PhotoEngine.update(applicationContext) else update()
                    null
                }
            }
            "engineVersion" -> background(result) {
                prepare()
                YoutubeDL.getInstance().version(applicationContext)
            }
            "photosVersion" -> result.success(PhotoEngine.version(applicationContext))
            "progress" -> {
                DownloadService.show(
                    applicationContext,
                    call.argument("title")!!,
                    call.argument("percent")!!,
                    call.argument("waiting")!!,
                )
                result.success(null)
            }
            "finish" -> {
                DownloadService.finish(applicationContext, call.argument("title"), call.argument("failed") ?: false)
                result.success(null)
            }
            "open" -> {
                open(call.argument("path")!!)
                result.success(null)
            }
            "signIn" -> {
                login?.success(null)
                login = result
                @Suppress("DEPRECATION")
                startActivityForResult(Intent(this, InstagramActivity::class.java), SIGN_IN)
            }
            "signOut" -> {
                InstagramActivity.forget(applicationContext)
                result.success(null)
            }
            "sha256" -> background(result) { AppInstaller.sha256(File(call.argument<String>("path")!!)) }
            "install" -> background(result) {
                AppInstaller.install(applicationContext, File(call.argument<String>("path")!!))
                null
            }
            "browse" -> {
                launch(Intent(Intent.ACTION_VIEW, Uri.parse(call.argument("url")!!)))
                result.success(null)
            }
            else -> result.notImplemented()
        }
    }

    @Deprecated("Deprecated in Java")
    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        @Suppress("DEPRECATION")
        super.onActivityResult(requestCode, resultCode, data)
        if (requestCode != SIGN_IN) return
        login?.success(data?.getStringExtra("path"))
        login = null
    }

    private fun run(id: String, args: List<String>, photos: Boolean, result: MethodChannel.Result) {
        background(result) {
            prepare()
            if (id in cancelled) return@background mapOf("ok" to false, "out" to "", "err" to "")
            val onLine = { line: String ->
                runOnUiThread { channel.invokeMethod("line", mapOf("id" to id, "line" to line)) }
            }
            if (photos) {
                val (ok, errors) = PhotoEngine.run(applicationContext, id, args, { id in cancelled }, onLine)
                return@background mapOf("ok" to ok, "out" to "", "err" to errors)
            }
            // Todo va como argumentos propios, con el enlace después de "--".
            val request = YoutubeDLRequest(emptyList<String>()).addCommands(args)
            try {
                val response = YoutubeDL.getInstance().execute(request, id) { _, _, line -> onLine(line) }
                mapOf("ok" to true, "out" to response.out, "err" to response.err)
            } catch (e: YoutubeDL.CanceledException) {
                mapOf("ok" to false, "out" to "", "err" to "")
            } catch (e: Exception) {
                mapOf("ok" to false, "out" to "", "err" to (e.message ?: e.toString()))
            }
        }
    }

    /** La primera vez desempaqueta el motor y trae el yt-dlp más reciente. */
    private fun prepare() = synchronized(lock) {
        if (ready) return@synchronized
        YoutubeDL.getInstance().init(applicationContext)
        FFmpeg.getInstance().init(applicationContext)
        ready = true
        // El que viene dentro envejece pronto. Sin internet se sigue con ese.
        if (YoutubeDL.getInstance().version(applicationContext) == null) {
            try {
                update()
            } catch (e: Exception) {
                android.util.Log.w("Vertiz", "No se pudo actualizar yt-dlp", e)
            }
        }
    }

    private fun update() {
        prepare()
        YoutubeDL.getInstance().updateYoutubeDL(applicationContext, YoutubeDL.UpdateChannel.STABLE)
    }

    private fun open(path: String) {
        MediaScannerConnection.scanFile(applicationContext, arrayOf(path), null) { _, uri ->
            if (uri == null) return@scanFile
            val view = Intent(Intent.ACTION_VIEW)
                .setDataAndType(uri, contentResolver.getType(uri))
                .addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION or Intent.FLAG_ACTIVITY_NEW_TASK)
            launch(view)
        }
    }

    /** Abre [view] en la app que corresponda, si hay alguna. */
    private fun launch(view: Intent) {
        try {
            startActivity(view)
        } catch (e: ActivityNotFoundException) {
            android.util.Log.w("Vertiz", "Nada puede abrir ${view.data}", e)
        }
    }

    private fun background(result: MethodChannel.Result, work: () -> Any?) {
        executor.execute {
            try {
                val value = work()
                runOnUiThread { result.success(value) }
            } catch (e: Exception) {
                runOnUiThread { result.error("engine", e.message ?: e.toString(), null) }
            }
        }
    }

    private companion object {
        const val ENGINE = "vertiz"
        const val SIGN_IN = 3
        val executor = Executors.newCachedThreadPool()
        val cancelled: MutableSet<String> = Collections.synchronizedSet(mutableSetOf())
        val lock = Any()
        var ready = false
    }
}
