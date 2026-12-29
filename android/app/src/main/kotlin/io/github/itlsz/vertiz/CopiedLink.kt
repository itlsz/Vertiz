package io.github.itlsz.vertiz

import android.content.ClipDescription
import android.content.ClipboardManager
import android.content.Context
import android.os.Build
import android.view.textclassifier.TextClassifier

/** Dice si lo copiado es un enlace, sin que Android avise de que se leyó. */
object CopiedLink {
    /** Cuándo se copió, que distingue una copia de otra; null si no es un enlace. */
    fun find(context: Context): Long? {
        val clipboard = context.getSystemService(Context.CLIPBOARD_SERVICE) as ClipboardManager
        val description = clipboard.primaryClipDescription ?: return null
        val isLink = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
            description.classificationStatus == ClipDescription.CLASSIFICATION_COMPLETE &&
                description.getConfidenceScore(TextClassifier.TYPE_URL) > 0.5f
        } else {
            // Antes de Android 12 leer lo copiado no muestra ningún aviso.
            val text = clipboard.primaryClip?.getItemAt(0)?.text
            text != null && Regex("https?://", RegexOption.IGNORE_CASE).containsMatchIn(text)
        }
        if (!isLink) return null
        return if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) description.timestamp else 0
    }
}
