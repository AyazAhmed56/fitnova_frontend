import 'dart:typed_data';

import 'package:flutter/widgets.dart';

/// Only the web build has an in-app webcam capture; elsewhere the system
/// camera is used through image_picker.
bool get hasWebCamera => false;

Future<Uint8List?> captureFromWebcam(BuildContext context) async => null;
