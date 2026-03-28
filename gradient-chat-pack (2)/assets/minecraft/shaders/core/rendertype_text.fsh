#version 330

#moj_import <minecraft:fog.glsl>
#moj_import <minecraft:dynamictransforms.glsl>
#moj_import <minecraft:globals.glsl>

uniform sampler2D Sampler0;

in float sphericalVertexDistance;
in float cylindricalVertexDistance;
in vec4 vertexColor;
in vec4 rawColor;
in vec2 texCoord0;

out vec4 fragColor;

// =============================================================================
//  SENTINEL MAP
//  Each sentinel triggers a different visual effect.
//  Add a matching entry in your plugin's rank→sentinel config.
//
//  #FD0D00  →  MODE 1: Rainbow scroll      (all ranks / default animated)
//  #FD0D01  →  MODE 2: Fire                (e.g. highest donor rank)
//  #FD0D02  →  MODE 3: Ice / Galaxy        (e.g. second donor rank)
//  #FD0D03  →  MODE 4: Gold shimmer        (e.g. VIP rank)
//  #FD0D04  →  MODE 5: Two-color pulse     (e.g. staff)
//  #FD0D05  →  MODE 6: Pastel wave         (e.g. helper / low rank)
// =============================================================================

const float TOL = 0.008;

vec3 rgb255(float r, float g, float b) { return vec3(r/255.0, g/255.0, b/255.0); }

bool isSentinel(vec3 col, vec3 target) {
    return all(lessThan(abs(col - target), vec3(TOL)));
}

int getMode(vec3 col) {
    if (isSentinel(col, rgb255(253.0, 13.0, 0.0))) return 1; // rainbow scroll
    if (isSentinel(col, rgb255(253.0, 13.0, 1.0))) return 2; // fire
    if (isSentinel(col, rgb255(253.0, 13.0, 2.0))) return 3; // ice / galaxy
    if (isSentinel(col, rgb255(253.0, 13.0, 3.0))) return 4; // gold shimmer
    if (isSentinel(col, rgb255(253.0, 13.0, 4.0))) return 5; // two-color pulse
    if (isSentinel(col, rgb255(253.0, 13.0, 5.0))) return 6; // pastel wave
    return 0;
}

// =============================================================================
//  HELPERS
// =============================================================================

vec3 hsv2rgb(vec3 c) {
    vec4 K = vec4(1.0, 2.0 / 3.0, 1.0 / 3.0, 3.0);
    vec3 p = abs(fract(c.xxx + K.xyz) * 6.0 - K.www);
    return c.z * mix(K.xxx, clamp(p - K.xxx, 0.0, 1.0), c.y);
}

float timeSeconds() {
    return GameTime * 24000.0 / 20.0;
}

float pulsePhased(float speed, float phase) {
    return (sin(GameTime * 24000.0 * speed + phase) + 1.0) * 0.5;
}

// Shadow pass has ColorModulator.a near 0.25; normal text is 1.0
float shadowDim() {
    return ColorModulator.a < 0.5 ? 0.25 : 1.0;
}

// =============================================================================
//  EFFECTS
// =============================================================================

// MODE 1 — Rainbow scroll
vec3 effectRainbow(float sx) {
    float hue = fract(sx * 1.5 - timeSeconds() * 0.4);
    return hsv2rgb(vec3(hue, 0.90, 1.0));
}

// MODE 2 — Fire  (reds → oranges → yellows, with flicker)
vec3 effectFire(float sx) {
    float t       = timeSeconds();
    float hue     = fract(sx * 0.4 - t * 0.15) * 0.12;
    float flicker = 0.85 + 0.15 * pulsePhased(8.0, sx * 12.0);
    return hsv2rgb(vec3(hue, 1.0, flicker));
}

// MODE 3 — Ice / Galaxy  (blues → cyans → purples, shimmer)
vec3 effectIce(float sx) {
    float t       = timeSeconds();
    float hue     = 0.55 + fract(sx * 0.6 - t * 0.2) * 0.25;
    float shimmer = 0.80 + 0.20 * pulsePhased(3.0, sx * 8.0);
    return hsv2rgb(vec3(hue, 0.85, shimmer));
}

// MODE 4 — Gold shimmer  (gold base, bright sweep wave)
vec3 effectGold(float sx) {
    float t    = timeSeconds();
    float wave = exp(-50.0 * pow(fract(sx - t * 0.6) - 0.5, 2.0));
    float bri  = 0.75 + 0.25 * wave;
    float sat  = mix(0.95, 0.5, wave);
    return hsv2rgb(vec3(0.115, sat, bri));
}

// MODE 5 — Two-color pulse  (purple ↔ cyan cross-fade — swap for brand colors)
vec3 effectPulse(float sx) {
    vec3 colorA = rgb255(140.0,   0.0, 255.0); // purple
    vec3 colorB = rgb255(  0.0, 220.0, 255.0); // cyan
    float mix01 = pulsePhased(0.4, sx * 2.0);
    return mix(colorA, colorB, smoothstep(0.0, 1.0, mix01));
}

// MODE 6 — Pastel wave  (soft desaturated rainbow, subtle)
vec3 effectPastel(float sx) {
    float hue = fract(sx * 1.2 - timeSeconds() * 0.25);
    return hsv2rgb(vec3(hue, 0.45, 1.0));
}

// =============================================================================
//  MAIN
// =============================================================================

void main() {
    vec4 texSample = texture(Sampler0, texCoord0);

    if (texSample.a < 0.1) {
        discard;
    }

    int mode = getMode(rawColor.rgb);
    vec4 color;

    if (mode > 0) {
        float sx = gl_FragCoord.x / ScreenSize.x;

        vec3 gradientRGB;
        if      (mode == 1) gradientRGB = effectRainbow(sx);
        else if (mode == 2) gradientRGB = effectFire(sx);
        else if (mode == 3) gradientRGB = effectIce(sx);
        else if (mode == 4) gradientRGB = effectGold(sx);
        else if (mode == 5) gradientRGB = effectPulse(sx);
        else                gradientRGB = effectPastel(sx);

        gradientRGB *= shadowDim();
        color = vec4(gradientRGB * texSample.a, texSample.a * rawColor.a);
    } else {
        color = texSample * vertexColor * ColorModulator;
    }

    fragColor = apply_fog(
        color,
        sphericalVertexDistance,
        cylindricalVertexDistance,
        FogEnvironmentalStart,
        FogEnvironmentalEnd,
        FogRenderDistanceStart,
        FogRenderDistanceEnd,
        FogColor
    );
}
