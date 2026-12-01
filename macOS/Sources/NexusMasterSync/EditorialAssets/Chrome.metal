#include <metal_stdlib>
using namespace metal;

struct Vertex { packed_float3 position; packed_float3 normal; float path; };
struct Frame {
    float4 camera;    // aspect, pitch, yaw, gap
    float4 state;     // theme, pulse phase, blade, scale
    float4 movement;  // roll, blade twist, lift, reflected light
    float4 accent;    // event, strength, particle intensity, reserved
    float4 scanner;   // actual fraction, envelope
    float4 orbit;     // progress, envelope, cycle phase, direction
    float4 eventColor;
};
struct Surface { float4 position [[position]]; float3 normal; float path; float height; };

float3 rotate(float3 point, float pitch, float yaw, float roll) {
    float cp = cos(pitch), sp = sin(pitch);
    float cy = cos(yaw), sy = sin(yaw);
    float cr = cos(roll), sr = sin(roll);
    float y = point.y * cp - point.z * sp;
    float z = point.y * sp + point.z * cp;
    float x = point.x * cy + z * sy;
    return float3(x * cr - y * sr, x * sr + y * cr, -point.x * sy + z * cy);
}

float bladeSide(constant Frame& frame) {
    return frame.state.z == 0 ? -1.0 : 1.0;
}

float3 twistBlade(float3 point, float side, constant Frame& frame) {
    float twist = frame.movement.y * side;
    return rotate(point, twist * .44, twist, twist * .32);
}

float3 orient(float3 point, constant Frame& frame) {
    return rotate(point, frame.camera.y, frame.camera.z, frame.movement.x);
}

float4 project(float3 point, constant Frame& frame) {
    float side = bladeSide(frame);
    // A rigid rotation about each blade's own pivot keeps the original mesh intact.
    float3 pivot = float3(side * .62, side * .30, 0);
    float3 blade = twistBlade(point - pivot, side, frame) + pivot;
    blade += float3(side * frame.camera.w, side * (frame.camera.w * .33 + frame.movement.z * .35), 0);
    float3 xyz = orient(blade, frame) + float3(0, frame.movement.z, 0);
    float perspective = 5.5 / (5.5 - xyz.z);
    // Allow extra room for the blades as they separate, including pointer tilt.
    float separation = smoothstep(.025, .29, frame.camera.w);
    float safeAspect = mix(1.04, 1.2, separation);
    float fit = frame.state.w * min(1.0, frame.camera.x / safeAspect);
    float2 scale = float2(min(1.0, 1.0 / frame.camera.x), min(1.0, frame.camera.x));
    return float4(xyz.xy * scale * fit * perspective, .5 - xyz.z * .145, 1);
}

vertex Surface ribbon_vertex(uint id [[vertex_id]], const device Vertex* vertices [[buffer(0)]], constant Frame& frame [[buffer(1)]]) {
    Vertex v = vertices[id];
    return {project(float3(v.position), frame), orient(twistBlade(float3(v.normal), bladeSide(frame), frame), frame), v.path, v.position.y};
}

fragment float4 ribbon_fragment(Surface surface [[stage_in]], constant Frame& frame [[buffer(1)]]) {
    float3 normal = normalize(surface.normal);
    float3 reflected = reflect(float3(0, 0, -1), normal);
    bool dark = frame.state.x > .5;
    float keyDistance = reflected.y - .19 - reflected.x * .42 - frame.movement.w;
    float edgeDistance = reflected.y + .62 - reflected.x * .18;
    float softbox = exp(-keyDistance * keyDistance / .072);
    float strip = exp(-edgeDistance * edgeDistance / .019);
    float glint = exp(-keyDistance * keyDistance / .0035);
    float highlight = pow(max(0.0, dot(reflected, normalize(float3(-.48, .46, .73)))), 18.0);
    // A stronger grazing reflection models the cut edges against absolute black.
    float grazing = 1 - normal.z * normal.z;
    float gray = (dark ? 19.0 : 21.0) + 21 * max(0.0, normal.y) +
                 (dark ? 130.0 : 116.0) * softbox + (dark ? 107.0 : 80.0) * strip +
                 44 * glint + 79 * highlight + (dark ? 54.0 : 37.0) * grazing;
    float hueStrength = 0;
    if (abs(frame.accent.y) > .001) {
        float phase = frame.state.y;
        float event = frame.accent.x;
        float travel = frame.state.z == 0 ? 1 - phase : phase;
        float distance = surface.path - travel;
        float sweep = exp(-distance * distance / .021);
        if (event == 1 || event == 2) {
            // Clipboard/SMS cross the central gap, instead of sweeping both blades together.
            float link = frame.state.z * .5 + surface.path * .5;
            float route = link - phase;
            sweep = exp(-route * route / .014);
            if (event == 2) sweep = max(sweep, .48 * exp(-abs(link - .5) * 12));
        } else if (event == 7 || event == 8) {
            // Turning the flashlight on lights one face; turning it off withdraws that same reflection.
            float beam = (reflected.y - .24 + phase * .18) * 3;
            sweep = .18 + .82 * exp(-beam * beam);
        } else if (event == 9 || event == 10) {
            float scanLine = surface.height - mix(.8, -.8, phase);
            sweep = exp(-scanLine * scanLine / .034);
        } else if (event >= 3) {
            // Connection and transfer confirmations are broad reflections; an error removes light.
            sweep = .52 + .48 * sweep;
        }
        gray += 67 * frame.accent.y * sweep;
        hueStrength = min(.83, abs(frame.accent.y) * (.25 + .9 * sweep));
    }
    float scanStrength = 0;
    if (frame.scanner.y > .001) {
        // A horizontal reflection advances across the surface with the received bytes.
        float distance = surface.height - mix(.86, -.86, frame.scanner.x);
        scanStrength = frame.scanner.y * exp(-distance * distance / .026);
        gray += 70 * scanStrength;
    }
    float brightness = clamp(gray / 255, .035, .98);
    float3 rgb = float3(brightness);
    float3 violet = float3(.60, .28, 1);
    float3 blue = float3(.11, .47, 1);
    // Keep the highlights of the metal while replacing neutral reflections with event light.
    rgb = mix(rgb, violet * (.36 + .62 * brightness), scanStrength * .76);
    rgb = mix(rgb, blue * (.26 + .72 * brightness), frame.orbit.y * grazing * .31);
    rgb = mix(rgb, frame.eventColor.rgb * (.37 + .63 * brightness), hueStrength);
    return float4(rgb, 1);
}

struct Orbit {
    float4 position [[position]];
    float progress;
    float edge;
};

vertex Orbit orbit_vertex(uint id [[vertex_id]], constant Frame& frame [[buffer(1)]]) {
    float progress = float(id / 2) / 80;
    float edge = (id % 2 == 0) ? -1 : 1;
    float phase = -1.19 + progress * 6.2831853 * frame.orbit.w;
    float2 radial = float2(cos(phase), sin(phase));
    float2 point = radial * (float2(.925, .56) + edge * .040);
    float2 tilted = float2(point.x * .925 - point.y * .38, point.x * .38 + point.y * .925);
    float2 fit = float2(min(1.0, 1.0 / frame.camera.x), min(1.0, frame.camera.x));
    // The depth test hides the far side behind the actual mesh without clipping the near side.
    return {float4((tilted + float2(0, -.035)) * fit, .53 + .29 * radial.y, 1), progress, edge};
}

fragment float4 orbit_fragment(Orbit orbit [[stage_in]], constant Frame& frame [[buffer(1)]]) {
    float edge = abs(orbit.edge);
    float core = exp(-edge * edge / .036);
    float glow = (1 - smoothstep(.08, 1, edge)) * .29;
    float ahead = 1 - smoothstep(0, .026, orbit.progress - frame.orbit.x);
    float distance = abs(orbit.progress - frame.orbit.x);
    float head = 1 - smoothstep(.005, .047, min(distance, 1 - distance));
    float grain = .91 + .09 * cos((orbit.progress - frame.orbit.z) * 25.13274);
    float coverage = (core * (.27 + .58 * ahead) + glow * (.30 + .55 * ahead)) * grain;
    coverage = max(coverage, head * (core + glow) * .92);
    bool dark = frame.state.x > .5;
    float3 blue = dark ? float3(.17, .48, 1) : float3(.02, .28, .84);
    float3 highlight = dark ? float3(.64, .90, 1) : float3(.12, .51, 1);
    return float4(mix(blue, highlight, head * .85), clamp(coverage * frame.orbit.y, 0.0, 1.0));
}

struct Spark { float4 position [[position]]; float size [[point_size]]; float opacity; };

vertex Spark spark_vertex(uint id [[vertex_id]], const device float4* points [[buffer(0)]], constant Frame& frame [[buffer(1)]]) {
    float4 screen = project(points[id].xyz, frame);
    screen.z -= .004;
    return {screen, 2.5 + 2.1 * frame.accent.z, points[id].w * frame.accent.z * .82};
}

fragment float4 spark_fragment(Spark spark [[stage_in]], float2 coord [[point_coord]], constant Frame& frame [[buffer(1)]]) {
    float distance = length(coord - .5);
    float alpha = (1 - smoothstep(.03, .5, distance)) * spark.opacity;
    float3 blue = frame.state.x > .5 ? float3(.63, .88, 1) : float3(.04, .33, .82);
    return float4(blue, alpha);
}
