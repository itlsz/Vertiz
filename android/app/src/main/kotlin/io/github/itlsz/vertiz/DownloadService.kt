package io.github.itlsz.vertiz

import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.app.Service
import android.content.Context
import android.content.Intent
import android.content.pm.ServiceInfo
import android.os.Build
import android.os.IBinder
import android.widget.RemoteViews

/**
 * Mantiene la app viva mientras hay descargas, con un boleto en las
 * notificaciones: título, avance y botón para cancelar.
 */
class DownloadService : Service() {
    override fun onBind(intent: Intent?): IBinder? = null

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        if (intent?.action == CANCEL) {
            onCancel?.invoke()
            return START_NOT_STICKY
        }
        val notification = ticket(
            this,
            intent?.getStringExtra("title") ?: "Vertiz",
            intent?.getIntExtra("percent", -1) ?: -1,
            intent?.getIntExtra("waiting", 0) ?: 0,
        )
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
            startForeground(ID, notification, ServiceInfo.FOREGROUND_SERVICE_TYPE_DATA_SYNC)
        } else {
            startForeground(ID, notification)
        }
        starting = false
        // Terminó antes de que el servicio llegara a mostrarse.
        if (ended) stopSelf()
        return START_NOT_STICKY
    }

    /** Android 15 limita las horas de este tipo de servicio. */
    override fun onTimeout(startId: Int, fgsType: Int) = stopSelf()

    companion object {
        private const val ID = 1
        private const val END_ID = 2
        private const val CHANNEL = "descargas"
        private const val END_CHANNEL = "llegadas"
        private const val CANCEL = "io.github.itlsz.vertiz.CANCEL"

        var onCancel: (() -> Unit)? = null

        /** Android cierra la app si el servicio se para antes de mostrarse. */
        private var starting = false
        private var ended = false

        private fun manager(context: Context) =
            context.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager

        private fun builder(context: Context, channel: String, name: String, importance: Int): Notification.Builder {
            if (Build.VERSION.SDK_INT < Build.VERSION_CODES.O) return Notification.Builder(context)
            manager(context).createNotificationChannel(NotificationChannel(channel, name, importance))
            return Notification.Builder(context, channel)
        }

        private fun openApp(context: Context) = PendingIntent.getActivity(
            context, 0,
            Intent(context, MainActivity::class.java).setFlags(Intent.FLAG_ACTIVITY_SINGLE_TOP),
            PendingIntent.FLAG_IMMUTABLE,
        )

        private fun views(context: Context, layout: Int, title: String, percent: Int, state: String) =
            RemoteViews(context.packageName, layout).apply {
                setTextViewText(R.id.title, title)
                setTextViewText(R.id.percent, if (percent < 0) "···" else "$percent%")
                setTextViewText(R.id.state, state)
                setProgressBar(R.id.progress, 100, percent.coerceAtLeast(0), percent < 0)
            }

        private fun decorate(context: Context, builder: Notification.Builder, title: String, percent: Int, state: String) {
            builder.setSmallIcon(R.drawable.ic_stat_vertiz)
                .setColor(0xFFFFB000.toInt())
                .setContentTitle(title)
                .setContentIntent(openApp(context))
                .setCustomContentView(views(context, R.layout.boleto_corto, title, percent, state))
                .setCustomBigContentView(views(context, R.layout.boleto, title, percent, state))
                .setStyle(Notification.DecoratedCustomViewStyle())
        }

        private fun ticket(context: Context, title: String, percent: Int, waiting: Int): Notification {
            val builder = builder(context, CHANNEL, "Descargas en curso", NotificationManager.IMPORTANCE_LOW)
            val state = when (waiting) {
                0 -> "EN CAMINO"
                1 -> "EN CAMINO · 1 EN ESPERA"
                else -> "EN CAMINO · $waiting EN ESPERA"
            }
            decorate(context, builder, title, percent, state)
            val cancel = PendingIntent.getService(
                context, 1,
                Intent(context, DownloadService::class.java).setAction(CANCEL),
                PendingIntent.FLAG_IMMUTABLE,
            )
            @Suppress("DEPRECATION")
            builder.addAction(0, "Cancelar", cancel)
            return builder.setOngoing(true).setOnlyAlertOnce(true).build()
        }

        fun show(context: Context, title: String, percent: Int, waiting: Int) {
            val intent = Intent(context, DownloadService::class.java)
                .putExtra("title", title)
                .putExtra("percent", percent)
                .putExtra("waiting", waiting)
            try {
                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                    context.startForegroundService(intent)
                } else {
                    context.startService(intent)
                }
                starting = true
                ended = false
            } catch (e: IllegalStateException) {
                // Android no deja empezar el servicio con la app ya oculta.
                android.util.Log.w("Vertiz", "No se pudo mostrar el avance", e)
            }
        }

        /** Quita el avance y, si algo llegó o falló, lo avisa. */
        fun finish(context: Context, title: String?, failed: Boolean) {
            ended = true
            if (!starting) context.stopService(Intent(context, DownloadService::class.java))
            if (title == null) return
            val builder = builder(context, END_CHANNEL, "Descargas terminadas", NotificationManager.IMPORTANCE_DEFAULT)
            decorate(context, builder, title, if (failed) 0 else 100, if (failed) "NO LLEGÓ" else "LLEGÓ")
            manager(context).notify(END_ID, builder.setAutoCancel(true).build())
        }
    }
}
