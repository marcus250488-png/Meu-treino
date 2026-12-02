package com.marcus.treino_app

import android.content.Context
import android.content.Intent
import android.hardware.Sensor
import android.hardware.SensorEvent
import android.hardware.SensorEventListener
import android.hardware.SensorManager
import android.os.Build
import android.view.WindowManager
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.EventChannel
import io.flutter.plugin.common.MethodChannel
import kotlin.math.acos
import kotlin.math.abs
import kotlin.math.sqrt

class MainActivity : FlutterActivity() {
    private var nivelListener: SensorEventListener? = null

    private fun pararNivel() {
        val sm = getSystemService(Context.SENSOR_SERVICE) as? SensorManager
        nivelListener?.let { sm?.unregisterListener(it) }
        nivelListener = null
    }

    override fun onDestroy() {
        pararNivel()
        super.onDestroy()
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        // Nível do banco: envia a inclinação (graus) do celular deitado sobre o banco.
        // 0 = celular plano (banco reto); aumenta conforme o encosto inclina.
        EventChannel(flutterEngine.dartExecutor.binaryMessenger, "meutreino/nivel")
            .setStreamHandler(object : EventChannel.StreamHandler {
                override fun onListen(args: Any?, sink: EventChannel.EventSink?) {
                    val sm = getSystemService(Context.SENSOR_SERVICE) as SensorManager
                    val sensor = sm.getDefaultSensor(Sensor.TYPE_GRAVITY)
                        ?: sm.getDefaultSensor(Sensor.TYPE_ACCELEROMETER)
                    if (sensor == null) {
                        sink?.error("SEM_SENSOR", "Este celular não tem sensor de inclinação.", null)
                        return
                    }
                    pararNivel()
                    val l = object : SensorEventListener {
                        override fun onSensorChanged(e: SensorEvent) {
                            val x = e.values[0].toDouble()
                            val y = e.values[1].toDouble()
                            val z = e.values[2].toDouble()
                            val g = sqrt(x * x + y * y + z * z)
                            if (g < 1.0) return
                            val c = (abs(z) / g).coerceIn(0.0, 1.0)
                            sink?.success(Math.toDegrees(acos(c)))
                        }
                        override fun onAccuracyChanged(s: Sensor?, a: Int) {}
                    }
                    nivelListener = l
                    sm.registerListener(l, sensor, SensorManager.SENSOR_DELAY_UI)
                }
                override fun onCancel(args: Any?) { pararNivel() }
            })
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "meutreino/tela")
            .setMethodCallHandler { call, result ->
                if (call.method == "manterTela") {
                    val ligar = call.arguments as? Boolean ?: false
                    if (ligar) window.addFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON)
                    else window.clearFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON)
                    result.success(null)
                } else result.notImplemented()
            }
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "meutreino/sono")
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "iniciar" -> {
                        val i = Intent(this, SonoSensorService::class.java).setAction(SonoSensorService.ACTION_START)
                        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) startForegroundService(i) else startService(i)
                        result.success(SonoSensorService.status(this))
                    }
                    "parar" -> {
                        startService(Intent(this, SonoSensorService::class.java).setAction(SonoSensorService.ACTION_STOP))
                        result.success(SonoSensorService.status(this))
                    }
                    "status" -> result.success(SonoSensorService.status(this))
                    else -> result.notImplemented()
                }
            }
    }
}
