package io.github.itlsz.vertiz

import android.annotation.SuppressLint
import android.app.Activity
import android.content.Context
import android.content.Intent
import android.os.Bundle
import android.webkit.CookieManager
import android.webkit.WebResourceRequest
import android.webkit.WebStorage
import android.webkit.WebView
import android.webkit.WebViewClient
import java.io.File

/**
 * La página de Instagram para entrar con la cuenta. Vertiz no ve la
 * contraseña: solo guarda la sesión, dentro de la app y sin copia en la nube.
 */
class InstagramActivity : Activity() {
    private lateinit var web: WebView

    @SuppressLint("SetJavaScriptEnabled") // Sin JavaScript no abre su página.
    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        web = WebView(this).apply {
            fitsSystemWindows = true
            settings.javaScriptEnabled = true
            settings.domStorageEnabled = true
            webViewClient = object : WebViewClient() {
                // Solo páginas seguras: nada de abrir otras apps.
                override fun shouldOverrideUrlLoading(view: WebView, request: WebResourceRequest) =
                    request.url.scheme != "https"

                override fun doUpdateVisitedHistory(view: WebView, url: String, isReload: Boolean) = check()

                override fun onPageFinished(view: WebView, url: String) = check()
            }
        }
        setContentView(web)
        web.loadUrl("$SITE/accounts/login/")
    }

    /** Al entrar aparece la sesión: se guarda y se cierra la página. */
    private fun check() {
        if (isFinishing) return
        val cookies = CookieManager.getInstance().getCookie(SITE)
            ?.split("; ")
            ?.map { it.substringBefore('=') to it.substringAfter('=', "") }
            ?: return
        if (cookies.none { (name, value) -> name == "sessionid" && value.isNotEmpty() }) return
        val expires = System.currentTimeMillis() / 1000 + YEAR
        val file = file(this)
        file.writeText(
            cookies.joinToString("\n", "# Netscape HTTP Cookie File\n", "\n") { (name, value) ->
                ".instagram.com\tTRUE\t/\tTRUE\t$expires\t$name\t$value"
            },
        )
        clearPage()
        setResult(RESULT_OK, Intent().putExtra("path", file.path))
        finish()
    }

    @Deprecated("Deprecated in Java")
    override fun onBackPressed() {
        @Suppress("DEPRECATION")
        if (web.canGoBack()) web.goBack() else super.onBackPressed()
    }

    override fun onDestroy() {
        web.destroy()
        super.onDestroy()
    }

    companion object {
        private const val SITE = "https://www.instagram.com"
        private const val YEAR = 365L * 24 * 60 * 60

        private fun file(context: Context) = File(context.noBackupFilesDir, "instagram.txt")

        private fun clearPage() {
            CookieManager.getInstance().removeAllCookies(null)
            WebStorage.getInstance().deleteAllData()
        }

        /** Olvida la sesión guardada en el teléfono. */
        fun forget(context: Context) {
            file(context).delete()
            clearPage()
        }
    }
}
