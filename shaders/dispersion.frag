#version 460 core
// Prism Piece dispersion (BUILD_PLAN §3.5): a clear crystal holding a
// rotating spectrum of the 5 chroma colors around a white core, cut into
// facets and lit from the top-left. It must be the most eye-catching
// object on screen. Draws its own anti-aliased rounded-square silhouette.

#include <flutter/runtime_effect.glsl>

uniform vec4 uRect;      // 0–3   x, y, width, height (local px)
uniform float uTime;     // 4     seconds (SceneClock)
uniform float uRadius;   // 5     corner radius, fraction of the side
uniform vec3 uC0;        // 6–8   ember
uniform vec3 uC1;        // 9–11  amber
uniform vec3 uC2;        // 12–14 verdant
uniform vec3 uC3;        // 15–17 tide
uniform vec3 uC4;        // 18–20 orchid
uniform vec3 uCore;      // 21–23 white core (textHigh)
uniform vec3 uLamp;      // 24–26 lampWarm

out vec4 fragColor;

// Band k (0–4) of the spectrum. Explicit branches: runtime-effect GLSL
// only allows constant array indices.
vec3 band(float k) {
  if (k < 0.5) return uC0;
  if (k < 1.5) return uC1;
  if (k < 2.5) return uC2;
  if (k < 3.5) return uC3;
  return uC4;
}

vec3 spectrum(float x) {
  // x in [0, 5): smooth bands through the 5 colors, wrapping around.
  float i = floor(x);
  float f = smoothstep(0.15, 0.85, fract(x));
  return mix(band(mod(i, 5.0)), band(mod(i + 1.0, 5.0)), f);
}

// Signed distance to a rounded square of half-size hs (`half` is a
// reserved word in SkSL).
float roundedBox(vec2 p, vec2 hs, float r) {
  vec2 q = abs(p) - hs + r;
  return length(max(q, 0.0)) + min(max(q.x, q.y), 0.0) - r;
}

void main() {
  vec2 frag = FlutterFragCoord().xy;
  vec2 size = uRect.zw;
  vec2 c = uRect.xy + size * 0.5;
  vec2 p = frag - c;
  float side = min(size.x, size.y);
  float dist = roundedBox(p, vec2(side * 0.5), side * uRadius);
  float mask = clamp(0.5 - dist, 0.0, 1.0); // 1 px anti-aliasing
  if (mask <= 0.0) {
    fragColor = vec4(0.0);
    return;
  }

  vec2 n = p / (side * 0.5);                // -1…1
  float r = length(n);
  float ang = atan(n.y, n.x);
  float turn = uTime * 0.9;                  // rotation, rad/s

  // Rotating spectrum, 5 bands around the core.
  vec3 spec = spectrum(fract((ang + turn) / 6.2831853) * 5.0);
  // 8 facets: each a slightly different brightness, like cut glass.
  float facet = floor(fract((ang + 0.3927) / 6.2831853) * 8.0);
  float facetShade = 0.82 + 0.18 * fract(sin(facet * 12.9898) * 43758.5453);
  // Lamp at the top-left: facets facing it are brighter.
  float lit = 0.75 + 0.25 * dot(normalize(n + 1e-4), normalize(vec2(-0.7, -0.7)));

  // Saturated spectrum; facets catch the light in turn as it rotates.
  float glint = pow(max(0.0, sin(ang * 4.0 + uTime * 2.3)), 12.0);
  vec3 col = spec * facetShade * lit * 1.18 + uCore * glint * 0.35;
  // A small, hot white core.
  float core = smoothstep(0.42, 0.0, r);
  col = mix(col, uCore, core * 0.95);
  // A thin rim highlight, bright toward the lamp.
  float rim = smoothstep(-side * 0.05, 0.0, dist);
  col = mix(col, mix(uCore, uLamp, 0.25), rim * (0.25 + 0.55 * lit));

  float alpha = mask * (0.88 + 0.12 * core);
  fragColor = vec4(col * alpha, alpha);
}
