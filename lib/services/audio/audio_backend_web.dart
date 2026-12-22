import 'dart:async';
import 'dart:js_interop';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:web/web.dart' as web;

import 'audio_backend.dart';

AudioBackend createPlatformBackend() => WebAudioBackend();

/// [AudioBackend] on Web Audio: decoded buffers in one context, so
/// one-shots start at once and loops wrap on the exact sample. (The
/// `audioplayers` web player opens a context per player and streams through
/// `<audio>` elements, whose loops leave a gap.)
///
/// Browsers keep a context suspended until the first touch or key; it is
/// resumed on every start, and `AudioService.unlock` is called on touch.
class WebAudioBackend implements AudioBackend {
  final web.AudioContext _context = web.AudioContext();
  final Map<String, web.AudioBuffer> _buffers = {};
  final Map<String, int> _limits = {};
  final Map<String, List<web.AudioBufferSourceNode>> _live = {};
  final Map<String, _Loop> _loops = {};
  bool _paused = false;

  Future<web.AudioBuffer> _load(String asset) async {
    final cached = _buffers[asset];
    if (cached != null) return cached;
    final data = await rootBundle.load(asset);
    // decodeAudioData takes the buffer over: hand it a copy.
    final copy = Uint8List.fromList(
      data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes),
    );
    return _buffers[asset] = await _context
        .decodeAudioData(copy.buffer.toJS)
        .toDart;
  }

  @override
  Future<void> loadSfx(Map<String, int> voices) async {
    _limits.addAll(voices);
    await Future.wait([
      for (final asset in voices.keys)
        _load(asset).then<void>(
          (_) {},
          onError: (Object e) => debugPrint('Audio: $asset not loaded: $e'),
        ),
    ]);
  }

  @override
  Future<void> prepareLoop(String asset) => _load(asset);

  @override
  void unlock() => _wake();

  void _wake() {
    if (!_paused && _context.state == 'suspended') {
      _context.resume().toDart.ignore();
    }
  }

  @override
  void playSfx(String asset, double volume) {
    final buffer = _buffers[asset];
    if (buffer == null) return;
    _wake();
    // Still locked by the browser: a queued sound would come out late.
    if (_context.state != 'running') return;
    final live = _live.putIfAbsent(asset, () => []);
    while (live.length >= (_limits[asset] ?? 1)) {
      live.removeAt(0).stop();
    }
    final gain = _context.createGain()..gain.value = volume;
    gain.connect(_context.destination);
    final source = _context.createBufferSource()..buffer = buffer;
    source
      ..connect(gain)
      ..onended = ((web.Event _) {
        live.remove(source);
        gain.disconnect();
      }).toJS
      ..start();
    live.add(source);
  }

  @override
  Future<void> startLoop(String asset, double volume, {String? alignTo}) async {
    final loop = _loops.putIfAbsent(asset, _Loop.new);
    final run = ++loop.run;
    loop.volume = volume;
    final buffer = await _load(asset);
    if (loop.run != run) return;
    _wake();
    loop.source?.stop();
    final now = _context.currentTime;
    final other = _loops[alignTo];
    loop.startedAt = other?.source == null ? now : other!.startedAt;
    final gain = loop.gain = _context.createGain()..gain.value = loop.volume;
    gain.connect(_context.destination);
    loop.source = _context.createBufferSource()
      ..buffer = buffer
      ..loop = true
      ..connect(gain)
      ..start(now, (now - loop.startedAt) % buffer.duration);
  }

  @override
  void setLoopVolume(String asset, double volume) {
    final loop = _loops[asset];
    if (loop == null) return;
    loop.volume = volume;
    // A short glide: volume steps would click.
    loop.gain?.gain.setTargetAtTime(volume, _context.currentTime, 0.02);
  }

  @override
  void stopLoop(String asset) {
    final loop = _loops[asset];
    if (loop == null) return;
    loop
      ..run += 1
      ..source?.stop()
      ..gain?.disconnect()
      ..source = null
      ..gain = null;
  }

  @override
  void pauseLoops() {
    _paused = true;
    _context.suspend().toDart.ignore();
  }

  @override
  void resumeLoops() {
    _paused = false;
    _wake();
  }

  /// Browsers don't tell; the device mutes them itself.
  @override
  Future<bool> isDeviceSilent() async => false;
  @override
  void listenDeviceSilent(void Function(bool silent) onChange) {}

  @override
  Future<void> dispose() async {
    for (final asset in _loops.keys.toList()) {
      stopLoop(asset);
    }
    await _context.close().toDart;
  }
}

class _Loop {
  web.AudioBufferSourceNode? source;
  web.GainNode? gain;
  double startedAt = 0;
  double volume = 0;
  int run = 0;
}
