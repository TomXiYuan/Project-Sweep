shader_type spatial;
render_mode unshaded, fog_disabled, depth_draw_never;

// Pulse data
global uniform sampler2D pulse_data : filter_nearest;
global uniform int pulse_count;

// Screen textures
uniform sampler2D screen_texture : hint_screen_texture, filter_linear;
uniform sampler2D depth_texture : hint_depth_texture, filter_nearest;
uniform sampler2D normal_texture : hint_normal_roughness_texture, filter_nearest;

// Pulse settings
uniform float pulse_brightness = 2.0;

// Angular settings
uniform float horizontal_softness : hint_range(0.0, 0.5, 0.01) = 0.08;
uniform float vertical_softness : hint_range(0.0, 0.5, 0.01) = 0.08;

// Edge settings
uniform bool enable_edges = true;
uniform float edge_lead_distance : hint_range(0.0, 5.0, 0.01) = 0.25;

uniform float depth_threshold : hint_range(0.0, 5.0, 0.01) = 1.5;
uniform float normal_threshold : hint_range(0.0, 1.0, 0.01) = 0.4;
uniform float depth_normal_threshold : hint_range(0.0, 1.0, 0.01) = 0.5;
uniform float depth_normal_threshold_scale : hint_range(0.0, 20.0, 0.1) = 7.0;

// Occlusion classification
uniform float occlusion_threshold : hint_range(0.01, 1.0, 0.01) = 0.12;


// Reconstruct view-space position
vec3 get_view_pos(vec2 uv, mat4 inv_proj) {
    float depth = max(
        texture(depth_texture, uv).r,
        0.000001
    );

    vec3 ndc = vec3(uv * 2.0 - 1.0, depth);

    vec4 view = inv_proj * vec4(ndc, 1.0);

    return view.xyz / view.w;
}


// Smooth angular boundary
float angular_mask(
    float alignment,
    float threshold,
    float softness
) {
    float inner = min(threshold + softness, 1.0);

    // Hard boundary or degenerate fade range
    if (softness <= 0.0 || inner <= threshold) {
        return step(threshold, alignment);
    }

    return smoothstep(
        threshold,
        inner,
        alignment
    );
}


// Combined horizontal and vertical arc mask
float get_arc_mask(
    vec3 world_pos,
    vec3 origin,
    vec3 direction,
    vec3 up,
    float cos_horizontal,
    float cos_vertical
) {
    vec3 offset = world_pos - origin;

    float dist = length(offset);

    if (dist < 0.0001) {
        return 1.0;
    }

    vec3 to_pixel = offset / dist;

    // Project onto the pulse's horizontal plane.
    vec3 horizontal_projection =
        to_pixel - dot(to_pixel, up) * up;

    float horizontal_length =
        length(horizontal_projection);

    // Horizontal angular restriction
    float horizontal_mask = 1.0;

    // Skip restriction for a full 360-degree arc.
    if (cos_horizontal > -0.999999) {
        if (horizontal_length > 0.0001) {
            vec3 horizontal_direction =
                horizontal_projection / horizontal_length;

            float horizontal_alignment = clamp(
                dot(horizontal_direction, direction),
                -1.0,
                1.0
            );

            horizontal_mask = angular_mask(
                horizontal_alignment,
                cos_horizontal,
                horizontal_softness
            );
        }
    }

    // Vertical angular restriction
    float vertical_mask = 1.0;

    // Horizontal projection length equals cos(pitch).
    float vertical_alignment = clamp(
        horizontal_length,
        0.0,
        1.0
    );

    // Skip restriction for a full 180-degree vertical arc.
    if (cos_vertical > 0.000001) {
        vertical_mask = angular_mask(
            vertical_alignment,
            cos_vertical,
            vertical_softness
        );
    }

    return horizontal_mask * vertical_mask;
}


// Detect edges and classify occlusions
float detect_edges(
    vec2 uv,
    mat4 inv_proj,
    out vec3 anchor_view_pos,
    out float occlusion
) {
    vec2 texel =
        1.0 / vec2(textureSize(depth_texture, 0));

    // Fixed edge thickness of 1 pixel
    vec2 bl_uv = clamp(
        uv,
        vec2(0.001),
        vec2(0.999)
    );

    vec2 tr_uv = clamp(
        uv + texel,
        vec2(0.001),
        vec2(0.999)
    );

    vec2 br_uv = clamp(
        uv + vec2(texel.x, 0.0),
        vec2(0.001),
        vec2(0.999)
    );

    vec2 tl_uv = clamp(
        uv + vec2(0.0, texel.y),
        vec2(0.001),
        vec2(0.999)
    );

    // Depth samples
    float dc = texture(depth_texture, uv).r;
    float z0 = texture(depth_texture, bl_uv).r;
    float z1 = texture(depth_texture, tr_uv).r;
    float z2 = texture(depth_texture, br_uv).r;
    float z3 = texture(depth_texture, tl_uv).r;

    bool vc = dc > 0.00001;
    bool v0 = z0 > 0.00001;
    bool v1 = z1 > 0.00001;
    bool v2 = z2 > 0.00001;
    bool v3 = z3 > 0.00001;

    // Reconstruct positions
    vec3 pc = get_view_pos(uv, inv_proj);
    vec3 p0 = get_view_pos(bl_uv, inv_proj);
    vec3 p1 = get_view_pos(tr_uv, inv_proj);
    vec3 p2 = get_view_pos(br_uv, inv_proj);
    vec3 p3 = get_view_pos(tl_uv, inv_proj);

    float dc_linear = -pc.z;
    float d0 = -p0.z;
    float d1 = -p1.z;
    float d2 = -p2.z;
    float d3 = -p3.z;

    // Find nearest and farthest valid visible surfaces
    float nearest = 1e20;
    float farthest = 0.0;

    anchor_view_pos = pc;

    if (vc) {
        nearest = dc_linear;
        farthest = dc_linear;
        anchor_view_pos = pc;
    }

    if (v0) {
        if (d0 < nearest) {
            nearest = d0;
            anchor_view_pos = p0;
        }

        farthest = max(farthest, d0);
    }

    if (v1) {
        if (d1 < nearest) {
            nearest = d1;
            anchor_view_pos = p1;
        }

        farthest = max(farthest, d1);
    }

    if (v2) {
        if (d2 < nearest) {
            nearest = d2;
            anchor_view_pos = p2;
        }

        farthest = max(farthest, d2);
    }

    if (v3) {
        if (d3 < nearest) {
            nearest = d3;
            anchor_view_pos = p3;
        }

        farthest = max(farthest, d3);
    }

    // Classify occlusion boundaries
    bool sky_boundary =
        (vc || v0 || v1 || v2 || v3) &&
        (!vc || !v0 || !v1 || !v2 || !v3);

    float relative_depth_gap = 0.0;

    if (nearest < 1e19) {
        relative_depth_gap =
            (farthest - nearest) / max(nearest, 0.0001);
    }

    occlusion = (
        sky_boundary ||
        relative_depth_gap > occlusion_threshold
    ) ? 1.0 : 0.0;

    // Normal samples
    vec3 nc =
        texture(normal_texture, uv).xyz * 2.0 - 1.0;
    vec3 n0 =
        texture(normal_texture, bl_uv).xyz * 2.0 - 1.0;
    vec3 n1 =
        texture(normal_texture, tr_uv).xyz * 2.0 - 1.0;
    vec3 n2 =
        texture(normal_texture, br_uv).xyz * 2.0 - 1.0;
    vec3 n3 =
        texture(normal_texture, tl_uv).xyz * 2.0 - 1.0;

    // Grazing-angle depth threshold adjustment
    vec3 view_dir = normalize(-pc);

    float n_dot_v =
        1.0 - dot(normalize(n0), view_dir);

    float threshold_01 = clamp(
        (n_dot_v - depth_normal_threshold) /
        max(1.0 - depth_normal_threshold, 0.0001),
        0.0,
        1.0
    );

    float threshold_mod =
        threshold_01 * depth_normal_threshold_scale + 1.0;

    // Roberts Cross depth edge
    float edge_depth = sqrt(
        pow(d1 - d0, 2.0) +
        pow(d3 - d2, 2.0)
    ) * 100.0;

    float depth_thresh =
        depth_threshold * d0 * threshold_mod;

    edge_depth = edge_depth > depth_thresh ? 1.0 : 0.0;

    // Roberts Cross + center normal comparisons
    vec3 nd0 = n1 - n0;
    vec3 nd1 = n3 - n2;

    float roberts_normal = sqrt(
        dot(nd0, nd0) +
        dot(nd1, nd1)
    );

    float center_normal = max(
        max(length(nc - n0), length(nc - n1)),
        max(length(nc - n2), length(nc - n3))
    );

    float edge_normal = roberts_normal;

    edge_normal =
        edge_normal > normal_threshold ? 1.0 : 0.0;

    return max(edge_depth, edge_normal);
}


void vertex() {
    POSITION = vec4(VERTEX.xy, 1.0, 1.0);
}


void fragment() {
	if (pulse_count <= 0) {
        discard;
    }
	
    vec3 scene_color =
        texture(screen_texture, SCREEN_UV).rgb;

    ALBEDO = scene_color;

    int count = min(
        max(pulse_count, 0),
        textureSize(pulse_data, 0).x
    );

    if (count > 0) {
        float depth =
            texture(depth_texture, SCREEN_UV).r;

        bool is_sky = depth <= 0.00001;

        vec3 view_pos = get_view_pos(
            SCREEN_UV,
            INV_PROJECTION_MATRIX
        );

        vec3 world_pos = (
            INV_VIEW_MATRIX * vec4(view_pos, 1.0)
        ).xyz;

        float edges = 0.0;
        float occlusion = 0.0;

        vec3 anchor_world_pos = world_pos;

        if (enable_edges) {
            vec3 anchor_view_pos;

            edges = detect_edges(
                SCREEN_UV,
                INV_PROJECTION_MATRIX,
                anchor_view_pos,
                occlusion
            );

            if (edges > 0.0) {
                anchor_world_pos = (
                    INV_VIEW_MATRIX *
                    vec4(anchor_view_pos, 1.0)
                ).xyz;
            }
        }

        vec3 pulse_glow = vec3(0.0);
        vec3 edge_glow = vec3(0.0);

        for (int i = 0; i < count; i++) {
            // Row 0: Origin + radius
            vec4 pulse = texelFetch(
                pulse_data,
                ivec2(i, 0),
                0
            );

            // Row 1: Color + width
            vec4 appearance = texelFetch(
                pulse_data,
                ivec2(i, 1),
                0
            );

            // Row 2: Pulse properties
            vec4 properties = texelFetch(
                pulse_data,
                ivec2(i, 2),
                0
            );

            // Row 3: Direction + horizontal angle
            vec4 horizontal_data = texelFetch(
                pulse_data,
                ivec2(i, 3),
                0
            );

            // Row 4: Up direction + vertical angle
            vec4 vertical_data = texelFetch(
                pulse_data,
                ivec2(i, 4),
                0
            );

            vec3 origin = pulse.xyz;
            float radius = pulse.w;

            vec3 color = appearance.rgb;
            float width = appearance.a;

            float max_radius = properties.r;
            float speed = properties.g;
            float edge_duration = properties.b;

            vec3 direction = normalize(horizontal_data.xyz);
            float cos_horizontal = horizontal_data.w;

            vec3 up = normalize(vertical_data.xyz);
            float cos_vertical = vertical_data.w;

            // Distance from pulse origin
            float dist = distance(world_pos, origin);

            float progress = clamp(
                radius / max(max_radius, 0.0001),
                0.0,
                1.0
            );

            float fade = 1.0 - smoothstep(
                0.0,
                1.0,
                progress
            );

            // Combined horizontal and vertical mask
            float arc_mask = get_arc_mask(
                world_pos,
                origin,
                direction,
                up,
                cos_horizontal,
                cos_vertical
            );

            // Expanding spherical pulse
            float ring = 1.0 - smoothstep(
                0.0,
                max(width, 0.0001),
                abs(dist - radius)
            );

            // Surface glow
            if (!is_sky) {
                pulse_glow +=
                    color * ring * fade * arc_mask;
            }

            // Edge glow
            if (edges > 0.0) {
                float anchor_dist = distance(
                    anchor_world_pos,
                    origin
                );

                // Angular restriction for foreground anchor
                float anchor_arc_mask = get_arc_mask(
                    anchor_world_pos,
                    origin,
                    direction,
                    up,
                    cos_horizontal,
                    cos_vertical
                );

                float edge_arc_mask = anchor_arc_mask;

                // Occlusions use the foreground anchor.
                // Creases must reach both surfaces.
                float start_dist = anchor_dist;

                if (occlusion < 0.5 && !is_sky) {
                    start_dist = max(dist, anchor_dist);

                    edge_arc_mask = min(
                        arc_mask,
                        anchor_arc_mask
                    );
                }

                float lead = smoothstep(
                    -max(edge_lead_distance, 0.0001),
                    0.0,
                    radius - start_dist
                );

                float time_since_hit =
                    (radius - anchor_dist) /
                    max(speed, 0.0001);

                float decay = 1.0 - smoothstep(
                    0.0,
                    max(edge_duration, 0.0001),
                    time_since_hit
                );

                float in_range = 1.0 - smoothstep(
                    max_radius -
                        max(edge_lead_distance, 0.0001),
                    max_radius,
                    start_dist
                );

                float trail =
                    lead * decay * in_range;

                edge_glow +=
                    color * trail * edge_arc_mask;
            }
        }

        pulse_glow *= pulse_brightness;

        ALBEDO =
            scene_color + pulse_glow + edge_glow;
    }
}