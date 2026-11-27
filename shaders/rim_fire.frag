#version 460 core
// Ember-fire flow on the board rim (BUILD_PLAN §4.4, S22): at streak 4+
// tongues of fire lick outward from the slab's rounded edge and flow
// clockwise around it, with a few bright surges racing ahead and embers
// rising off the tips. Drawn in a thin band around the slab
// only (the Dart side draws a DRRect), so its cost follows the perimeter,
// not the board area. Noise comes from the shared baked texture (D037).

#include <flutter/runtime_effect.glsl>

uniform vec2 uOrigin;        // 0–1   slab top-left, local px
uniform vec2 uSize;          // 2–3   slab size, local px
uniform float uRadius;       // 4     slab corner radius
uniform float uTime;         // 5     seconds (SceneClock)
uniform float uLevel;        // 6     0–1 fire strength (streak)
uniform float uHeat;         // 7     0–1: 1 = hot gold, 0 = cooled to red
uniform float uReach;        // 8     longest flame tongue, px
uniform float uSpeed;        // 9     clockwise flow, px per second
uniform vec3 uCore;          // 10–12 hottest color (pale gold)
uniform vec3 uMid;           // 13–15 gold
uniform vec3 uWarm;          // 16–18 orange (amber)
uniform vec3 uEmber;         // 19–21 coolest flame (ember red)
uniform float uNoiseSize;    // 22
uniform float uNoisePeriod;  // 23
uniform sampler2D uNoise;

out vec4 fragColor;

const float PI = 3.14159265;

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

// Arc length along the rounded rect, clockwise from the top edge's left
// end (screen y points down), and the signed distance to it (outside > 0).
vec2 rimCoords(vec2 p) {
  vec2 h = uSize * 0.5;
  vec2 q = p - h;                       // center origin
  vec2 a = h - vec2(uRadius);           // inner rect half size
  vec2 c = clamp(q, -a, a);
  vec2 d = q - c;
  float dist = length(d) - uRadius;
  if (d.x == 0.0 && d.y == 0.0) {
    // Deep inside the inner rect: nearest straight edge.
    vec2 e = a + vec2(uRadius) - abs(q);
    dist = -min(e.x, e.y);
  }
  float lx = 2.0 * a.x;
  float ly = 2.0 * a.y;
  float arc = 0.5 * PI * uRadius;
  float s;
  if (d.y < 0.0 && d.x == 0.0) {
    s = c.x + a.x;                                          // top
  } else if (d.x > 0.0 && d.y < 0.0) {
    s = lx + (atan(d.y, d.x) + 0.5 * PI) * uRadius;          // top-right
  } else if (d.x > 0.0 && d.y == 0.0) {
    s = lx + arc + (c.y + a.y);                              // right
  } else if (d.x > 0.0 && d.y > 0.0) {
    s = lx + arc + ly + atan(d.y, d.x) * uRadius;            // bottom-right
  } else if (d.y > 0.0 && d.x == 0.0) {
    s = 2.0 * lx + ly + 2.0 * arc - (c.x + a.x);             // bottom
  } else if (d.x < 0.0 && d.y > 0.0) {
    s = 2.0 * lx + ly + 2.0 * arc + (atan(d.y, d.x) - 0.5 * PI) * uRadius;
  } else if (d.x < 0.0 && d.y == 0.0) {
    s = 2.0 * lx + ly + 3.0 * arc + (a.y - c.y);             // left
  } else if (d.x < 0.0 && d.y < 0.0) {
    s = 2.0 * lx + 2.0 * ly + 3.0 * arc + (atan(d.y, d.x) + PI) * uRadius;
  } else {
    // Inside the inner rect: project onto the nearest edge.
    vec2 e = a + vec2(uRadius) - abs(q);
    if (e.y < e.x) {
      s = q.y < 0.0 ? c.x + a.x : 2.0 * lx + ly + 2.0 * arc - (c.x + a.x);
    } else {
      s = q.x > 0.0 ? lx + arc + (c.y + a.y)
                    : 2.0 * lx + ly + 3.0 * arc + (a.y - c.y);
    }
  }
  return vec2(s, dist);
}

void main() {
  vec2 p = FlutterFragCoord().xy - uOrigin;
  vec2 rc = rimCoords(p);
  float s = rc.x;
  float d = rc.y;
  float perimeter = 2.0 * (uSize.x + uSize.y) - (8.0 - 2.0 * PI) * uRadius;

  // Flow: the pattern slides clockwise (s grows clockwise) and rises
  // outward; tongues are narrow along the rim and stretched outward. Two
  // octaves at unrelated scales hide the texture's tiling.
  float flow = s - uSpeed * uTime;
  float rise = d - uTime * uReach * 2.2;
  float n = noiseTex(vec2(flow / 15.0, rise / 21.0)) * 0.6 +
            noiseTex(vec2(flow / 6.5 + 7.3, rise / 9.0 + 2.1)) * 0.4;
  n = smoothstep(0.22, 0.78, n);

  // Three surges of heat race clockwise around the rim: each builds up
  // slowly and ends in a sharp leading front, so the direction reads even
  // in a still frame.
  float lap = fract(s / perimeter * 3.0 - uTime * uSpeed * 1.6 / perimeter);
  float surge = pow(lap, 4.0) * (1.0 - smoothstep(0.9, 1.0, lap));

  // Flame tongues: hot at the rim, cooling toward their tips; the noise
  // decides how far each tongue reaches.
  float reach = uReach * (0.3 + 0.7 * uLevel) * (0.8 + 0.5 * surge);
  float h = max(d, 0.0) / max(reach, 1.0);
  float tongue = clamp((n * (1.1 + 0.35 * surge) - h) * 2.2, 0.0, 1.0);
  float inner = smoothstep(-3.0, 0.0, d) * (1.0 - smoothstep(0.0, 1.5, d));
  float base = exp(-abs(d) / 2.0);
  float heat = tongue * (1.0 - 0.6 * min(h, 1.0));
  heat = max(heat, base * 0.9);
  heat = max(heat, inner * 0.5);
  heat *= (0.85 + 0.3 * surge) * (0.7 + 0.3 * uLevel);

  // Embers: sparse bright specks drifting outward above the flames.
  vec2 eg = vec2(flow / 9.0, (d - uTime * 34.0) / 9.0);
  vec2 cell = floor(eg);
  vec2 f = fract(eg) - 0.5;
  float r = hash(cell);
  vec2 jitter = vec2(hash(cell + 3.1), hash(cell + 7.7)) - 0.5;
  float ember = r > 0.86 ? 1.0 - smoothstep(0.04, 0.13, length(f - jitter * 0.6)) : 0.0;
  ember *= smoothstep(reach * 0.3, reach * 0.8, d) *
           (1.0 - smoothstep(reach * 1.2, reach * 1.8, d));

  // Color by heat (red tips, orange body, gold and a pale core at the
  // rim); a cooling rim slides toward ember red.
  float q = clamp(heat * mix(0.45, 1.0, uHeat), 0.0, 1.0);
  vec3 col = mix(uEmber, uWarm, smoothstep(0.12, 0.45, q));
  col = mix(col, uMid, smoothstep(0.45, 0.75, q));
  col = mix(col, uCore, smoothstep(0.86, 1.0, q));
  // A weaker fire is smaller and cooler, not fainter (a faint orange over
  // the violet sky reads as mud); it fades out only near level 0.
  float alpha = smoothstep(0.03, 0.3, heat) * smoothstep(0.0, 0.15, uLevel);
  // Premultiplied, drawn source-over (additive light over the violet sky
  // turned the reds pink); embers add a little light on top.
  float e = ember * uLevel * uHeat;
  vec3 emberCol = mix(uWarm, uCore, 0.4);
  fragColor = vec4(col * alpha * (1.0 - e) + emberCol * e, max(alpha, e));
}
