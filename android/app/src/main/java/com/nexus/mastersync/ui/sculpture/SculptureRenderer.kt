package com.nexus.mastersync.ui.sculpture

import android.opengl.GLES20
import java.nio.ByteBuffer
import java.nio.ByteOrder
import java.nio.FloatBuffer
import kotlin.math.PI
import kotlin.math.cos
import kotlin.math.min
import kotlin.math.sin

/** The projection of the shader, on the CPU: particles ride the real guide of each blade and need the same transform. */
internal object SculptureProjection {
    private fun rotate(p: FloatArray, pitch: Float, yaw: Float, roll: Float, out: FloatArray) {
        val cp = cos(pitch); val sp = sin(pitch); val cy = cos(yaw); val sy = sin(yaw); val cr = cos(roll); val sr = sin(roll)
        val y = p[1] * cp - p[2] * sp
        val z = p[1] * sp + p[2] * cp
        val x = p[0] * cy + z * sy
        out[0] = x * cr - y * sr; out[1] = x * sr + y * cr; out[2] = -p[0] * sy + z * cy
    }

    /** Writes clip-space x, y and depth in [0, 1] (smaller is closer) for a mesh point of the blade [side] (-1 or 1). */
    fun project(point: FloatArray, side: Float, pose: SculpturePose, aspect: Float, out: FloatArray) {
        val pivot = floatArrayOf(side * 0.62f, side * 0.30f, 0f)
        val local = floatArrayOf(point[0] - pivot[0], point[1] - pivot[1], point[2] - pivot[2])
        val twist = pose.twist * side
        val tw = FloatArray(3)
        rotate(local, twist * 0.44f, twist, twist * 0.32f, tw)
        val blade = floatArrayOf(tw[0] + pivot[0] + side * pose.gap,
            tw[1] + pivot[1] + side * (pose.gap * 0.33f + pose.drift * 0.35f), tw[2] + pivot[2])
        val xyz = FloatArray(3)
        rotate(blade, pose.pitch, pose.yaw, pose.roll, xyz)
        xyz[1] += pose.drift
        val persp = 5.5f / (5.5f - xyz[2])
        val separation = smoothstep(0.025f, 0.29f, pose.gap)
        val safeAspect = 1.04f + (1.2f - 1.04f) * separation
        val fit = pose.fit * min(1f, aspect / safeAspect)
        out[0] = xyz[0] * min(1f, 1f / aspect) * fit * persp
        out[1] = xyz[1] * min(1f, aspect) * fit * persp
        out[2] = 0.5f - xyz[2] * 0.145f
    }

    private fun smoothstep(a: Float, b: Float, x: Float): Float {
        val t = ((x - a) / (b - a)).coerceIn(0f, 1f); return t * t * (3f - 2f * t)
    }
}

/**
 * Draws the sculpture with OpenGL ES 2.0 (every Android device that runs this app has it). The ribbon shader is the
 * chrome reflection model of Chrome.metal: a softbox, a strip light, a glint and a grazing rim, reflected off the
 * real normals of escultura.mesh, in grey only; color appears only for an event that states something.
 * Must be used from a single thread that owns the GL context.
 */
internal class SculptureRenderer(private val mesh: SculptureMesh, private val density: Float) {
    private var ribbon = 0; private var spark = 0; private var orbitProgram = 0
    private var vbo = 0
    private val orbitBuffer: FloatBuffer
    private val sparkBuffer: FloatBuffer = ByteBuffer.allocateDirect(PARTICLES * 4 * 4).order(ByteOrder.nativeOrder()).asFloatBuffer()
    private val sparkData = FloatArray(PARTICLES * 4)
    private val scratch = FloatArray(3)
    private val point = FloatArray(3)

    init {
        val data = FloatArray(ORBIT_STEPS * 2 * 2)
        for (i in 0 until ORBIT_STEPS * 2) { data[i * 2] = (i / 2).toFloat() / (ORBIT_STEPS - 1); data[i * 2 + 1] = if (i % 2 == 0) -1f else 1f }
        orbitBuffer = ByteBuffer.allocateDirect(data.size * 4).order(ByteOrder.nativeOrder()).asFloatBuffer().put(data)
        orbitBuffer.position(0)
    }

    fun create() {
        ribbon = program(RIBBON_VERTEX, RIBBON_FRAGMENT)
        spark = program(SPARK_VERTEX, SPARK_FRAGMENT)
        orbitProgram = program(ORBIT_VERTEX, ORBIT_FRAGMENT)
        val ids = IntArray(1)
        GLES20.glGenBuffers(1, ids, 0)
        vbo = ids[0]
        GLES20.glBindBuffer(GLES20.GL_ARRAY_BUFFER, vbo)
        mesh.vertices.position(0)
        GLES20.glBufferData(GLES20.GL_ARRAY_BUFFER, mesh.total * SculptureMesh.STRIDE * 4, mesh.vertices, GLES20.GL_STATIC_DRAW)
    }

    fun release() {
        GLES20.glDeleteProgram(ribbon); GLES20.glDeleteProgram(spark); GLES20.glDeleteProgram(orbitProgram)
        GLES20.glDeleteBuffers(1, intArrayOf(vbo), 0)
    }

    fun draw(width: Int, height: Int, dark: Boolean, pose: SculpturePose, forward: Boolean) {
        val aspect = width.toFloat() / height
        GLES20.glViewport(0, 0, width, height)
        GLES20.glClearColor(0f, 0f, 0f, 0f)
        GLES20.glClear(GLES20.GL_COLOR_BUFFER_BIT or GLES20.GL_DEPTH_BUFFER_BIT)
        GLES20.glEnable(GLES20.GL_DEPTH_TEST)
        GLES20.glDepthFunc(GLES20.GL_LESS)
        GLES20.glDisable(GLES20.GL_BLEND)

        GLES20.glUseProgram(ribbon)
        GLES20.glBindBuffer(GLES20.GL_ARRAY_BUFFER, vbo)
        val stride = SculptureMesh.STRIDE * 4
        val position = GLES20.glGetAttribLocation(ribbon, "aPos")
        val normal = GLES20.glGetAttribLocation(ribbon, "aNormal")
        val path = GLES20.glGetAttribLocation(ribbon, "aPath")
        GLES20.glEnableVertexAttribArray(position); GLES20.glVertexAttribPointer(position, 3, GLES20.GL_FLOAT, false, stride, 0)
        GLES20.glEnableVertexAttribArray(normal); GLES20.glVertexAttribPointer(normal, 3, GLES20.GL_FLOAT, false, stride, 12)
        GLES20.glEnableVertexAttribArray(path); GLES20.glVertexAttribPointer(path, 1, GLES20.GL_FLOAT, false, stride, 24)
        uniform4(ribbon, "uCamera", aspect, pose.pitch, pose.yaw, pose.gap)
        uniform4(ribbon, "uMovement", pose.roll, pose.twist, pose.drift, pose.sheen)
        uniform4(ribbon, "uAccent", pose.eventId.toFloat(), pose.eventLight, pose.particles, 0f)
        uniform4(ribbon, "uOrbit", pose.orbitHead, pose.orbit, 0f, 1f)
        uniform4(ribbon, "uEventColor", pose.eventColor[0], pose.eventColor[1], pose.eventColor[2], 0f)
        var first = 0
        for (blade in 0..1) {
            uniform4(ribbon, "uState", if (dark) 1f else 0f, pose.eventPhase, blade.toFloat(), pose.fit)
            GLES20.glDrawArrays(GLES20.GL_TRIANGLES, first, mesh.counts[blade])
            first += mesh.counts[blade]
        }
        GLES20.glDisableVertexAttribArray(position); GLES20.glDisableVertexAttribArray(normal); GLES20.glDisableVertexAttribArray(path)
        GLES20.glBindBuffer(GLES20.GL_ARRAY_BUFFER, 0)

        GLES20.glEnable(GLES20.GL_BLEND)
        GLES20.glBlendFunc(GLES20.GL_ONE, GLES20.GL_ONE_MINUS_SRC_ALPHA)
        GLES20.glDepthMask(false)
        if (pose.orbit > 0.01f) drawOrbit(aspect, dark, pose)
        if (pose.particles > 0.01f) drawParticles(aspect, dark, pose, forward)
        GLES20.glDepthMask(true)
    }

    private fun drawOrbit(aspect: Float, dark: Boolean, pose: SculpturePose) {
        GLES20.glUseProgram(orbitProgram)
        val attribute = GLES20.glGetAttribLocation(orbitProgram, "aOrbit")
        GLES20.glEnableVertexAttribArray(attribute)
        orbitBuffer.position(0)
        GLES20.glVertexAttribPointer(attribute, 2, GLES20.GL_FLOAT, false, 0, orbitBuffer)
        uniform4(orbitProgram, "uCamera", aspect, 0f, 0f, 0f)
        uniform4(orbitProgram, "uState", if (dark) 1f else 0f, 0f, 0f, 0f)
        uniform4(orbitProgram, "uOrbit", pose.orbitHead, pose.orbit, pose.particlePhase, 1f)
        GLES20.glDrawArrays(GLES20.GL_TRIANGLE_STRIP, 0, ORBIT_STEPS * 2)
        GLES20.glDisableVertexAttribArray(attribute)
    }

    /** Particles run along the guide of the real blades: from one piece across the gap to the other. */
    private fun drawParticles(aspect: Float, dark: Boolean, pose: SculpturePose, forward: Boolean) {
        for (i in 0 until PARTICLES) {
            val lane = (pose.particlePhase + i.toFloat() / PARTICLES) % 1f
            val s = if (forward) lane else 1f - lane
            val u = s * 2f
            val blade = if (u < 1f) 0 else 1
            val t = (u - blade).coerceIn(0f, 1f) * (SculptureMesh.GUIDE_POINTS - 1)
            val i0 = t.toInt().coerceIn(0, SculptureMesh.GUIDE_POINTS - 2)
            val f = t - i0
            val g = mesh.guide[blade]
            for (k in 0..2) point[k] = g[i0 * 3 + k] * (1 - f) + g[(i0 + 1) * 3 + k] * f
            SculptureProjection.project(point, if (blade == 0) -1f else 1f, pose, aspect, scratch)
            val fade = sin(PI.toFloat() * lane)
            val jitter = 0.55f + 0.45f * sin(i * 12.9898f)
            sparkData[i * 4] = scratch[0]; sparkData[i * 4 + 1] = scratch[1]; sparkData[i * 4 + 2] = scratch[2] - 0.004f
            sparkData[i * 4 + 3] = (fade * jitter).coerceIn(0f, 1f)
        }
        sparkBuffer.position(0); sparkBuffer.put(sparkData); sparkBuffer.position(0)
        GLES20.glUseProgram(spark)
        val attribute = GLES20.glGetAttribLocation(spark, "aSpark")
        GLES20.glEnableVertexAttribArray(attribute)
        GLES20.glVertexAttribPointer(attribute, 4, GLES20.GL_FLOAT, false, 0, sparkBuffer)
        uniform4(spark, "uState", if (dark) 1f else 0f, density, 0f, 0f)
        uniform4(spark, "uAccent", 0f, 0f, pose.particles, 0f)
        GLES20.glDrawArrays(GLES20.GL_POINTS, 0, PARTICLES)
        GLES20.glDisableVertexAttribArray(attribute)
    }

    private fun uniform4(program: Int, name: String, a: Float, b: Float, c: Float, d: Float) {
        val location = GLES20.glGetUniformLocation(program, name)
        if (location >= 0) GLES20.glUniform4f(location, a, b, c, d)
    }

    private fun program(vertex: String, fragment: String): Int {
        fun compile(type: Int, source: String): Int {
            val shader = GLES20.glCreateShader(type)
            GLES20.glShaderSource(shader, source); GLES20.glCompileShader(shader)
            val ok = IntArray(1)
            GLES20.glGetShaderiv(shader, GLES20.GL_COMPILE_STATUS, ok, 0)
            check(ok[0] != 0) { "shader: " + GLES20.glGetShaderInfoLog(shader) }
            return shader
        }
        val program = GLES20.glCreateProgram()
        GLES20.glAttachShader(program, compile(GLES20.GL_VERTEX_SHADER, vertex))
        GLES20.glAttachShader(program, compile(GLES20.GL_FRAGMENT_SHADER, fragment))
        GLES20.glLinkProgram(program)
        val ok = IntArray(1)
        GLES20.glGetProgramiv(program, GLES20.GL_LINK_STATUS, ok, 0)
        check(ok[0] != 0) { "link: " + GLES20.glGetProgramInfoLog(program) }
        return program
    }

    private companion object {
        const val PARTICLES = 36
        const val ORBIT_STEPS = 81

        const val PROJECT = """
            uniform vec4 uCamera; uniform vec4 uState; uniform vec4 uMovement;
            vec3 rotateP(vec3 p, float pitch, float yaw, float roll) {
                float cp = cos(pitch), sp = sin(pitch), cy = cos(yaw), sy = sin(yaw), cr = cos(roll), sr = sin(roll);
                float y = p.y * cp - p.z * sp;
                float z = p.y * sp + p.z * cp;
                float x = p.x * cy + z * sy;
                return vec3(x * cr - y * sr, x * sr + y * cr, -p.x * sy + z * cy);
            }
            float bladeSide() { return uState.z == 0.0 ? -1.0 : 1.0; }
            vec3 twistBlade(vec3 p, float side) { float tw = uMovement.y * side; return rotateP(p, tw * .44, tw, tw * .32); }
            vec3 orient(vec3 p) { return rotateP(p, uCamera.y, uCamera.z, uMovement.x); }
            vec4 project(vec3 point) {
                float side = bladeSide();
                vec3 pivot = vec3(side * .62, side * .30, 0.0);
                vec3 blade = twistBlade(point - pivot, side) + pivot;
                blade += vec3(side * uCamera.w, side * (uCamera.w * .33 + uMovement.z * .35), 0.0);
                vec3 xyz = orient(blade) + vec3(0.0, uMovement.z, 0.0);
                float persp = 5.5 / (5.5 - xyz.z);
                float separation = smoothstep(.025, .29, uCamera.w);
                float safeAspect = mix(1.04, 1.2, separation);
                float fit = uState.w * min(1.0, uCamera.x / safeAspect);
                vec2 scale = vec2(min(1.0, 1.0 / uCamera.x), min(1.0, uCamera.x));
                float depth = .5 - xyz.z * .145;
                return vec4(xyz.xy * scale * fit * persp, depth * 2.0 - 1.0, 1.0);
            }
        """

        val RIBBON_VERTEX = """
            precision highp float;
            attribute vec3 aPos; attribute vec3 aNormal; attribute float aPath;
            varying vec3 vNormal; varying float vPath; varying float vHeight;
            $PROJECT
            void main() {
                gl_Position = project(aPos);
                vNormal = orient(twistBlade(aNormal, bladeSide()));
                vPath = aPath; vHeight = aPos.y;
            }
        """.trimIndent()

        // Chrome.metal's ribbon_fragment, for the events this app really has (notice, clipboard, SMS, connected,
        // transfer complete, error). Grey metal; an event adds light, and color only when it carries a meaning.
        val RIBBON_FRAGMENT = """
            #ifdef GL_FRAGMENT_PRECISION_HIGH
            precision highp float;
            #else
            precision mediump float;
            #endif
            uniform vec4 uState; uniform vec4 uMovement; uniform vec4 uAccent; uniform vec4 uOrbit; uniform vec4 uEventColor;
            varying vec3 vNormal; varying float vPath; varying float vHeight;
            void main() {
                vec3 normal = normalize(vNormal);
                vec3 reflected = reflect(vec3(0.0, 0.0, -1.0), normal);
                bool dark = uState.x > .5;
                float keyDistance = reflected.y - .19 - reflected.x * .42 - uMovement.w;
                float edgeDistance = reflected.y + .62 - reflected.x * .18;
                float softbox = exp(-keyDistance * keyDistance / .072);
                float strip = exp(-edgeDistance * edgeDistance / .019);
                float glint = exp(-keyDistance * keyDistance / .0035);
                float highlight = pow(max(0.0, dot(reflected, normalize(vec3(-.48, .46, .73)))), 18.0);
                float grazing = 1.0 - normal.z * normal.z;
                float gray = (dark ? 19.0 : 21.0) + 21.0 * max(0.0, normal.y) +
                             (dark ? 130.0 : 116.0) * softbox + (dark ? 107.0 : 80.0) * strip +
                             44.0 * glint + 79.0 * highlight + (dark ? 54.0 : 37.0) * grazing;
                float hueStrength = 0.0;
                if (abs(uAccent.y) > .001) {
                    float phase = uState.y;
                    float event = uAccent.x;
                    float travel = uState.z == 0.0 ? 1.0 - phase : phase;
                    float dist = vPath - travel;
                    float sweep = exp(-dist * dist / .021);
                    if (event > .5 && event < 2.5) {
                        float link = uState.z * .5 + vPath * .5;
                        float route = link - phase;
                        sweep = exp(-route * route / .014);
                        if (event > 1.5) sweep = max(sweep, .48 * exp(-abs(link - .5) * 12.0));
                    } else if (event > 2.5) {
                        sweep = .52 + .48 * sweep;
                    }
                    gray += 67.0 * uAccent.y * sweep;
                    hueStrength = min(.83, abs(uAccent.y) * (.25 + .9 * sweep));
                }
                float brightness = clamp(gray / 255.0, .035, .98);
                vec3 rgb = vec3(brightness);
                vec3 blue = vec3(.11, .47, 1.0);
                rgb = mix(rgb, blue * (.26 + .72 * brightness), uOrbit.y * grazing * .31);
                rgb = mix(rgb, uEventColor.rgb * (.37 + .63 * brightness), hueStrength);
                gl_FragColor = vec4(rgb, 1.0);
            }
        """.trimIndent()

        val ORBIT_VERTEX = """
            precision highp float;
            attribute vec2 aOrbit;
            uniform vec4 uCamera; uniform vec4 uOrbit;
            varying float vProgress; varying float vEdge;
            void main() {
                float progress = aOrbit.x; float edge = aOrbit.y;
                float phase = -1.19 + progress * 6.2831853 * uOrbit.w;
                vec2 radial = vec2(cos(phase), sin(phase));
                vec2 p = radial * (vec2(.925, .56) + edge * .040);
                vec2 tilted = vec2(p.x * .925 - p.y * .38, p.x * .38 + p.y * .925);
                vec2 fit = vec2(min(1.0, 1.0 / uCamera.x), min(1.0, uCamera.x));
                float depth = .53 + .29 * radial.y;
                gl_Position = vec4((tilted + vec2(0.0, -.035)) * fit, depth * 2.0 - 1.0, 1.0);
                vProgress = progress; vEdge = edge;
            }
        """.trimIndent()

        val ORBIT_FRAGMENT = """
            precision mediump float;
            uniform vec4 uState; uniform vec4 uOrbit;
            varying float vProgress; varying float vEdge;
            void main() {
                float edge = abs(vEdge);
                float core = exp(-edge * edge / .036);
                float glow = (1.0 - smoothstep(.08, 1.0, edge)) * .29;
                float ahead = 1.0 - smoothstep(0.0, .026, vProgress - uOrbit.x);
                float distance = abs(vProgress - uOrbit.x);
                float head = 1.0 - smoothstep(.005, .047, min(distance, 1.0 - distance));
                float grain = .91 + .09 * cos((vProgress - uOrbit.z) * 25.13274);
                float coverage = (core * (.27 + .58 * ahead) + glow * (.30 + .55 * ahead)) * grain;
                coverage = max(coverage, head * (core + glow) * .92);
                bool dark = uState.x > .5;
                vec3 blue = dark ? vec3(.17, .48, 1.0) : vec3(.02, .28, .84);
                vec3 highlight = dark ? vec3(.64, .90, 1.0) : vec3(.12, .51, 1.0);
                float a = clamp(coverage * uOrbit.y, 0.0, 1.0);
                gl_FragColor = vec4(mix(blue, highlight, head * .85) * a, a);
            }
        """.trimIndent()

        val SPARK_VERTEX = """
            precision highp float;
            attribute vec4 aSpark;
            uniform vec4 uState; uniform vec4 uAccent;
            varying float vOpacity;
            void main() {
                gl_Position = vec4(aSpark.xy, aSpark.z * 2.0 - 1.0, 1.0);
                gl_PointSize = (2.5 + 2.1 * uAccent.z) * uState.y;
                vOpacity = aSpark.w * uAccent.z * .82;
            }
        """.trimIndent()

        val SPARK_FRAGMENT = """
            precision mediump float;
            uniform vec4 uState;
            varying float vOpacity;
            void main() {
                float d = length(gl_PointCoord - .5);
                float a = (1.0 - smoothstep(.03, .5, d)) * vOpacity;
                vec3 blue = uState.x > .5 ? vec3(.63, .88, 1.0) : vec3(.04, .33, .82);
                gl_FragColor = vec4(blue * a, a);
            }
        """.trimIndent()
    }
}
