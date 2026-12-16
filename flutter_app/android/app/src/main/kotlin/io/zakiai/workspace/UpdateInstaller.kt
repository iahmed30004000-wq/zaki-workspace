package io.zakiai.workspace

import android.content.Context
import android.content.Intent
import android.net.Uri
import android.provider.Settings
import androidx.core.content.FileProvider
import java.io.File

/**
 * THE APP UPDATES ITSELF (`lib/src/update/app_updater.dart`). The Dart side downloads the newest signed file into `cache/updates`, checks its size and
 * SHA-256, then asks here to open it with the system's installer. Android itself only installs it over this app if it is signed with the same key.
 * Only a `.apk` directly inside `cache/updates` is ever handed out.
 */
object UpdateInstaller {
    const val CHANNEL = "io.zakiai.workspace/update"
    private const val DIR = "updates"

    /** `started` · `no_permission` (this app may not install yet: the phone's settings page for it is opened by [openSettings]) · `no_file`. */
    fun install(ctx: Context, path: String): String {
        val dir = File(ctx.cacheDir, DIR).canonicalFile
        val file = File(path).canonicalFile
        if (file.parentFile != dir || !file.isFile || !file.name.endsWith(".apk")) return "no_file"
        if (!ctx.packageManager.canRequestPackageInstalls()) return "no_permission"
        return try {
            val uri = FileProvider.getUriForFile(ctx, ctx.packageName + ".updates", file)
            val intent = Intent(Intent.ACTION_VIEW)
                .setDataAndType(uri, "application/vnd.android.package-archive")
                .addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION or Intent.FLAG_ACTIVITY_NEW_TASK)
            ctx.startActivity(intent)
            "started"
        } catch (e: Exception) {
            "no_file"
        }
    }

    /** The phone's «install unknown apps» page for this app. */
    fun openSettings(ctx: Context) {
        val intent = Intent(Settings.ACTION_MANAGE_UNKNOWN_APP_SOURCES, Uri.parse("package:" + ctx.packageName)).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
        ctx.startActivity(intent)
    }
}
