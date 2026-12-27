import 'dart:convert';
import 'dart:js_interop';
import 'dart:typed_data';
import 'dart:ui_web' as ui_web;

import 'package:flutter/material.dart';
import 'package:web/web.dart' as web;

bool get hasWebCamera => true;

/// Opens the browser camera in a dialog and returns a JPEG of the shot, or
/// null when cancelled or unavailable.
Future<Uint8List?> captureFromWebcam(BuildContext context) {
  return showDialog<Uint8List>(
    context: context,
    barrierDismissible: false,
    builder: (_) => const _CameraDialog(),
  );
}

int _viewCount = 0;

class _CameraDialog extends StatefulWidget {
  const _CameraDialog();

  @override
  State<_CameraDialog> createState() => _CameraDialogState();
}

class _CameraDialogState extends State<_CameraDialog> {
  late final web.HTMLVideoElement _video;
  late final String _viewType;
  web.MediaStream? _stream;
  String? _error;
  bool _ready = false;

  @override
  void initState() {
    super.initState();
    _viewType = 'fitnova-camera-${_viewCount++}';
    _video = web.HTMLVideoElement()
      ..autoplay = true
      ..muted = true
      ..setAttribute('playsinline', 'true');
    _video.style
      ..width = '100%'
      ..height = '100%'
      ..objectFit = 'cover'
      ..transform = 'scaleX(-1)';
    ui_web.platformViewRegistry.registerViewFactory(_viewType, (_) => _video);
    _start();
  }

  Future<void> _start() async {
    try {
      final stream = await web.window.navigator.mediaDevices
          .getUserMedia(web.MediaStreamConstraints(video: true.toJS))
          .toDart;
      if (!mounted) {
        _stop(stream);
        return;
      }
      _stream = stream;
      _video.srcObject = stream;
      setState(() => _ready = true);
    } catch (_) {
      if (mounted) {
        setState(
          () => _error =
              'Could not open the camera. Allow camera access for this site '
              'in your browser and try again.',
        );
      }
    }
  }

  void _stop(web.MediaStream? stream) {
    if (stream == null) return;
    final tracks = stream.getTracks().toDart;
    for (final t in tracks) {
      t.stop();
    }
  }

  @override
  void dispose() {
    _stop(_stream);
    super.dispose();
  }

  void _capture() {
    final w = _video.videoWidth;
    final h = _video.videoHeight;
    if (w == 0 || h == 0) return;
    final scale = 720 / (w > h ? w : h);
    final k = scale < 1 ? scale : 1.0;
    final canvas = web.HTMLCanvasElement()
      ..width = (w * k).round()
      ..height = (h * k).round();
    final ctx = canvas.getContext('2d') as web.CanvasRenderingContext2D;
    // Mirror like the preview so the photo matches what the user saw.
    ctx.translate(canvas.width.toDouble(), 0);
    ctx.scale(-1, 1);
    ctx.drawImage(_video, 0, 0, canvas.width.toDouble(), canvas.height.toDouble());
    final url = canvas.toDataURL('image/jpeg', 0.86.toJS);
    Navigator.of(context).pop(base64Decode(url.split(',').last));
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Take a photo'),
      content: SizedBox(
        width: 320,
        height: 320,
        child: _error != null
            ? Center(child: Text(_error!, textAlign: TextAlign.center))
            : ClipRRect(
                borderRadius: BorderRadius.circular(16),
                child: _ready
                    ? HtmlElementView(viewType: _viewType)
                    : const Center(child: CircularProgressIndicator()),
              ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        ElevatedButton.icon(
          onPressed: _ready ? _capture : null,
          icon: const Icon(Icons.camera_alt_rounded),
          label: const Text('Capture'),
        ),
      ],
    );
  }
}
