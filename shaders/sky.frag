#version 460 core
// Living Sky (BUILD_PLAN §3.7): a vertical bgMid → bgDeep gradient, two quiet
// fbm nebula layers in bgGlow, and the warm lamp haze in the top-left corner
// with a slow flicker. Light motes are drawn on top in Dart (sky_renderer.dart).
// Every color and number arrives as a uniform from Tokens / Motion, so the
// spec values live in one place (§0.4 rule 3).
//
// Cost (§4.9): the fbm noise is baked once into a tiling texture (uNoise,
// built in Dart) and read with 8 fetches per pixel; the flicker is computed
// once per frame in Dart. No per-pixel noise loops (D037).

#include <flutter/runtime_effect.glsl>

uniform vec2 uSize;          // 0–1   canvas size, px
uniform float uTime;         // 2     seconds (SceneClock), for the dither
uniform float uNebulaTime;   // 3     seconds for the nebula (frozen in reduce-motion)
uniform vec3 uBgMid;         // 4–6
uniform vec3 uBgDeep;        // 7–9
uniform vec3 uBgGlow;        // 10–12
uniform vec3 uLamp;          // 13–15
uniform vec3 uGold;          // 16–18
uniform vec4 uTint;          // 19–22 rgb + strength 0–1 (Prism Clear tint)
uniform float uWarmth;       // 23    0–1 streak warmth toward gold
uniform float uNebulaAlpha;  // 24
uniform float uLampAlpha;    // 25
uniform float uFlick;        // 26    this frame's lamp flicker factor (1 ± flicker)
uniform vec2 uDrift;         // 27–28 nebula drift speeds, UV/s
uniform vec2 uParallax;      // 29–30 px offset (device tilt)
uniform float uNoiseSize;    // 31    texels per side of uNoise
uniform float uNoisePeriod;  // 32    noise units per texture tile
uniform sampler2D uNoise;    // sampler 0: tiling fbm in the red channel

out vec4 fragColor;

// The baked fbm at p (noise units), bilinear with wrap-around: four fetches
// at texel centres, so the tile seam never shows.
float fbmTex(vec2 p) {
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
  vec2 frag = FlutterFragCoord().xy;
  vec2 uv = frag / uSize;
  // Aspect-correct coordinates in screen heights; the far nebula moves with
  // a fraction of the tilt parallax.
  vec2 q = (frag + uParallax * 0.35) / uSize.y;

  // Vertical gradient bgMid (top) → bgDeep (bottom).
  vec3 col = mix(uBgMid, uBgDeep, smoothstep(0.0, 1.0, uv.y));

  // Two slow nebula layers at different angles and scales (§3.7): broad,
  // soft clouds, quiet enough to stay behind the board.
  vec2 a = q * 1.5 + normalize(vec2(0.8, 0.6)) * uDrift.x * uNebulaTime;
  vec2 b = q * 2.6 + normalize(vec2(-0.55, 0.83)) * uDrift.y * uNebulaTime + 3.3;
  float na = fbmTex(a);
  float nb = fbmTex(b);
  float mask = smoothstep(0.36, 0.72, na) * 0.85 + smoothstep(0.42, 0.78, nb) * 0.6;
  mask *= mix(1.0, 0.6, uv.y); // calmer toward the bench
  col = mix(col, uBgGlow, clamp(mask, 0.0, 1.0) * uNebulaAlpha);

  // Lamp: one warm light source off-screen at the top-left (§3.1). Light
  // adds to the sky (it doesn't paint over it), so the corner reads warm;
  // away from the lamp the sky cools slightly (less red), so the scene is
  // warm at the top-left and cool elsewhere, not evenly violet.
  vec2 lampPos = vec2(-0.10, -0.08) * uSize.y;
  float d = length(frag - lampPos) / uSize.y;
  float pool = exp(-d * d * 1.8);
  float haze = pool * uLampAlpha * uFlick;
  // Warm grade under the lamp (hue toward amber, little extra brightness),
  // then the 12% haze of the lamp's own color on top.
  col *= mix(vec3(1.0), vec3(1.30, 1.06, 0.78), pool * 0.55 * uFlick);
  col += uLamp * haze;
  float away = smoothstep(0.25, 1.1, d);
  col *= vec3(1.0 - 0.14 * away, 1.0 - 0.03 * away, 1.0 + 0.05 * away);

  // Gameplay tints: a Prism Clear color, and gold warmth at high streaks.
  col = mix(col, uTint.rgb, uTint.a * 0.22);
  col = mix(col, uGold, uWarmth * 0.16);

  // ±0.5/255 dither against banding in the long dark gradient.
  col += (hash(frag + fract(uTime)) - 0.5) / 255.0;

  fragColor = vec4(col, 1.0);
}
