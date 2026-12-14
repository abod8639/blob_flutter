/// Particle Blob Fragment Shader
///
/// Applies a dynamic or static, customizable gradient to all blob particles.
/// Supports Linear, Radial, and Sweep gradients with up to 4 colors,
/// customizable alignment/position, and controllable wave animation speed.
///
/// Uniform layout (flat float index via setFloat):
///   0-1  : uResolution          (vec2)  — viewport size in pixels
///   2    : uTime                (float) — elapsed animation time
///   3-6  : uColor1              (vec4)  — 1st color (RGBA, normalized)
///   7-10 : uColor2              (vec4)  — 2nd color (RGBA, normalized)
///   11-14: uColor3              (vec4)  — 3rd color (RGBA, normalized)
///   15-18: uColor4              (vec4)  — 4th color (RGBA, normalized)
///   19-22: uColor5              (vec4)  — 5th color (RGBA, normalized)
///   23-26: uColor6              (vec4)  — 6th color (RGBA, normalized)
///   27-30: uColor7              (vec4)  — 7th color (RGBA, normalized)
///   31-34: uColor8              (vec4)  — 8th color (RGBA, normalized)
///   35-36: uGradientStart       (vec2)  — normalized UV start / center [0.0, 1.0]
///   37-38: uGradientEnd         (vec2)  — normalized UV end / radius
///   39   : uColorAnimationSpeed (float) — color animation speed (0.0 = static)
///   40   : uGradientType        (float) — 0.0 = Linear, 1.0 = Radial, 2.0 = Sweep
///   41   : uWaveIntensity       (float) — wave shimmer intensity (0.0 = pure gradient, 1.0 = liquid)
///   42   : uColorCount          (float) — number of active colors (1.0 to 8.0)
///   43-46: uStops1              (vec4)  — color stops 1 to 4 [0.0, 1.0]
///   47-50: uStops2              (vec4)  — color stops 5 to 8 [0.0, 1.0]
///   51-52: uRotation            (vec2)  — rotation angles (pitch X, yaw Y) in radians
///   53-54: uBlobCenter          (vec2)  — center coordinates in canvas pixels
///   55   : uBlobRadius          (float) — effective sphere radius in canvas pixels
///   56   : uColor3D             (float) — 1.0 = 3D object-space shading, 0.0 = 2D fallback
///   57   : uRimLight            (float) — Fresnel edge highlight intensity (0.0 = off)
///
/// Total: 58 floats.

#version 460 core

precision highp float;

#include <flutter/runtime_effect.glsl>

// ── Mathematical Constants ────────────────────────────────────────────────────
const float PI     = 3.14159265358979;
const float TWO_PI = 6.28318530717958;

// ── Uniforms ─────────────────────────────────────────────────────────────────
uniform vec2  uResolution;
uniform float uTime;
uniform vec4  uColor1;
uniform vec4  uColor2;
uniform vec4  uColor3;
uniform vec4  uColor4;
uniform vec4  uColor5;
uniform vec4  uColor6;
uniform vec4  uColor7;
uniform vec4  uColor8;
uniform vec2  uGradientStart;
uniform vec2  uGradientEnd;
uniform float uColorAnimationSpeed;
uniform float uGradientType;
uniform float uWaveIntensity;
uniform float uColorCount;
uniform vec4  uStops1;
uniform vec4  uStops2;
uniform vec2  uRotation;
uniform vec2  uBlobCenter;
uniform float uBlobRadius;
uniform float uColor3D;
uniform float uRimLight;

out vec4 fragColor;

// ── Colour Evaluation ─────────────────────────────────────────────────────────
//
// Evaluates colors based on custom gradient stops (uStops1, uStops2) and uColorCount.
// If stops are evenly distributed, behaves identically to equidistant interpolation.
// If custom stops are specified (e.g. [0.0, 0.2, 1.0]), interpolates strictly within
// the matched stop interval.
vec4 evaluateColor(float t) {
    if (uColorCount <= 1.5) {
        return uColor1;
    }

    float s0 = uStops1.x;
    float s1 = uStops1.y;
    float s2 = uStops1.z;
    float s3 = uStops1.w;
    float s4 = uStops2.x;
    float s5 = uStops2.y;
    float s6 = uStops2.z;
    float s7 = uStops2.w;

    if (t <= s0) {
        return uColor1;
    }

    if (uColorCount <= 2.5 || t <= s1) {
        float d = max(s1 - s0, 0.00001);
        float f = clamp((t - s0) / d, 0.0, 1.0);
        return mix(uColor1, uColor2, f);
    }
    if (uColorCount <= 3.5 || t <= s2) {
        float d = max(s2 - s1, 0.00001);
        float f = clamp((t - s1) / d, 0.0, 1.0);
        return mix(uColor2, uColor3, f);
    }
    if (uColorCount <= 4.5 || t <= s3) {
        float d = max(s3 - s2, 0.00001);
        float f = clamp((t - s2) / d, 0.0, 1.0);
        return mix(uColor3, uColor4, f);
    }
    if (uColorCount <= 5.5 || t <= s4) {
        float d = max(s4 - s3, 0.00001);
        float f = clamp((t - s3) / d, 0.0, 1.0);
        return mix(uColor4, uColor5, f);
    }
    if (uColorCount <= 6.5 || t <= s5) {
        float d = max(s5 - s4, 0.00001);
        float f = clamp((t - s4) / d, 0.0, 1.0);
        return mix(uColor5, uColor6, f);
    }
    if (uColorCount <= 7.5 || t <= s6) {
        float d = max(s6 - s5, 0.00001);
        float f = clamp((t - s5) / d, 0.0, 1.0);
        return mix(uColor6, uColor7, f);
    }

    float d = max(s7 - s6, 0.00001);
    float f = clamp((t - s6) / d, 0.0, 1.0);
    return mix(uColor7, uColor8, f);
}

// ── Main ──────────────────────────────────────────────────────────────────────
void main() {
    vec2 fragCoord = FlutterFragCoord().xy;
    vec2 uv = fragCoord / uResolution;

    float t = 0.0;

    if (uColor3D > 0.5 && uBlobRadius > 0.001) {
        // Normalized 2D offset from blob center in [-1.0, 1.0] range
        vec2 offset = (fragCoord - uBlobCenter) / uBlobRadius;

        // Soft front-facing normal. A hard hemisphere (z = sqrt(1 - d²)) has
        // an infinitely steep edge at the base radius, which showed up as a
        // ring once noise pushed particles past it. This stays smooth for any
        // distance, approaches the silhouette asymptotically and keeps every
        // component in [-1, 1] so the gradient never clamps.
        vec3 normal = normalize(vec3(offset.x, offset.y, 0.8));

        // Inverse 3D Rotation to transform from view-space back to object-space:
        // 1. Rotate around Y (yaw) by -uRotation.y
        float cosY = cos(-uRotation.y);
        float sinY = sin(-uRotation.y);
        vec3 rotY = vec3(
            normal.x * cosY + normal.z * sinY,
            normal.y,
            -normal.x * sinY + normal.z * cosY
        );

        // 2. Rotate around X (pitch) by -uRotation.x
        float cosX = cos(-uRotation.x);
        float sinX = sin(-uRotation.x);
        vec3 objSpace = vec3(
            rotY.x,
            rotY.y * cosX - rotY.z * sinX,
            rotY.y * sinX + rotY.z * cosX
        );

        if (uGradientType < 0.5) {
            // Linear gradient in 3D: projected along gradient direction
            vec2 dir = uGradientEnd - uGradientStart;
            float len = length(dir);
            vec2 unitDir = len > 0.0001 ? (dir / len) : vec2(0.0, 1.0);
            t = (dot(objSpace.xy, unitDir) + 1.0) * 0.5;
        } else if (uGradientType < 1.5) {
            // Radial gradient in 3D: distance from 3D object center
            float r = max(uGradientEnd.x, 0.001);
            t = length(objSpace.xy) / r;
        } else {
            // Sweep / Angular gradient in 3D: rotates 360° around object Y-axis
            float angle = atan(objSpace.z, objSpace.x); // [-PI, PI]
            t = (angle + PI) / TWO_PI;
        }

        // 3D Organic Wave Shimmer
        if (uColorAnimationSpeed > 0.0 && uWaveIntensity > 0.0) {
            float anim    = uTime * uColorAnimationSpeed;
            float wave1   = sin(objSpace.x * PI * 2.0 + anim * 0.8) * 0.08;
            float wave2   = cos(objSpace.y * PI * 2.0 - anim * 0.6) * 0.06;
            float shimmer = sin((objSpace.x + objSpace.y + objSpace.z) * TWO_PI + anim * 1.5) * 0.03;
            t += (wave1 + wave2 + shimmer) * min(uWaveIntensity, 2.0);
        }
    } else {
        if (uGradientType < 0.5) {
            // Linear gradient from uGradientStart to uGradientEnd
            vec2  dir   = uGradientEnd - uGradientStart;
            float lenSq = dot(dir, dir);
            t = lenSq > 0.00001
                ? dot(uv - uGradientStart, dir) / lenSq
                : uv.y;

        } else if (uGradientType < 1.5) {
            // Radial gradient centred on uGradientStart, radius = uGradientEnd.x
            float r = max(uGradientEnd.x, 0.001);
            t = length(uv - uGradientStart) / r;

        } else {
            // Sweep / Angular gradient around uGradientStart
            vec2  dir   = uv - uGradientStart;
            float angle = atan(dir.y, dir.x);          // [-PI, PI]
            t = (angle + PI) / TWO_PI;
        }

        // Wave shimmer — smooth, organic chromatic liquid effect
        if (uColorAnimationSpeed > 0.0 && uWaveIntensity > 0.0) {
            float anim    = uTime * uColorAnimationSpeed;
            float wave1   = sin(uv.x * PI * 2.0 + anim * 0.8) * 0.08;
            float wave2   = cos(uv.y * PI * 2.0 - anim * 0.6) * 0.06;
            float shimmer = sin((uv.x + uv.y) * TWO_PI + anim * 1.5) * 0.03;
            t += (wave1 + wave2 + shimmer) * min(uWaveIntensity, 2.0);
        }
    }

    vec4 col = evaluateColor(clamp(t, 0.0, 1.0));
    if (uColor3D > 0.5 && uBlobRadius > 0.001 && uRimLight > 0.0) {
        vec2 offset = (fragCoord - uBlobCenter) / uBlobRadius;
        float edge = clamp(dot(offset, offset), 0.0, 1.0);
        float fresnel = pow(edge, 1.5) * uRimLight * 0.65;
        col.rgb = clamp(col.rgb + vec3(fresnel) * mix(col.rgb, vec3(1.0), 0.5), 0.0, 1.0);
    }
    fragColor = col;
}
