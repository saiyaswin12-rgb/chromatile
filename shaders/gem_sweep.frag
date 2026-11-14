#version 460 core
// Gem light sweep (BUILD_PLAN §3.5): a diagonal band of light crosses the
// crystal every 2.4 s, offset per gem so gems don't sweep in sync. Drawn
// over the gem's box and clipped to the crystal in Dart.

#include <flutter/runtime_effect.glsl>

uniform vec4 uRect;      // 0–3 x, y, width, height (local px)
uniform float uTime;     // 4   seconds (SceneClock)
uniform float uPeriod;   // 5   seconds between sweeps (2.4)
uniform float uPhase;    // 6   0–1 per-gem offset
uniform vec3 uLight;     // 7–9 sweep color (textHigh)
uniform float uStrength; // 10  peak opacity

out vec4 fragColor;

void main() {
  vec2 q = (FlutterFragCoord().xy - uRect.xy) / uRect.zw; // 0–1 in the box
  // Diagonal coordinate, top-left (lamp side) = 0 → bottom-right = 1.
  float d = (q.x + q.y) * 0.5;
  // The band crosses in the first 40% of each cycle, then rests.
  float cycle = fract(uTime / uPeriod + uPhase);
  float progress = clamp(cycle / 0.40, 0.0, 1.0);
  float centre = mix(-0.25, 1.25, progress);
  float band = exp(-pow((d - centre) / 0.07, 2.0));
  // A thin bright core inside a softer glow.
  band = band * 0.7 + exp(-pow((d - centre) / 0.02, 2.0)) * 0.6;
  float on = step(cycle, 0.40);
  float alpha = clamp(band * uStrength * on, 0.0, 1.0);
  fragColor = vec4(uLight * alpha, alpha);
}
