// A small ITU-R BS.1770-4 meter for the audio asset tests (S26, P5.4): the
// same K-weighting and momentary (400 ms) window as tool/audio/loudness.mjs, so
// the tests check the shipped files independently of the Node tool.
import 'dart:math' as math;
import 'dart:typed_data';

/// The two K-weighting biquads for [sr] (libebur128 design): [b0,b1,b2,a1,a2].
List<List<double>> kWeightingCoefs(int sr) {
  var f0 = 1681.974450955533;
  const g = 3.999843853973347;
  var q = 0.7071752369554196;
  var k = math.tan(math.pi * f0 / sr);
  final vh = math.pow(10, g / 20).toDouble();
  final vb = math.pow(vh, 0.4996667741545416).toDouble();
  var a0 = 1 + k / q + k * k;
  final shelf = [
    (vh + vb * k / q + k * k) / a0,
    2 * (k * k - vh) / a0,
    (vh - vb * k / q + k * k) / a0,
    2 * (k * k - 1) / a0,
    (1 - k / q + k * k) / a0,
  ];
  f0 = 38.13547087602444;
  q = 0.5003270373238773;
  k = math.tan(math.pi * f0 / sr);
  a0 = 1 + k / q + k * k;
  final hp = [1.0, -2.0, 1.0, 2 * (k * k - 1) / a0, (1 - k / q + k * k) / a0];
  return [shelf, hp];
}

Float64List _biquad(Float64List x, List<double> c) {
  final y = Float64List(x.length);
  var x1 = 0.0, x2 = 0.0, y1 = 0.0, y2 = 0.0;
  for (var i = 0; i < x.length; i++) {
    final v = x[i];
    final o = c[0] * v + c[1] * x1 + c[2] * x2 - c[3] * y1 - c[4] * y2;
    x2 = x1;
    x1 = v;
    y2 = y1;
    y1 = o;
    y[i] = o;
  }
  return y;
}

/// Loudest 400 ms window (10 ms steps, silence after the end), in LUFS.
double momentaryMaxLufs(Float64List x, int sr) {
  final c = kWeightingCoefs(sr);
  final k = _biquad(_biquad(x, c[0]), c[1]);
  final n = k.length;
  final cum = Float64List(n + 1);
  for (var i = 0; i < n; i++) {
    cum[i + 1] = cum[i] + k[i] * k[i];
  }
  final m = (0.4 * sr).round(), hop = (0.01 * sr).round();
  var best = 0.0;
  for (var s = 0; s < math.max(n - m, 0) + hop; s += hop) {
    final e = (cum[math.min(s + m, n)] - cum[math.min(s, n)]) / m;
    if (e > best) best = e;
  }
  return -0.691 + 10 * math.log(math.max(best, 1e-30)) / math.ln10;
}

double dbfs(double linear) =>
    20 * math.log(math.max(linear, 1e-12)) / math.ln10;
