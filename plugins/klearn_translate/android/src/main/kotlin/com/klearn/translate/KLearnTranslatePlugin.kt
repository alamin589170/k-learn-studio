package com.klearn.translate

import android.content.Context
import com.google.mlkit.common.MlKit
import com.google.mlkit.common.model.DownloadConditions
import com.google.mlkit.common.model.RemoteModelManager
import com.google.mlkit.nl.translate.TranslateLanguage
import com.google.mlkit.nl.translate.TranslateRemoteModel
import com.google.mlkit.nl.translate.Translation
import com.google.mlkit.nl.translate.Translator
import com.google.mlkit.nl.translate.TranslatorOptions
import io.flutter.embedding.engine.plugins.FlutterPlugin
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel

/**
 * Own ML Kit translation channel, replacing google_mlkit_translation.
 *
 * That plugin constructed its handler (and RemoteModelManager) inside
 * onAttachedToEngine; when that threw on the user's phone the handler was
 * never registered and every call failed with MissingPluginException.
 * Here attach only registers the channel; ML Kit is initialized lazily
 * inside each call, inside try/catch, and failures are returned with
 * their real message.
 */
class KLearnTranslatePlugin : FlutterPlugin, MethodChannel.MethodCallHandler {
    private lateinit var channel: MethodChannel
    private var appContext: Context? = null
    private val translators = mutableMapOf<String, Translator>()

    override fun onAttachedToEngine(binding: FlutterPlugin.FlutterPluginBinding) {
        appContext = binding.applicationContext
        channel = MethodChannel(binding.binaryMessenger, "klearn/translate")
        channel.setMethodCallHandler(this)
    }

    override fun onDetachedFromEngine(binding: FlutterPlugin.FlutterPluginBinding) {
        channel.setMethodCallHandler(null)
        translators.values.forEach { runCatching { it.close() } }
        translators.clear()
    }

    private fun ensureInit() {
        val ctx = appContext ?: return
        // MlKitInitProvider normally does this; if it did not run (or threw),
        // initialize explicitly. Throws if already initialized: ignore.
        runCatching { MlKit.initialize(ctx) }
    }

    private fun translator(source: String, target: String): Translator {
        return translators.getOrPut("$source-$target") {
            Translation.getClient(
                TranslatorOptions.Builder()
                    .setSourceLanguage(source)
                    .setTargetLanguage(target)
                    .build()
            )
        }
    }

    override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        try {
            ensureInit()
            when (call.method) {
                "checkModel" -> checkModel(call, result)
                "downloadModels" -> downloadModels(result)
                "deleteModels" -> deleteModels(result)
                "translate" -> translate(call, result)
                else -> result.notImplemented()
            }
        } catch (e: Exception) {
            result.error("mlkit_error", e.message ?: e.javaClass.simpleName, null)
        }
    }

    private fun checkModel(call: MethodCall, result: MethodChannel.Result) {
        val model = call.argument<String>("model") ?: run {
            result.success(false)
            return
        }
        try {
            RemoteModelManager.getInstance()
                .isModelDownloaded(TranslateRemoteModel.Builder(model).build())
                .addOnSuccessListener { result.success(it) }
                .addOnFailureListener { result.success(false) }
        } catch (e: Exception) {
            // Not downloaded / ML Kit unavailable: report false, not an error,
            // so the UI offers the download button.
            result.success(false)
        }
    }

    private fun downloadModels(result: MethodChannel.Result) {
        // downloadModelIfNeeded on one direction fetches both the Korean
        // and Bengali models. No Wi-Fi requirement (mobile data allowed).
        val conditions = DownloadConditions.Builder().build()
        translator(TranslateLanguage.KOREAN, TranslateLanguage.BENGALI)
            .downloadModelIfNeeded(conditions)
            .addOnSuccessListener { result.success(true) }
            .addOnFailureListener { e ->
                result.error(
                    "download_failed",
                    e.message ?: e.javaClass.simpleName,
                    null
                )
            }
    }

    private fun deleteModels(result: MethodChannel.Result) {
        try {
            val manager = RemoteModelManager.getInstance()
            val ko = TranslateRemoteModel.Builder(TranslateLanguage.KOREAN).build()
            val bn = TranslateRemoteModel.Builder(TranslateLanguage.BENGALI).build()
            manager.deleteDownloadedModel(ko)
                .addOnCompleteListener {
                    manager.deleteDownloadedModel(bn)
                        .addOnCompleteListener { result.success(true) }
                }
        } catch (e: Exception) {
            result.success(false)
        }
    }

    private fun translate(call: MethodCall, result: MethodChannel.Result) {
        val text = call.argument<String>("text") ?: run {
            result.success("")
            return
        }
        val source = call.argument<String>("source") ?: TranslateLanguage.KOREAN
        val target = call.argument<String>("target") ?: TranslateLanguage.BENGALI
        val t = translator(source, target)
        t.downloadModelIfNeeded()
            .addOnSuccessListener {
                t.translate(text)
                    .addOnSuccessListener { result.success(it) }
                    .addOnFailureListener { e ->
                        result.error(
                            "translate_failed",
                            e.message ?: e.javaClass.simpleName,
                            null
                        )
                    }
            }
            .addOnFailureListener { e ->
                result.error(
                    "download_failed",
                    e.message ?: e.javaClass.simpleName,
                    null
                )
            }
    }
}
