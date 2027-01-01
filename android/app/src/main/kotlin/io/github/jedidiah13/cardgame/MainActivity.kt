package io.github.jedidiah13.cardgame

import android.media.AudioAttributes
import android.media.SoundPool
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    private var pool: SoundPool? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        // SoundPool doesn't take audio focus, so music keeps playing.
        val pool = SoundPool.Builder()
            .setMaxStreams(4)
            .setAudioAttributes(
                AudioAttributes.Builder()
                    .setUsage(AudioAttributes.USAGE_GAME)
                    .setContentType(AudioAttributes.CONTENT_TYPE_SONIFICATION)
                    .build()
            )
            .build()
        this.pool = pool
        val sounds = mapOf(
            "place" to R.raw.place,
            "draw" to R.raw.draw,
            "home" to R.raw.home,
            "deal" to R.raw.deal,
            "win" to R.raw.win,
        ).mapValues { pool.load(this, it.value, 1) }

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "cardgame/sounds")
            .setMethodCallHandler { call, result ->
                val sound = sounds[call.arguments]
                if (call.method != "play" || sound == null) {
                    result.notImplemented()
                } else {
                    pool.play(sound, 0.7f, 0.7f, 1, 0, 1f)
                    result.success(null)
                }
            }
    }

    override fun onDestroy() {
        pool?.release()
        pool = null
        super.onDestroy()
    }
}
