import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:permission_handler/permission_handler.dart';
import 'dart:typed_data';

void main() {
  runApp(const MagnifierApp());
}

class MagnifierApp extends StatelessWidget {
  const MagnifierApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(theme: ThemeData.dark(), home: MagnifierHome());
  }
}

class MagnifierHome extends StatefulWidget {
  @override
  State<MagnifierHome> createState() => _MagnifierHomeState();
}

class _MagnifierHomeState extends State<MagnifierHome> {
  static const platform = MethodChannel('com.example.magnifier/camera');

  double _zoomLevel = 1.0;
  bool _isTorchOn = false;
  bool _isFrozen = false;
  String _contrastMode = 'normal';
  Uint8List? _frozenImage;
  bool _permissionGranted = false;
  bool _checkingPermission = true;

  @override
  void initState() {
    super.initState();
    _requestCameraPermission();
  }

  Future<void> _requestCameraPermission() async {
    final status = await Permission.camera.request();
    setState(() {
      _permissionGranted = status.isGranted;
      _checkingPermission = false;
    });
  }

  Future<void> setZoom(double level) async {
    try {
      await platform.invokeMethod('setZoom', {"level": level});
    } on PlatformException catch (e) {
      print("Failed to set zoom: '${e.message}'.");
    }
  }

  Future<void> toggleTorch() async {
    try {
      setState(() => _isTorchOn = !_isTorchOn);
      await platform.invokeMethod('toggleTorch', {"enabled": _isTorchOn});
    } on PlatformException catch (e) {
      print("Failed to toggle torch: '${e.message}'.");
      setState(() => _isTorchOn = !_isTorchOn);
    }
  }

  Future<void> setFocus(double x, double y) async {
    try {
      await platform.invokeMethod('setFocus', {"x": x, "y": y});
    } on PlatformException catch (e) {
      print("Failed to set focus: '${e.message}'.");
    }
  }

  Future<void> captureFrame() async {
    try {
      final Uint8List? imageBytes = await platform.invokeMethod('captureFrame');
      setState(() {
        _isFrozen = true;
        _frozenImage = imageBytes;
      });
    } on PlatformException catch (e) {
      print("Failed to capture frame: '${e.message}'.");
    }
  }

  Future<void> unfreezeFrame() async {
    setState(() {
      _isFrozen = false;
      _frozenImage = null;
    });
  }

  Future<void> setContrastMode(String mode) async {
    setState(() => _contrastMode = mode);
    if (!_isFrozen && mounted) {
      // Show hint to freeze frame to see filter effect
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Tap "Freeze Frame" to apply $mode filter'),
          duration: Duration(seconds: 2),
          backgroundColor: Colors.blue.shade700,
        ),
      );
    }
  }

  Widget _applyContrastFilter(Widget child) {
    ColorFilter? filter;

    switch (_contrastMode) {
      case 'highContrast':
        filter = ColorFilter.matrix([
          2,
          0,
          0,
          0,
          -128,
          0,
          2,
          0,
          0,
          -128,
          0,
          0,
          2,
          0,
          -128,
          0,
          0,
          0,
          1,
          0,
        ]);
        break;
      case 'inverted':
        filter = ColorFilter.matrix([
          -1,
          0,
          0,
          0,
          255,
          0,
          -1,
          0,
          0,
          255,
          0,
          0,
          -1,
          0,
          255,
          0,
          0,
          0,
          1,
          0,
        ]);
        break;
      case 'yellowOnBlack':
        filter = ColorFilter.matrix([
          1,
          1,
          0,
          0,
          0,
          1,
          1,
          0,
          0,
          0,
          0,
          0,
          0,
          0,
          0,
          0,
          0,
          0,
          1,
          0,
        ]);
        break;
      case 'normal':
      default:
        return child;
    }

    return ColorFiltered(colorFilter: filter, child: child);
  }

  @override
  Widget build(BuildContext context) {
    if (_checkingPermission) {
      return Scaffold(
        backgroundColor: Colors.black,
        body: Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              CircularProgressIndicator(),
              SizedBox(height: 16),
              Text(
                'Checking camera permission...',
                style: TextStyle(color: Colors.white70),
              ),
            ],
          ),
        ),
      );
    }

    if (!_permissionGranted) {
      return Scaffold(
        backgroundColor: Colors.black,
        appBar: AppBar(
          title: Text('Magnifier'),
          backgroundColor: Colors.black87,
        ),
        body: Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(Icons.camera_alt_outlined, size: 80, color: Colors.white54),
              SizedBox(height: 24),
              Text(
                'Camera Permission Required',
                style: TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.bold,
                  color: Colors.white,
                ),
              ),
              SizedBox(height: 16),
              Padding(
                padding: EdgeInsets.symmetric(horizontal: 40),
                child: Text(
                  'This app needs camera access to function as a magnifying glass.',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: Colors.white70),
                ),
              ),
              SizedBox(height: 32),
              ElevatedButton.icon(
                onPressed: () async {
                  await openAppSettings();
                },
                icon: Icon(Icons.settings),
                label: Text('Open Settings'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.blue,
                  padding: EdgeInsets.symmetric(horizontal: 24, vertical: 12),
                ),
              ),
              SizedBox(height: 16),
              TextButton(
                onPressed: _requestCameraPermission,
                child: Text('Try Again'),
              ),
            ],
          ),
        ),
      );
    }

    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        title: Text('Magnifier'),
        backgroundColor: Colors.black87,
        actions: [
          IconButton(
            icon: Icon(_isTorchOn ? Icons.flash_on : Icons.flash_off),
            onPressed: toggleTorch,
            tooltip: 'Toggle Flash',
          ),
          PopupMenuButton<String>(
            icon: Icon(Icons.filter),
            tooltip: 'Contrast Mode',
            onSelected: setContrastMode,
            itemBuilder: (context) => [
              PopupMenuItem(
                value: 'normal',
                child: Row(
                  children: [
                    if (_contrastMode == 'normal') Icon(Icons.check, size: 20),
                    if (_contrastMode == 'normal') SizedBox(width: 8),
                    Text('Normal'),
                  ],
                ),
              ),
              PopupMenuItem(
                value: 'highContrast',
                child: Row(
                  children: [
                    if (_contrastMode == 'highContrast')
                      Icon(Icons.check, size: 20),
                    if (_contrastMode == 'highContrast') SizedBox(width: 8),
                    Text('High Contrast'),
                  ],
                ),
              ),
              PopupMenuItem(
                value: 'inverted',
                child: Row(
                  children: [
                    if (_contrastMode == 'inverted')
                      Icon(Icons.check, size: 20),
                    if (_contrastMode == 'inverted') SizedBox(width: 8),
                    Text('Inverted'),
                  ],
                ),
              ),
              PopupMenuItem(
                value: 'yellowOnBlack',
                child: Row(
                  children: [
                    if (_contrastMode == 'yellowOnBlack')
                      Icon(Icons.check, size: 20),
                    if (_contrastMode == 'yellowOnBlack') SizedBox(width: 8),
                    Text('Yellow on Black'),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
      body: Column(
        children: [
          Expanded(
            child: GestureDetector(
              onTapDown: (details) {
                if (!_isFrozen) {
                  final RenderBox box = context.findRenderObject() as RenderBox;
                  final localPosition = box.globalToLocal(
                    details.globalPosition,
                  );
                  final x = localPosition.dx / box.size.width;
                  final y = localPosition.dy / box.size.height;
                  setFocus(x, y);
                }
              },
              child: Container(
                color: Colors.black,
                child: Stack(
                  children: [
                    Center(
                      child: _isFrozen && _frozenImage != null
                          ? _applyContrastFilter(
                              Image.memory(_frozenImage!, fit: BoxFit.contain),
                            )
                          : AndroidView(
                              viewType: 'camera_preview',
                              creationParams: {},
                              creationParamsCodec: StandardMessageCodec(),
                            ),
                    ),
                    if (_isFrozen)
                      Positioned(
                        top: 16,
                        left: 0,
                        right: 0,
                        child: Center(
                          child: Container(
                            padding: EdgeInsets.symmetric(
                              horizontal: 16,
                              vertical: 8,
                            ),
                            decoration: BoxDecoration(
                              color: Colors.black54,
                              borderRadius: BorderRadius.circular(20),
                            ),
                            child: Text(
                              'FROZEN',
                              style: TextStyle(
                                color: Colors.white,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ),
          Container(
            color: Colors.black87,
            padding: EdgeInsets.all(16),
            child: Column(
              children: [
                Row(
                  children: [
                    Icon(Icons.zoom_in, color: Colors.white70),
                    Expanded(
                      child: Slider(
                        value: _zoomLevel,
                        min: 1.0,
                        max: 10.0,
                        divisions: 90,
                        label: '${_zoomLevel.toStringAsFixed(1)}x',
                        onChanged: (value) {
                          setState(() => _zoomLevel = value);
                          setZoom(value);
                        },
                      ),
                    ),
                    Text(
                      '${_zoomLevel.toStringAsFixed(1)}x',
                      style: TextStyle(color: Colors.white70),
                    ),
                  ],
                ),
                SizedBox(height: 8),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                  children: [
                    ElevatedButton.icon(
                      onPressed: _isFrozen ? unfreezeFrame : captureFrame,
                      icon: Icon(_isFrozen ? Icons.play_arrow : Icons.pause),
                      label: Text(_isFrozen ? 'Unfreeze' : 'Freeze Frame'),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: _isFrozen ? Colors.green : Colors.blue,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
