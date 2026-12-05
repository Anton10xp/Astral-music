package br.local.minha_musica

import android.os.StatFs
import com.ryanheise.audioservice.AudioServiceActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : AudioServiceActivity() {
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "br.local.minha_musica/storage")
            .setMethodCallHandler { call, result ->
                if (call.method == "freeBytes") result.success(StatFs(filesDir.absolutePath).availableBytes)
                else result.notImplemented()
            }
    }
}
