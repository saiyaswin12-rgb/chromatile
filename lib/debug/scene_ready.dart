// Signals to the capture tool (tool/screenshots/capture.mjs) that a scene
// has rendered. Web sets `window.chromatileSceneReady`; elsewhere it is a
// no-op (Android captures wait on time instead).
export 'scene_ready_stub.dart'
    if (dart.library.js_interop) 'scene_ready_web.dart';
