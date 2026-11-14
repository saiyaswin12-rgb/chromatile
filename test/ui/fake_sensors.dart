import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

/// The live (unfrozen) sky listens to the accelerometer: give the test host
/// a sensor that never reports, so no MissingPluginException is raised.
void fakeSensors(WidgetTester tester) {
  final messenger = tester.binding.defaultBinaryMessenger;
  messenger.setMockMethodCallHandler(
    const MethodChannel('dev.fluttercommunity.plus/sensors/method'),
    (_) async => null,
  );
  messenger.setMockStreamHandler(
    const EventChannel('dev.fluttercommunity.plus/sensors/accelerometer'),
    MockStreamHandler.inline(onListen: (_, _) {}),
  );
}
