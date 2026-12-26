import 'package:flutter_web_plugins/flutter_web_plugins.dart';
import 'package:image_picker_for_web/image_picker_for_web.dart';

/// Makes sure the browser photo picker is registered, so choosing or taking a
/// photo works on the web build.
void registerWebPlugins() {
  ImagePickerPlugin.registerWith(webPluginRegistrar);
}
