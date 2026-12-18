package com.battlebaxx.keyread

import android.content.Intent
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    companion object {
        private const val INTENT_CHANNEL = "com.battlebaxx.keyread/intent"
        private const val WIDGET_CHANNEL = "com.battlebaxx.keyread/widget"
        private const val EXTRA_WORD = "extra_word"
    }

    private var intentChannel: MethodChannel? = null
    private var pendingWord: String? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        pendingWord = extractWordFromIntent(intent)

        val channel = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, INTENT_CHANNEL)
        channel.setMethodCallHandler { call, result ->
            when (call.method) {
                "getInitialWord" -> {
                    result.success(pendingWord)
                    pendingWord = null
                }
                else -> result.notImplemented()
            }
        }
        intentChannel = channel

        MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            WIDGET_CHANNEL,
        ).setMethodCallHandler { call, result ->
            when (call.method) {
                "updateWotdWidget" -> {
                    val args = call.arguments as? Map<*, *>
                    val word = args?.get("word") as? String ?: ""
                    val chunks = args?.get("chunks") as? String ?: ""
                    val meaning = args?.get("meaning") as? String ?: ""
                    val streak = (args?.get("streak") as? Number)?.toInt() ?: 0
                    KeyReadWotdWidgetProvider.saveAndRefresh(
                        context = this,
                        word = word,
                        chunks = chunks,
                        meaning = meaning,
                        streak = streak,
                    )
                    result.success(null)
                }
                else -> result.notImplemented()
            }
        }
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        setIntent(intent)
        val word = extractWordFromIntent(intent)
        if (word != null) {
            intentChannel?.invokeMethod("onWordIntent", word)
        }
    }

    private fun extractWordFromIntent(intent: Intent?): String? {
        if (intent == null) return null
        val raw = if (intent.action == Intent.ACTION_PROCESS_TEXT) {
            intent.getCharSequenceExtra(Intent.EXTRA_PROCESS_TEXT)?.toString()
        } else {
            intent.getStringExtra(EXTRA_WORD)
        }
        val trimmed = raw?.trim()
        return if (trimmed.isNullOrEmpty()) null else trimmed
    }
}
