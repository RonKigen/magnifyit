package com.example.magnifyit

import android.os.Bundle
import android.view.View
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import io.flutter.plugin.common.StandardMessageCodec
import io.flutter.plugin.platform.PlatformView
import io.flutter.plugin.platform.PlatformViewFactory
import androidx.camera.core.*
import androidx.camera.lifecycle.ProcessCameraProvider
import androidx.camera.view.PreviewView
import androidx.core.content.ContextCompat
import java.util.concurrent.ExecutorService
import java.util.concurrent.Executors


class MainActivity: FlutterActivity() {

    private lateinit var camera: Camera
    private lateinit var cameraExecutor: ExecutorService
    private var isTorchOn = false
    private lateinit var previewView: PreviewView
    private var imageCapture: ImageCapture? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)

        // Register camera preview platform view
        flutterEngine
            .platformViewsController
            .registry
            .registerViewFactory("camera_preview", CameraPreviewFactory(this))

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "com.example.magnifier/camera")
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "setZoom" -> {
                        val level = call.argument<Double>("level") ?: 1.0
                        setCameraZoom(level.toFloat())
                        result.success(null)
                    }
                    "toggleTorch" -> {
                        val enabled = call.argument<Boolean>("enabled") ?: false
                        toggleTorch(enabled)
                        result.success(null)
                    }
                    "setFocus" -> {
                        val x = call.argument<Double>("x") ?: 0.5
                        val y = call.argument<Double>("y") ?: 0.5
                        setFocus(x.toFloat(), y.toFloat())
                        result.success(null)
                    }
                    "captureFrame" -> {
                        captureFrame { bytes ->
                            result.success(bytes)
                        }
                    }
                    else -> result.notImplemented()
                }
            }
    }

    private fun setCameraZoom(zoom: Float) {
        if (::camera.isInitialized) {
            camera.cameraControl.setZoomRatio(zoom)
        }
    }

    private fun toggleTorch(enabled: Boolean) {
        android.util.Log.d("MainActivity", "toggleTorch called: enabled=$enabled, camera initialized=${::camera.isInitialized}")
        if (::camera.isInitialized) {
            val cameraInfo = camera.cameraInfo
            val hasFlash = cameraInfo.hasFlashUnit()
            android.util.Log.d("MainActivity", "hasFlashUnit: $hasFlash")
            if (hasFlash) {
                camera.cameraControl.enableTorch(enabled)
                isTorchOn = enabled
                android.util.Log.d("MainActivity", "Torch enabled: $enabled")
            } else {
                android.util.Log.w("MainActivity", "Device has no flash unit")
            }
        } else {
            android.util.Log.w("MainActivity", "Camera not initialized yet")
        }
    }

    private fun setFocus(x: Float, y: Float) {
        if (::camera.isInitialized) {
            val factory = previewView.meteringPointFactory
            val point = factory.createPoint(x * previewView.width, y * previewView.height)
            val action = FocusMeteringAction.Builder(point).build()
            camera.cameraControl.startFocusAndMetering(action)
        }
    }

    private fun captureFrame(callback: (ByteArray?) -> Unit) {
        imageCapture?.takePicture(
            ContextCompat.getMainExecutor(this),
            object : ImageCapture.OnImageCapturedCallback() {
                override fun onCaptureSuccess(image: ImageProxy) {
                    val buffer = image.planes[0].buffer
                    val bytes = ByteArray(buffer.remaining())
                    buffer.get(bytes)
                    
                    callback(bytes)
                    image.close()
                }

                override fun onError(exception: ImageCaptureException) {
                    callback(null)
                }
            }
        )
    }

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        cameraExecutor = Executors.newSingleThreadExecutor()
    }

    override fun onDestroy() {
        super.onDestroy()
        if (::cameraExecutor.isInitialized) {
            cameraExecutor.shutdown()
        }
    }

    inner class CameraPreviewFactory(private val activity: MainActivity) : PlatformViewFactory(StandardMessageCodec.INSTANCE) {
        override fun create(context: android.content.Context, viewId: Int, args: Any?): PlatformView {
            return CameraPreviewView(activity)
        }
    }

    inner class CameraPreviewView(private val activity: MainActivity) : PlatformView {
        private val previewView: PreviewView = PreviewView(activity)

        init {
            activity.previewView = previewView
            startCamera()
        }

        private fun startCamera() {
            val cameraProviderFuture = ProcessCameraProvider.getInstance(activity)
            cameraProviderFuture.addListener({
                val cameraProvider = cameraProviderFuture.get()
                
                val preview = Preview.Builder()
                    .build()
                    .also {
                        it.setSurfaceProvider(previewView.surfaceProvider)
                    }

                imageCapture = ImageCapture.Builder()
                    .setCaptureMode(ImageCapture.CAPTURE_MODE_MINIMIZE_LATENCY)
                    .build()

                val cameraSelector = CameraSelector.DEFAULT_BACK_CAMERA

                try {
                    cameraProvider.unbindAll()
                    camera = cameraProvider.bindToLifecycle(
                        activity,
                        cameraSelector,
                        preview,
                        imageCapture
                    )
                } catch (exc: Exception) {
                    exc.printStackTrace()
                }
            }, ContextCompat.getMainExecutor(activity))
        }

        override fun getView(): View = previewView
        override fun dispose() {}
    }
}
