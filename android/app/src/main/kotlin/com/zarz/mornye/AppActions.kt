package com.zarz.mornye

import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import androidx.core.app.NotificationManagerCompat

/**
 * The buttons of the download notification. Mornye hands them to the app
 * through its app actions channel first; FetchF has no such channel, so a
 * press goes to the service's own queue, as Mornye does when the app is gone.
 */
class WorkControlReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        val app = context.applicationContext
        when (intent.action) {
            ACTION_PAUSE -> withoutApp(app, "pause")
            ACTION_RESUME -> withoutApp(app, "resume")
            ACTION_CANCEL -> withoutApp(app, "cancel")
        }
    }

    /** The service's own queue goes on without the app; a leftover notice opens it. */
    private fun withoutApp(context: Context, control: String) {
        if (DownloadService.ownsQueue) {
            when (control) {
                "pause" -> DownloadService.pauseNativeQueue(context)
                "resume" -> DownloadService.resumeNativeQueue(context)
                else -> DownloadService.cancelNativeQueue(context)
            }
        } else if (control == "resume") {
            DownloadService.showPaused(context, songs = 0)
        } else {
            NotificationManagerCompat.from(context).cancel(DownloadService.DOWNLOAD_RESULT_NOTIFICATION_ID)
        }
    }

    companion object {
        const val ACTION_PAUSE = "com.zarz.mornye.action.DOWNLOADS_PAUSE"
        const val ACTION_RESUME = "com.zarz.mornye.action.DOWNLOADS_RESUME"
        const val ACTION_CANCEL = "com.zarz.mornye.action.DOWNLOADS_CANCEL"
        const val ACTION_CANCEL_WORK = "com.zarz.mornye.action.CANCEL_WORK"
        const val EXTRA_KIND = "kind"
    }
}
