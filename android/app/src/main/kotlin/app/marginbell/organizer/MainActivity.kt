package app.marginbell.organizer

import io.flutter.embedding.android.FlutterActivity

class MainActivity : FlutterActivity() {
    private var widgetBridge: io.flutter.plugin.common.MethodChannel? = null

    override fun onResume() {
        super.onResume()
        widgetBridge?.invokeMethod("resume", null)
    }

    override fun cleanUpFlutterEngine(flutterEngine: io.flutter.embedding.engine.FlutterEngine) {
        widgetBridge?.setMethodCallHandler(null)
        widgetBridge = null
        super.cleanUpFlutterEngine(flutterEngine)
    }

    override fun configureFlutterEngine(flutterEngine: io.flutter.embedding.engine.FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        val bridge = io.flutter.plugin.common.MethodChannel(flutterEngine.dartExecutor.binaryMessenger,
            "app.marginbell.organizer/home_widget")
        widgetBridge = bridge
        bridge.setMethodCallHandler { call, result ->
            when (call.method) {
                "pending" -> result.success(NextUpWidget.pending(this, call.arguments as String).toList())
                "ack" -> {
                    NextUpWidget.ack(this, call.argument<String>("owner")!!, call.argument<String>("id")!!)
                    result.success(null)
                }
                "pin" -> result.success(NextUpWidget.pin(this))
                "update" -> {
                    val data = call.arguments as? String
                    if (data == null) result.error("payload", "Expected agenda JSON", null)
                    else {
                        NextUpWidget.save(this, data)
                        result.success(null)
                    }
                }
                else -> result.notImplemented()
            }
        }
    }
}
