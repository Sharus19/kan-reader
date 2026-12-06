package ca.afflu.kan

import android.content.Context
import android.content.Intent
import android.content.IntentFilter
import android.os.BatteryManager
import android.os.Build
import java.io.File
import java.text.SimpleDateFormat
import java.util.Date
import java.util.Locale

/**
 * Phase 0 measurements, one CSV row per read. Nothing leaves the phone:
 * a tester shares the file by hand with the "Share log" button.
 * No photos and no recognised text are stored, only timings and counts.
 */
class PhaseLog(private val ctx: Context) {

    val file: File = File(ctx.getExternalFilesDir(null) ?: ctx.filesDir, "kan-phase0-log.csv")

    init {
        if (!file.exists()) {
            file.writeText("time,phone,android,event,lang,aim_ms,capture_ms,ocr_ms,total_ms,chars,confidence,outcome,battery_pct,battery_temp_c\n")
        }
    }

    fun write(
        event: String,
        lang: Lang,
        aimMs: Long = 0,
        captureMs: Long = 0,
        ocrMs: Long = 0,
        totalMs: Long = 0,
        chars: Int = 0,
        confidence: Int = 0,
        outcome: String = "",
    ) {
        val (pct, temp) = battery()
        val time = SimpleDateFormat("yyyy-MM-dd HH:mm:ss", Locale.US).format(Date())
        val phone = "${Build.MANUFACTURER} ${Build.MODEL}".replace(",", " ")
        file.appendText("$time,$phone,${Build.VERSION.RELEASE},$event,${lang.tess},$aimMs,$captureMs,$ocrMs,$totalMs,$chars,$confidence,$outcome,$pct,$temp\n")
    }

    private fun battery(): Pair<Int, Double> {
        val i = ctx.registerReceiver(null, IntentFilter(Intent.ACTION_BATTERY_CHANGED))
        val level = i?.getIntExtra(BatteryManager.EXTRA_LEVEL, -1) ?: -1
        val scale = i?.getIntExtra(BatteryManager.EXTRA_SCALE, 100) ?: 100
        val temp = (i?.getIntExtra(BatteryManager.EXTRA_TEMPERATURE, 0) ?: 0) / 10.0
        return Pair(if (level >= 0) level * 100 / scale else -1, temp)
    }
}
