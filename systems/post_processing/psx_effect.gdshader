
shader_type canvas_item;

uniform sampler2D SCREEN_TEXTURE : hint_screen_texture, filter_nearest, repeat_disable;

// Resolution and color
uniform int resolution_x = 320;
uniform int resolution_y = 240;
uniform int color_bit_depth = 4;
uniform float dither_strength = 0.03;

// Jitter
uniform float jitter_amount = 0.008;
uniform float jitter_speed = 1.2;
uniform float jitter_frequency = 180.0;

// Chromatic aberration and vignette
uniform float chromatic_aberration_strength : hint_range(0.0, 0.1) = 0.015;
uniform float vignette_strength : hint_range(0.0, 1.0) = 0.8;
uniform float vignette_radius : hint_range(0.0, 2.0) = 0.9;

// Highlight expansion
uniform int glow_thickness : hint_range(0, 8, 1) = 1;
uniform float glow_threshold : hint_range(0.0, 1.0, 0.01) = 0.8;
uniform float glow_strength : hint_range(0.0, 1.0, 0.01) = 1.0;


float hash(vec2 p) {
    return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453123);
}


vec2 psx_jitter(vec2 uv) {
    float t = floor(TIME * jitter_speed * 8.0) / 8.0;

    float h_shake = hash(vec2(floor(uv.y * jitter_frequency), t)) - 0.5;
    h_shake *= jitter_amount * 0.75;

    float v_shake = hash(vec2(floor(uv.x * jitter_frequency * 0.4), t)) - 0.5;
    v_shake *= jitter_amount * 0.35;

    float micro = hash(uv * 600.0 + t) - 0.5;
    micro *= jitter_amount * 0.1;

    return uv + vec2(h_shake + micro, v_shake + micro);
}


// Expand sufficiently bright pixels using neighboring samples.
vec3 expand_highlights(vec2 uv, vec2 pixel_size) {
    vec3 original = texture(SCREEN_TEXTURE, clamp(uv, vec2(0.0), vec2(1.0))).rgb;
    vec3 brightest = original;
    float best = max(original.r, max(original.g, original.b));

    if (glow_thickness <= 0 || glow_strength <= 0.0) {
        return original;
    }

    // Eight directions, sampled up to the selected radius.
    for (int i = 1; i <= 8; i++) {
        if (i > glow_thickness) {
            break;
        }

        float r = float(i);
        vec2 offsets[8] = vec2[8](
            vec2( r,  0.0),
            vec2(-r,  0.0),
            vec2( 0.0,  r),
            vec2( 0.0, -r),
            vec2( r,  r),
            vec2(-r,  r),
            vec2( r, -r),
            vec2(-r, -r)
        );

        for (int j = 0; j < 8; j++) {
            vec2 sample_uv = clamp(uv + offsets[j] * pixel_size, vec2(0.0), vec2(1.0));
            vec3 sample_color = texture(SCREEN_TEXTURE, sample_uv).rgb;
            float brightness = max(sample_color.r, max(sample_color.g, sample_color.b));

            if (brightness >= glow_threshold && brightness > best) {
                brightest = sample_color;
                best = brightness;
            }
        }
    }

    return mix(original, brightest, glow_strength);
}


void fragment() {
    // Snap to the PSX pixel grid.
    vec2 px = vec2(1.0 / float(max(resolution_x, 1)), 1.0 / float(max(resolution_y, 1)));
    vec2 uv = floor(SCREEN_UV / px) * px + px * 0.5;

    uv = psx_jitter(uv);

    // Original chromatic aberration.
    vec3 col;

    if (chromatic_aberration_strength > 0.001) {
        vec2 offset = (uv - 0.5) * chromatic_aberration_strength;

        col.r = texture(SCREEN_TEXTURE, clamp(uv + offset, vec2(0.0), vec2(1.0))).r;
        col.g = texture(SCREEN_TEXTURE, clamp(uv, vec2(0.0), vec2(1.0))).g;
        col.b = texture(SCREEN_TEXTURE, clamp(uv - offset, vec2(0.0), vec2(1.0))).b;
    } else {
        col = texture(SCREEN_TEXTURE, clamp(uv, vec2(0.0), vec2(1.0))).rgb;
    }

    // Expand highlights before color reduction.
    if (glow_thickness > 0 && glow_strength > 0.0) {
        vec3 expanded = expand_highlights(uv, px);
        vec3 original = texture(SCREEN_TEXTURE, clamp(uv, vec2(0.0), vec2(1.0))).rgb;
        col = max(col, col + max(expanded - original, vec3(0.0)));
    }

    // Reduce color depth.
    float levels = pow(2.0, float(color_bit_depth));
    col = floor(col * levels) / levels;

    // Vignette.
    if (vignette_strength > 0.0) {
        float dist = distance(SCREEN_UV, vec2(0.5));
        float vignette = 1.0 - vignette_strength * smoothstep(vignette_radius * 0.5, vignette_radius, dist);
        col *= vignette;
    }

    // Dither.
    if (dither_strength > 0.0) {
        float noise = hash(SCREEN_UV * 80.0 + floor(TIME * 50.0));
        col += (noise - 0.5) * dither_strength;
    }

    COLOR = vec4(col, 1.0);
}