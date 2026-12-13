package com.winjay.xingzhi

import android.app.Activity
import android.content.Intent
import android.content.pm.PackageInfo
import android.content.pm.PackageManager
import android.net.Uri
import android.os.Build
import android.provider.Settings
import androidx.core.content.FileProvider
import androidx.core.content.pm.PackageInfoCompat
import java.io.File
import java.security.MessageDigest

class UpdateFileProvider : FileProvider()

internal class UpdateInstaller(private val activity: Activity) {
    private val packages get() = activity.packageManager

    fun canInstall(): Boolean = Build.VERSION.SDK_INT < Build.VERSION_CODES.O ||
        packages.canRequestPackageInstalls()

    // Flutter's systemTemp can be code_cache. Keep shared files under a single
    // private cache subtree instead, matching res/xml/update_paths.xml.
    fun directory(): File {
        val root = File(activity.cacheDir.canonicalFile, "xingzhi-updates")
        check(root == root.canonicalFile && (root.isDirectory || root.mkdir()))
        return root
    }

    @Suppress("DEPRECATION")
    fun verify(arguments: Any?): File {
        require(arguments is Map<*, *>)
        val path = arguments["path"]
        val version = arguments["version"]
        val code = arguments["code"]
        val sha256 = arguments["sha256"]
        require(path is String && version is String && version.length in 1..32)
        require(code is Int && code in 1..2100000000)
        require(sha256 is String && sha256.matches(Regex("[0-9a-f]{64}")))

        val apk = File(path)
        val parent = requireNotNull(apk.parentFile)
        require(apk.isAbsolute && apk.name == "update.apk" && apk == apk.canonicalFile)
        require(parent.parentFile == directory() && parent.name.matches(Regex("xingzhi-update-[A-Za-z0-9_-]+")))
        require(apk.isFile && apk.length() in 1L..64L * 1024 * 1024)
        val hash = MessageDigest.getInstance("SHA-256")
        apk.inputStream().use { input ->
            val buffer = ByteArray(64 * 1024)
            while (true) {
                val count = input.read(buffer)
                if (count < 0) break
                hash.update(buffer, 0, count)
            }
        }
        require(hash.digest().joinToString("") { "%02x".format(it) } == sha256)

        val flags = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.P) {
            PackageManager.GET_SIGNING_CERTIFICATES
        } else {
            PackageManager.GET_SIGNATURES
        }
        val next = requireNotNull(packages.getPackageArchiveInfo(apk.path, flags))
        require(next.packageName == activity.packageName && next.versionName == version)
        val current = packages.getPackageInfo(activity.packageName, flags)
        require(PackageInfoCompat.getLongVersionCode(next) == code.toLong())
        require(code.toLong() > PackageInfoCompat.getLongVersionCode(current))
        require(compatibleSigner(current, next))
        return apk
    }

    @Suppress("DEPRECATION")
    private fun compatibleSigner(current: PackageInfo, next: PackageInfo): Boolean {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.P) {
            // Accept a forward rotation, never just a shared past signer.
            val installed = current.signingInfo?.apkContentsSigners?.singleOrNull() ?: return false
            return next.signingInfo?.signingCertificateHistory?.contains(installed) == true
        }
        val installed = current.signatures?.singleOrNull() ?: return false
        return next.signatures?.singleOrNull() == installed
    }

    @Suppress("DEPRECATION")
    fun launch(apk: File): String {
        check(!activity.isFinishing && !activity.isDestroyed)
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O && !canInstall()) {
            val source = Uri.parse("package:${activity.packageName}")
            activity.startActivity(Intent(Settings.ACTION_MANAGE_UNKNOWN_APP_SOURCES, source))
            return "permission"
        }
        val uri = FileProvider.getUriForFile(activity, "${activity.packageName}.updates", apk)
        val intent = Intent(Intent.ACTION_VIEW)
            .setDataAndType(uri, "application/vnd.android.package-archive")
            .addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
        val installer = packages.queryIntentActivities(
            intent, PackageManager.MATCH_DEFAULT_ONLY or PackageManager.MATCH_SYSTEM_ONLY,
        ).first().activityInfo
        activity.startActivity(intent.setClassName(installer.packageName, installer.name))
        return "installer"
    }
}
