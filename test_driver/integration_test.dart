import 'package:integration_test/integration_test_driver.dart';

/// The standard driver for `flutter drive --target=integration_test/…`
/// (S18 play-test with a prebuilt APK: `--use-application-binary`).
Future<void> main() => integrationDriver();
