package com.revfox.revfox_flutter_example

import android.content.Context
import android.util.Log
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        registerHarness(flutterEngine)
    }

    /**
     * What the Dart harness needs natively: logging under the same tag as the
     * native sample, and wiping the SDK's storage, which it has no API for.
     */
    private fun registerHarness(engine: FlutterEngine) {
        MethodChannel(engine.dartExecutor.binaryMessenger, "com.revfox.example/harness")
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "resetLocalState" -> {
                        resetLocalState()
                        result.success(null)
                    }
                    "log" -> {
                        val message = call.argument<String>("message").orEmpty()
                        when (call.argument<String>("level")) {
                            "error" -> Log.e(TAG, message)
                            "warn" -> Log.w(TAG, message)
                            else -> Log.i(TAG, message)
                        }
                        result.success(null)
                    }
                    else -> result.notImplemented()
                }
            }
    }

    /**
     * Wipes what the SDK persists, so an anonymous first launch can be
     * reproduced without reinstalling the app.
     */
    private fun resetLocalState() {
        applicationContext
            .getSharedPreferences(SDK_PREFERENCES, Context.MODE_PRIVATE)
            .edit()
            .clear()
            .commit()
    }

    private companion object {
        const val TAG = "RevFoxExample"

        /** Where the SDK keeps everything it stores. */
        const val SDK_PREFERENCES = "com.revfox.sdk"
    }
}
