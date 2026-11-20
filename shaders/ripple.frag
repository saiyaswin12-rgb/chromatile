#version 460 core
// Gem Burst ripple (BUILD_PLAN §4.3): a screen-space distortion applied as
// a post-process over the game layer. Each ripple is a ring wavefront at
// its radius that bends the image along the radial direction (a
// derivative-of-Gaussian lens profile: outward on the ring's outer side,
// inward on its inner side), fading as it grows. Up to 4 ripples at once
// (several gems in one wave, chain waves overlapping). Chromatic
// aberration splits red and blue along the radial direction from its own
// center. Two ways in: as an `ImageFilter.shader` on a saveLayer
// (Impeller: the texture is the layer itself, coordinates may be physical
// px) or drawn over a rasterized image of the layer (web). Either way
// uSize is the size FlutterFragCoord runs over and uLogical the layer's
// size in logical px, which every other uniform uses.

#include <flutter/runtime_effect.glsl>

uniform vec2 uSize;        // 0–1   FlutterFragCoord extent
uniform vec4 uRipple0;     // 2–5   center x, y (px), radius (px), time 0–1
uniform vec4 uRipple1;     // 6–9
uniform vec4 uRipple2;     // 10–13
uniform vec4 uRipple3;     // 14–17
uniform float uStrength;   // 18    peak displacement (px) at time 0
uniform float uWidth;      // 19    ring half-width (px) at time 0
uniform vec3 uAberration;  // 20–22 center x, y (px), shift (px)
uniform vec2 uLogical;     // 23–24 layer size (logical px)
uniform float uOverlay;    // 25    1: draw only the ring's light (web live)
uniform sampler2D uTexture;

out vec4 fragColor;

// x·e^(−x²) peaks at 1/√(2e) ≈ 0.4289: scale so the peak is 1.
const float kPeak = 2.3316;

// The displacement (xy, px) and the light crest (z, 0–1) of one ripple.
vec3 ripple(vec2 p, vec4 r) {
  vec3 result = vec3(0.0);
  vec2 d = p - r.xy;
  float dist = length(d);
  if (r.w < 1.0 && dist > 0.001) {
    float t = r.w;
    float w = uWidth * (0.7 + 1.1 * t);
    float x = (dist - r.z) / w;
    float fade = (1.0 - t) * (1.0 - t);
    float g = exp(-x * x);
    result.xy = (d / dist) * (uStrength * fade * kPeak * x * g);
    result.z = fade * g;
  }
  return result;
}

void main() {
  vec2 p = FlutterFragCoord().xy / uSize * uLogical;
  vec3 sum = ripple(p, uRipple0) + ripple(p, uRipple1) +
             ripple(p, uRipple2) + ripple(p, uRipple3);
  // Overlay mode (web live play, where reading the layer back is too
  // slow): no distortion, only the wavefront's light with a chromatic
  // fringe (red on the outer side, blue on the inner), drawn additively.
  float crest = min(sum.z, 1.0);
  float edge = clamp(length(sum.xy) / max(uStrength, 0.001), 0.0, 1.0);
  vec2 outward = p - uRipple0.xy;
  float side = sign(dot(sum.xy, outward));
  vec3 fringe = side > 0.0 ? vec3(0.5, 0.12, 0.2) : vec3(0.12, 0.25, 0.6);
  vec4 overlay = vec4(vec3(crest * 0.10) + fringe * edge * 0.10, 0.0);
  // Sample from inside the ring: the image is pushed outward on the ring.
  vec2 q = p - sum.xy;
  // No y-flip for OpenGLES: the engine already orients the filter input
  // (S20 emulator check: Flutter's documented flip turned it upside down).
  vec2 uv = q / uLogical;
  vec4 color = texture(uTexture, uv);

  float shift = uAberration.z;
  if (shift > 0.001) {
    vec2 a = q - uAberration.xy;
    float len = length(a);
    // The split grows from nothing at the center to its full size a
    // quarter of the layer's width away.
    vec2 dir = len > 0.001 ? a / len : vec2(0.0);
    vec2 k = dir * shift * smoothstep(0.0, uLogical.x * 0.25, len) / uLogical;
    float red = texture(uTexture, uv + k).r;
    float blue = texture(uTexture, uv - k).b;
    color = vec4(red, color.g, blue, color.a);
  }
  // A faint light crest rides the wavefront so it reads as a shockwave.
  color.rgb += vec3(crest * 0.07) * color.a;
  fragColor = mix(color, overlay, uOverlay);
}
