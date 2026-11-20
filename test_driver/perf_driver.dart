import 'dart:convert';
import 'dart:io';

import 'package:flutter_driver/flutter_driver.dart' as driver;
import 'package:integration_test/integration_test_driver.dart';

/// Writes the traced action's timeline summary (S18 step 4) to
/// `build/play_timeline.timeline_summary.json`, plus p95 build and raster
/// times (the summary has p90/p99) and the play stats in
/// `build/play_timeline.extra.json`.
Future<void> main() => integrationDriver(
  responseDataCallback: (data) async {
    if (data == null) return;
    final timeline = driver.Timeline.fromJson(
      data['play_timeline'] as Map<String, dynamic>,
    );
    final summary = driver.TimelineSummary.summarize(timeline);
    await summary.writeTimelineToFile(
      'play_timeline',
      pretty: true,
      includeSummary: true,
    );
    final json = summary.summaryJson;
    double p95(String key) {
      final v = [
        for (final x in json[key]! as List<dynamic>) (x as num).toDouble(),
      ]..sort();
      return v.isEmpty ? 0 : v[((v.length - 1) * 0.95).round()] / 1000;
    }

    final extra = {
      'p95_frame_build_time_millis': p95('frame_build_times'),
      'p95_frame_rasterizer_time_millis': p95('frame_rasterizer_times'),
      ...?(data['play_stats'] as Map<String, dynamic>?),
    };
    File(
      'build/play_timeline.extra.json',
    ).writeAsStringSync(const JsonEncoder.withIndent('  ').convert(extra));
  },
);
