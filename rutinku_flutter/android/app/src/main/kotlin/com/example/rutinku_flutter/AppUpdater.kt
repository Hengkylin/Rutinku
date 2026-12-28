package com.example.rutinku_flutter

import android.app.Activity
import android.app.PendingIntent
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.content.pm.PackageInfo
import android.content.pm.PackageInstaller
import android.content.pm.PackageManager
import android.net.Uri
import android.os.Build
import android.os.Handler
import android.os.Looper
import android.provider.Settings
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import java.io.File
import java.io.IOException
import java.util.concurrent.Executors

/**
 * Sisi Android dari `lib/services/app_updater.dart`: izin memasang aplikasi,
 * pemeriksaan APK, dan pemasangan lewat PackageInstaller. Pengguna selalu
 * melihat dialog konfirmasi Android; tidak ada pemasangan diam-diam.
 */
class AppUpdater(
    private val activity: Activity,
    messenger: BinaryMessenger,
) : MethodChannel.MethodCallHandler {

    private val channel = MethodChannel(messenger, CHANNEL)
    private val main = Handler(Looper.getMainLooper())

    // Membaca dan menyalin APK puluhan MB tidak boleh menahan layar.
    private val io = Executors.newSingleThreadExecutor()

    private var permissionResult: MethodChannel.Result? = null
    private var installResult: MethodChannel.Result? = null

    // Kabar dari sesi pemasangan lama diabaikan.
    @Volatile
    private var activeSession = NO_SESSION

    init {
        channel.setMethodCallHandler(this)
        UpdateInstallReceiver.listener = ::onInstallStatus
    }

    fun dispose() {
        channel.setMethodCallHandler(null)
        UpdateInstallReceiver.listener = null
        io.shutdown()
    }

    override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        when (call.method) {
            "canInstall" -> result.success(canInstall())
            "requestPermission" -> requestPermission(result)
            "inspect" -> inspect(call.argument<String>("path")!!, result)
            "install" -> install(call.argument<String>("path")!!, result)
            else -> result.notImplemented()
        }
    }

    // Sebelum Android 8 izinnya berlaku untuk seluruh HP dan ditanyakan
    // sendiri oleh pemasang Android.
    private fun canInstall(): Boolean =
        Build.VERSION.SDK_INT < Build.VERSION_CODES.O ||
            activity.packageManager.canRequestPackageInstalls()

    private fun requestPermission(result: MethodChannel.Result) {
        if (canInstall()) {
            result.success(true)
            return
        }
        permissionResult?.success(false)
        permissionResult = result
        val settings = Intent(
            Settings.ACTION_MANAGE_UNKNOWN_APP_SOURCES,
            Uri.parse("package:${activity.packageName}"),
        )
        try {
            activity.startActivityForResult(settings, PERMISSION_REQUEST)
        } catch (e: RuntimeException) {
            permissionResult = null
            result.error("settings_unavailable", e.message, null)
        }
    }

    /** `true` jika hasil ini milik permintaan izin pemasangan. */
    fun onActivityResult(requestCode: Int): Boolean {
        if (requestCode != PERMISSION_REQUEST) return false
        permissionResult?.success(canInstall())
        permissionResult = null
        return true
    }

    private fun inspect(path: String, result: MethodChannel.Result) {
        io.execute {
            try {
                val info = readApk(path)
                main.post { result.success(info) }
            } catch (e: Exception) {
                main.post { result.error("inspect_failed", e.message, null) }
            }
        }
    }

    // GET_SIGNATURES sudah usang, tetapi GET_SIGNING_CERTIFICATES tidak
    // mengisi tanda tangan berkas APK di Android 9.
    @Suppress("DEPRECATION")
    private fun readApk(path: String): Map<String, Any?>? {
        val packages = activity.packageManager
        val apk = packages.getPackageArchiveInfo(path, PackageManager.GET_SIGNATURES)
            ?: return null
        val installed =
            packages.getPackageInfo(activity.packageName, PackageManager.GET_SIGNATURES)
        val apkSigners = signers(apk)
        val installedSigners = signers(installed)
        val sameSignature =
            if (apkSigners.isEmpty() || installedSigners.isEmpty()) null
            else apkSigners == installedSigners
        return mapOf(
            "packageName" to apk.packageName,
            "installedPackageName" to installed.packageName,
            "versionName" to apk.versionName,
            "versionCode" to versionCode(apk),
            "installedVersionCode" to versionCode(installed),
            "minSdk" to apk.applicationInfo?.minSdkVersion,
            "deviceSdk" to Build.VERSION.SDK_INT,
            "sameSignature" to sameSignature,
        )
    }

    @Suppress("DEPRECATION")
    private fun signers(info: PackageInfo): Set<String> =
        info.signatures?.map { it.toCharsString() }?.toSet() ?: emptySet()

    @Suppress("DEPRECATION")
    private fun versionCode(info: PackageInfo): Long =
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.P) info.longVersionCode
        else info.versionCode.toLong()

    private fun install(path: String, result: MethodChannel.Result) {
        finishInstall("cancelled", "Digantikan permintaan baru")
        installResult = result
        io.execute {
            try {
                commitSession(File(path))
            } catch (e: Exception) {
                val status = if (e is IOException) "storage" else "failed"
                main.post { if (installResult === result) finishInstall(status, e.message) }
            }
        }
    }

    private fun commitSession(apk: File) {
        val installer = activity.packageManager.packageInstaller
        // Sesi yang tidak selesai menyimpan salinan APK di penyimpanan HP.
        activeSession = NO_SESSION
        for (old in installer.mySessions) {
            try {
                installer.abandonSession(old.sessionId)
            } catch (e: SecurityException) {
                // Sesi itu sudah berakhir.
            }
        }

        val params = PackageInstaller.SessionParams(
            PackageInstaller.SessionParams.MODE_FULL_INSTALL,
        )
        params.setAppPackageName(activity.packageName)
        params.setSize(apk.length())
        val sessionId = installer.createSession(params)
        activeSession = sessionId

        installer.openSession(sessionId).use { session ->
            session.openWrite("rutinku.apk", 0, apk.length()).use { output ->
                apk.inputStream().use { it.copyTo(output) }
                session.fsync(output)
            }
            // Android mengisi status ke dalam intent ini, jadi harus MUTABLE.
            // Tujuannya eksplisit, tidak bisa dibelokkan ke aplikasi lain.
            val mutable =
                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) PendingIntent.FLAG_MUTABLE
                else 0
            val status = PendingIntent.getBroadcast(
                activity,
                sessionId,
                Intent(activity, UpdateInstallReceiver::class.java),
                PendingIntent.FLAG_UPDATE_CURRENT or mutable,
            )
            session.commit(status.intentSender)
        }
    }

    private fun onInstallStatus(intent: Intent) {
        val sessionId = intent.getIntExtra(PackageInstaller.EXTRA_SESSION_ID, NO_SESSION)
        if (sessionId != activeSession) return

        val message = intent.getStringExtra(PackageInstaller.EXTRA_STATUS_MESSAGE)
        val status = intent.getIntExtra(
            PackageInstaller.EXTRA_STATUS,
            PackageInstaller.STATUS_FAILURE,
        )
        when (status) {
            PackageInstaller.STATUS_PENDING_USER_ACTION -> showConfirmation(intent)
            PackageInstaller.STATUS_SUCCESS -> finishInstall("success", message)
            PackageInstaller.STATUS_FAILURE_ABORTED -> finishInstall("cancelled", message)
            PackageInstaller.STATUS_FAILURE_BLOCKED -> finishInstall("blocked", message)
            PackageInstaller.STATUS_FAILURE_CONFLICT -> finishInstall("conflict", message)
            PackageInstaller.STATUS_FAILURE_INCOMPATIBLE -> finishInstall("incompatible", message)
            PackageInstaller.STATUS_FAILURE_INVALID -> finishInstall("invalid", message)
            PackageInstaller.STATUS_FAILURE_STORAGE -> finishInstall("storage", message)
            else -> finishInstall("failed", message)
        }
    }

    @Suppress("DEPRECATION")
    private fun showConfirmation(intent: Intent) {
        val confirmation = intent.getParcelableExtra<Intent>(Intent.EXTRA_INTENT)
        if (confirmation == null) {
            finishInstall("failed", "Dialog konfirmasi Android tidak tersedia")
            return
        }
        try {
            activity.startActivity(confirmation)
        } catch (e: RuntimeException) {
            finishInstall("failed", e.message)
        }
    }

    private fun finishInstall(status: String, message: String?) {
        installResult?.success(mapOf("status" to status, "message" to message))
        installResult = null
    }

    private companion object {
        const val CHANNEL = "rutinku/app_update"
        const val PERMISSION_REQUEST = 21077
        const val NO_SESSION = -1
    }
}

/** Menerima status pemasangan dari Android (tidak diekspor ke aplikasi lain). */
class UpdateInstallReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        listener?.invoke(intent)
    }

    companion object {
        var listener: ((Intent) -> Unit)? = null
    }
}
