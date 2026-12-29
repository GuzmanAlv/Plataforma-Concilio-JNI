package pe.jni.dreamrs.concilio_jni_dreamrs

import android.Manifest
import android.content.pm.PackageManager
import android.os.Build
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    private var pending: MethodChannel.Result? = null

    override fun configureFlutterEngine(engine: FlutterEngine) {
        super.configureFlutterEngine(engine)
        MethodChannel(engine.dartExecutor.binaryMessenger, "jni/birthdays").setMethodCallHandler { call, reply ->
            when (call.method) {
                "enable" -> {
                    if (pending != null) return@setMethodCallHandler reply.success(false)
                    BirthdayReceiver.channel(this)
                    if (Build.VERSION.SDK_INT >= 33 &&
                        checkSelfPermission(Manifest.permission.POST_NOTIFICATIONS) != PackageManager.PERMISSION_GRANTED) {
                        pending = reply
                        requestPermissions(arrayOf(Manifest.permission.POST_NOTIFICATIONS), 731)
                    } else reply.success(BirthdayReceiver.allowed(this))
                }
                "sync" -> {
                    val prefs = BirthdayReceiver.prefs(this)
                    val owner = call.argument<String>("owner")!!
                    val enable = call.argument<Boolean>("enable") == true
                    if (!enable && prefs.getString("owner", null) != owner) {
                        BirthdayReceiver.clear(this)
                        reply.success(false)
                    } else if (!BirthdayReceiver.allowed(this)) {
                        BirthdayReceiver.clear(this)
                        reply.success(false)
                    } else {
                        prefs.edit().putString("owner", owner)
                            .putStringSet("dates", call.argument<List<String>>("dates")!!.toSet()).apply()
                        BirthdayReceiver.schedule(this)
                        reply.success(true)
                    }
                }
                "disable" -> { BirthdayReceiver.clear(this); reply.success(false) }
                else -> reply.notImplemented()
            }
        }
    }

    override fun onRequestPermissionsResult(code: Int, permissions: Array<out String>, results: IntArray) {
        super.onRequestPermissionsResult(code, permissions, results)
        if (code == 731) {
            pending?.success(results.firstOrNull() == PackageManager.PERMISSION_GRANTED && BirthdayReceiver.allowed(this))
            pending = null
        }
    }
}
