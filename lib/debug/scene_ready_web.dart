import 'dart:js_interop';

@JS('chromatileSceneReady')
external set _sceneReady(JSString value);

/// Sets `window.chromatileSceneReady` to [status] (`ok:<scene>` or
/// `error:<message>`), which tool/screenshots/capture.mjs waits for.
void markSceneReady(String status) => _sceneReady = status.toJS;
