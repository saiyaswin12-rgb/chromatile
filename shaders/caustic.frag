#version 460 core
// Caustic shimmer (BUILD_PLAN §3.4 layer 6): soft animated light inside the
// glass blocks at 8%, drifting slowly on a 6 s loop, with a per-block phase.
// Drawn once over the whole board, clipped to the block shapes in Dart, so
// 64 blocks cost one draw call (D039). Noise comes from the shared baked
// texture (no per-pixel noise loops).

#include <flutter/runtime_effect.glsl>

uniform vec2 uOrigin;        // 0–1  top-left of cell (0,0), local px
uniform float uPitch;        // 2    cell + gap, px
uniform float uCell;         // 3    cell size, px
uniform float uTime;         // 4    seconds (SceneClock)
uniform float uPeriod;       // 5    seconds per drift loop (6)
uniform float uAlpha;        // 6    peak opacity (0.08)
uniform vec3 uLight;         // 7–9  shimmer color (textHigh)
uniform float uNoiseSize;    // 10
uniform float uNoisePeriod;  // 11
uniform sampler2D uNoise;

out vec4 fragColor;

float noiseTex(vec2 p) {
  vec2 t = p / uNoisePeriod * uNoiseSize - 0.5;
  vec2 i = floor(t);
  vec2 f = fract(t);
  vec2 u = f * f * (3.0 - 2.0 * f);
  float a = texture(uNoise, fract((i + vec2(0.5, 0.5)) / uNoiseSize)).r;
  float b = texture(uNoise, fract((i + vec2(1.5, 0.5)) / uNoiseSize)).r;
  float c = texture(uNoise, fract((i + vec2(0.5, 1.5)) / uNoiseSize)).r;
  float d = texture(uNoise, fract((i + vec2(1.5, 1.5)) / uNoiseSize)).r;
  return mix(mix(a, b, u.x), mix(c, d, u.x), u.y);
}

float hash(vec2 p) {
  p = fract(p * vec2(123.34, 456.21));
  p += dot(p, p + 45.32);
  return fract(p.x * p.y);
}

void main() {
  vec2 local = FlutterFragCoord().xy - uOrigin;
  vec2 cell = floor(local / uPitch);
  vec2 inCell = (local - cell * uPitch) / uCell; // 0–1 inside the block
  float phase = hash(cell + 0.37);

  // A circular drift loops exactly every uPeriod seconds.
  float a = 6.2831853 * (uTime / uPeriod + phase);
  vec2 drift = vec2(cos(a), sin(a)) * 0.35;
  vec2 p = (inCell + cell * 1.7) * 1.3;
  float n1 = noiseTex(p + drift + phase * 5.0);
  float n2 = noiseTex(p * 1.6 - drift * 0.8 + 3.1);
  // Where the two layers agree, light gathers in soft filaments.
  float web = 1.0 - clamp(abs(n1 - n2) * 5.0, 0.0, 1.0);
  web = web * web * smoothstep(0.30, 0.65, n1);
  // Stronger toward the lamp side of the block.
  web *= mix(1.0, 0.55, (inCell.x + inCell.y) * 0.5);

  float alpha = uAlpha * web;
  fragColor = vec4(uLight * alpha, alpha);
}
