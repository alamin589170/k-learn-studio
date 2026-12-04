package com.klearn.k_learn_studio

import android.content.Intent
import android.net.Uri
import android.os.Build
import android.provider.Settings
import android.net.Uri as AndroidUri
import androidx.core.content.FileProvider
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.File

class MainActivity : FlutterActivity() {
    private var sharedKind: String? = null
    private var sharedPath: String? = null
    private var sharedText: String? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        handleIntent(intent)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "klearn/share")
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "getShared" -> {
                        if (sharedKind == null) result.success(null)
                        else result.success(
                            mapOf(
                                "kind" to sharedKind,
                                "path" to sharedPath,
                                "text" to sharedText
                            )
                        )
                    }
                    "shareText" -> {
                        val text = call.argument<String>("text") ?: ""
                        val send = Intent(Intent.ACTION_SEND).apply {
                            type = "text/plain"
                            putExtra(Intent.EXTRA_TEXT, text)
                        }
                        startActivity(Intent.createChooser(send, "K-Learn Studio শেয়ার করুন"))
                        result.success(null)
                    }
                    "openAppSettings" -> {
                        try {
                            val i = Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS)
                            i.data = AndroidUri.parse("package:" + packageName)
                            startActivity(i)
                        } catch (e: Exception) {
                            try {
                                startActivity(Intent(Settings.ACTION_SETTINGS))
                            } catch (e2: Exception) {
                            }
                        }
                        result.success(null)
                    }
                    "canInstall" -> {
                        result.success(
                            Build.VERSION.SDK_INT < 26 ||
                                packageManager.canRequestPackageInstalls()
                        )
                    }
                    "installApk" -> {
                        val path = call.argument<String>("path") ?: ""
                        try {
                            if (Build.VERSION.SDK_INT >= 26 &&
                                !packageManager.canRequestPackageInstalls()
                            ) {
                                result.success("needPermission")
                            } else {
                                val file = File(path)
                                val uri = FileProvider.getUriForFile(
                                    this, packageName + ".fileprovider", file
                                )
                                val i = Intent(Intent.ACTION_VIEW).apply {
                                    setDataAndType(
                                        uri,
                                        "application/vnd.android.package-archive"
                                    )
                                    addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
                                    addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                                }
                                startActivity(i)
                                result.success("ok")
                            }
                        } catch (e: Exception) {
                            result.success("error:" + (e.message ?: e.javaClass.simpleName))
                        }
                    }
                    "openInstallSettings" -> {
                        try {
                            val i = Intent(
                                Settings.ACTION_MANAGE_UNKNOWN_APP_SOURCES
                            )
                            i.data = AndroidUri.parse("package:" + packageName)
                            startActivity(i)
                        } catch (e: Exception) {
                            try {
                                startActivity(Intent(Settings.ACTION_SETTINGS))
                            } catch (e2: Exception) {
                            }
                        }
                        result.success(null)
                    }
                    "getAbi" -> {
                        result.success(Build.SUPPORTED_ABIS.firstOrNull() ?: "arm64-v8a")
                    }
                    "openVoiceSettings" -> {
                        try {
                            startActivity(Intent(Settings.ACTION_VOICE_INPUT_SETTINGS))
                        } catch (e: Exception) {
                            try {
                                startActivity(Intent(Settings.ACTION_SETTINGS))
                            } catch (e2: Exception) {
                            }
                        }
                        result.success(null)
                    }
                    "openTtsSettings" -> {
                        try {
                            startActivity(Intent("com.android.settings.TTS_SETTINGS"))
                        } catch (e: Exception) {
                            try {
                                startActivity(Intent(Settings.ACTION_SETTINGS))
                            } catch (e2: Exception) {
                            }
                        }
                        result.success(null)
                    }
                    "clearShared" -> {
                        sharedKind = null
                        sharedPath = null
                        sharedText = null
                        result.success(null)
                    }
                    else -> result.notImplemented()
                }
            }
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        setIntent(intent)
        handleIntent(intent)
    }

    private fun handleIntent(intent: Intent?) {
        if (intent == null || intent.action != Intent.ACTION_SEND) return
        val type = intent.type ?: return
        if (type.startsWith("image/")) {
            val uri: Uri? = if (Build.VERSION.SDK_INT >= 33) {
                intent.getParcelableExtra(Intent.EXTRA_STREAM, Uri::class.java)
            } else {
                @Suppress("DEPRECATION")
                intent.getParcelableExtra(Intent.EXTRA_STREAM)
            }
            if (uri != null) {
                try {
                    val f = File(cacheDir, "shared_pending.jpg")
                    contentResolver.openInputStream(uri)?.use { input ->
                        f.outputStream().use { input.copyTo(it) }
                    }
                    sharedKind = "image"
                    sharedPath = f.absolutePath
                    sharedText = null
                } catch (e: Exception) {
                }
            }
        } else if (type.startsWith("text/")) {
            val t = intent.getStringExtra(Intent.EXTRA_TEXT)
            if (!t.isNullOrBlank()) {
                sharedKind = "text"
                sharedText = t
                sharedPath = null
            }
        }
    }
}
