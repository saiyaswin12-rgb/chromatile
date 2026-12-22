package com.chromatilestudio.chromatile

import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.content.IntentFilter
import android.media.AudioManager
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

/**
 * Tells the AudioService when the phone is on silent or vibrate (BUILD_PLAN
 * §5): Android plays game audio in those modes unless the app mutes itself.
 */
class MainActivity : FlutterActivity() {
    private var channel: MethodChannel? = null
    private var receiver: BroadcastReceiver? = null

    private fun isSilent(): Boolean {
        val audio = getSystemService(Context.AUDIO_SERVICE) as AudioManager
        return audio.ringerMode != AudioManager.RINGER_MODE_NORMAL
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        // The volume keys change the game's volume, also while nothing plays.
        volumeControlStream = AudioManager.STREAM_MUSIC
        val device = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "chromatile/device_audio")
        device.setMethodCallHandler { call, result ->
            if (call.method == "isSilent") result.success(isSilent()) else result.notImplemented()
        }
        channel = device
        val onRinger = object : BroadcastReceiver() {
            override fun onReceive(context: Context, intent: Intent) {
                channel?.invokeMethod("silentChanged", isSilent())
            }
        }
        registerReceiver(onRinger, IntentFilter(AudioManager.RINGER_MODE_CHANGED_ACTION))
        receiver = onRinger
    }

    override fun cleanUpFlutterEngine(flutterEngine: FlutterEngine) {
        receiver?.let { unregisterReceiver(it) }
        receiver = null
        channel?.setMethodCallHandler(null)
        channel = null
        super.cleanUpFlutterEngine(flutterEngine)
    }
}
