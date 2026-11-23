package com.usbladk.usbladk

import android.app.PendingIntent
import android.content.Context
import android.content.Intent
import android.hardware.usb.UsbManager
import android.os.Build
import android.os.Bundle
import android.os.Handler
import android.os.Looper
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import me.jahnen.libaums.core.UsbMassStorageDevice
import me.jahnen.libaums.core.driver.BlockDeviceDriver
import java.io.File
import java.io.FileInputStream
import java.nio.ByteBuffer

class MainActivity : FlutterActivity() {
    private val channelName = "com.usbladk/usb"
    private val handler = Handler(Looper.getMainLooper())
    private lateinit var channel: MethodChannel

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        channel = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, channelName)
        channel.setMethodCallHandler { call, result ->
            when (call.method) {
                "listUsb" -> Thread { listUsb(result) }.start()
                "writeUsb" -> {
                    val path = call.argument<String>("image")
                    val id = call.argument<String>("deviceId")
                    val size = call.argument<Number>("imageSize")?.toLong()
                    if (path == null || id == null || size == null) {
                        result.error("ARGUMENTS", "Argumentos incompletos.", null)
                    } else {
                        Thread { writeUsb(path, id, size, result) }.start()
                    }
                }
                else -> result.notImplemented()
            }
        }
    }

    private fun usbManager(): UsbManager =
        getSystemService(Context.USB_SERVICE) as UsbManager

    private fun askPermission(device: android.hardware.usb.UsbDevice) {
        val intent = Intent("com.usbladk.USB_PERMISSION").setPackage(packageName)
        val flags = PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        usbManager().requestPermission(device, PendingIntent.getBroadcast(this, 0, intent, flags))
    }

    // libaums 0.10.0 keeps its raw block driver private. The public
    // partitions API would offset writes and corrupt the target partition
    // rather than write an ISO's partition table. Use a guarded lookup here.
    // This experimental backend must still be tested with real OTG hardware.
    private fun rawBlockDriver(device: UsbMassStorageDevice): BlockDeviceDriver {
        val field = device.javaClass.declaredFields.firstOrNull {
            BlockDeviceDriver::class.java.isAssignableFrom(it.type)
        } ?: throw IllegalStateException(
            "Esta versión de libaums no ofrece un controlador de bloques raw."
        )
        field.isAccessible = true
        return field.get(device) as? BlockDeviceDriver
            ?: throw IllegalStateException("El controlador USB aún no está inicializado.")
    }

    private fun listUsb(result: MethodChannel.Result) {
        try {
            val manager = usbManager()
            val list = UsbMassStorageDevice.getMassStorageDevices(this).map { dev ->
                val device = dev.usbDevice
                var bytes = 0L
                if (manager.hasPermission(device)) {
                    try {
                        dev.init()
                        val block = rawBlockDriver(dev)
                        bytes = block.blocks * block.blockSize.toLong()
                    } catch (_: Exception) {
                        // Unsupported USB controllers stay visible with size 0.
                    } finally {
                        try { dev.close() } catch (_: Exception) { }
                    }
                } else {
                    askPermission(device)
                }
                mapOf(
                    "id" to device.deviceName,
                    "name" to ("USB " + device.vendorId.toString(16)
                        + ":" + device.productId.toString(16)),
                    "size" to bytes,
                )
            }
            handler.post { result.success(list) }
        } catch (e: Exception) {
            handler.post { result.error("USB_LIST", e.message, null) }
        }
    }

    private fun writeUsb(path: String, id: String, imageSize: Long, result: MethodChannel.Result) {
        var massDevice: UsbMassStorageDevice? = null
        try {
            val source = File(path)
            if (!source.isFile || source.length() != imageSize || imageSize <= 0L) {
                throw IllegalArgumentException("La imagen cambió o no existe.")
            }
            val device = UsbMassStorageDevice.getMassStorageDevices(this)
                .firstOrNull { it.usbDevice.deviceName == id }
                ?: throw IllegalStateException("No se encuentra el dispositivo USB.")
            if (!usbManager().hasPermission(device.usbDevice)) {
                askPermission(device.usbDevice)
                throw IllegalStateException("Autoriza el USB y vuelve a pulsar Buscar dispositivos.")
            }
            massDevice = device
            device.init()
            val block = rawBlockDriver(device)
            val blockSize = block.blockSize
            val capacity = block.blocks * blockSize.toLong()
            if (blockSize < 256 || blockSize > 65536 || imageSize > capacity) {
                throw IllegalStateException("El USB no admite la imagen o el tamaño de bloque.")
            }
            val batchSize = blockSize * maxOf(1, 65536 / blockSize)
            val buffer = ByteArray(batchSize)
            var done = 0L
            FileInputStream(source).use { input ->
                while (done < imageSize) {
                    java.util.Arrays.fill(buffer, 0.toByte())
                    val want = minOf(buffer.size.toLong(), imageSize - done).toInt()
                    var got = 0
                    while (got < want) {
                        val read = input.read(buffer, got, want - got)
                        if (read < 0) throw IllegalStateException("Error leyendo la imagen.")
                        got += read
                    }
                    val aligned = ((got + blockSize - 1) / blockSize) * blockSize
                    block.write(done / blockSize, ByteBuffer.wrap(buffer, 0, aligned))
                    done += got.toLong()
                    val progress = done.toDouble() / imageSize.toDouble()
                    handler.post { channel.invokeMethod("progress", progress) }
                }
            }
            handler.post { result.success(null) }
        } catch (e: Exception) {
            handler.post { result.error("USB_WRITE", e.message ?: e.toString(), null) }
        } finally {
            try { massDevice?.close() } catch (_: Exception) { }
        }
    }
}
