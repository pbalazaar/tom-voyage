import type { Ink } from './ink';
import { Band, type Node, Sprite } from './node';

const VERTEX = `#version 300 es
in vec2 place; in vec2 at; in vec4 tint;
uniform vec4 view;
out highp vec2 uv; out lowp vec4 ink;
void main() { gl_Position = vec4(place * view.xy + view.zw, 0, 1); uv = at; ink = tint; }`;
const FRAGMENT = `#version 300 es
precision mediump float;
in highp vec2 uv; in lowp vec4 ink;
uniform sampler2D sheet;
out vec4 colour;
void main() { colour = texture(sheet, uv) * ink; }`;

// A corner has a place, a place on the sheet and a colour: five numbers of four bytes.
const QUADS = 4096, CORNER = 5, BYTES = CORNER * 4;

/** Draws a scene with WebGL: everything is a rectangle with a piece of a sheet on it, drawn from back to front. */
export class Screen {
  private readonly gl: WebGL2RenderingContext;
  private view!: WebGLUniformLocation;
  private white!: WebGLTexture;
  private readonly room = new ArrayBuffer(QUADS * 4 * BYTES);
  private readonly floats = new Float32Array(this.room);
  private readonly bytes = new Uint8Array(this.room);
  private quads = 0;
  private bound: WebGLTexture | null = null;
  private readonly shown: Node[] = [];
  private width = 0; private height = 0; private pixel = 1; private time = 0;
  lost = false;
  onRestored = () => {};

  constructor(readonly canvas: HTMLCanvasElement) {
    const gl = canvas.getContext('webgl2', { alpha: false, antialias: false, depth: false, stencil: false, powerPreference: 'high-performance' });
    if (!gl) throw new Error('no WebGL');
    this.gl = gl;
    this.setUp();
    canvas.addEventListener('webglcontextlost', e => { e.preventDefault(); this.lost = true; });
    canvas.addEventListener('webglcontextrestored', () => { this.lost = false; this.bound = null; this.setUp(); this.onRestored(); });
  }

  private setUp() {
    const gl = this.gl, program = gl.createProgram()!;
    for (const [kind, text] of [[gl.VERTEX_SHADER, VERTEX], [gl.FRAGMENT_SHADER, FRAGMENT]] as const) {
      const s = gl.createShader(kind)!;
      gl.shaderSource(s, text);
      gl.compileShader(s);
      gl.attachShader(program, s);
    }
    gl.linkProgram(program);
    gl.useProgram(program);
    this.view = gl.getUniformLocation(program, 'view')!;
    gl.bindBuffer(gl.ARRAY_BUFFER, gl.createBuffer());
    gl.bufferData(gl.ARRAY_BUFFER, this.room.byteLength, gl.DYNAMIC_DRAW);
    const corners = new Uint16Array(QUADS * 6);
    for (let q = 0; q < QUADS; q++) corners.set([0, 1, 2, 2, 1, 3].map(k => q * 4 + k), q * 6);
    gl.bindBuffer(gl.ELEMENT_ARRAY_BUFFER, gl.createBuffer());
    gl.bufferData(gl.ELEMENT_ARRAY_BUFFER, corners, gl.STATIC_DRAW);
    for (const [name, size, type, exact, at] of [['place', 2, gl.FLOAT, false, 0], ['at', 2, gl.FLOAT, false, 8], ['tint', 4, gl.UNSIGNED_BYTE, true, 16]] as const) {
      const a = gl.getAttribLocation(program, name);
      gl.enableVertexAttribArray(a);
      gl.vertexAttribPointer(a, size, type, exact, BYTES, at);
    }
    gl.enable(gl.BLEND);
    gl.blendFunc(gl.ONE, gl.ONE_MINUS_SRC_ALPHA);
    this.white = gl.createTexture()!;
    gl.bindTexture(gl.TEXTURE_2D, this.white);
    gl.texImage2D(gl.TEXTURE_2D, 0, gl.RGBA, 1, 1, 0, gl.RGBA, gl.UNSIGNED_BYTE, new Uint8Array([255, 255, 255, 255]));
    gl.texParameteri(gl.TEXTURE_2D, gl.TEXTURE_MIN_FILTER, gl.NEAREST);
  }

  upload(image: ImageBitmap, tiled: boolean): WebGLTexture {
    const gl = this.gl, t = gl.createTexture()!, wrap = tiled ? gl.REPEAT : gl.CLAMP_TO_EDGE;
    gl.bindTexture(gl.TEXTURE_2D, t);
    this.bound = null;
    gl.texImage2D(gl.TEXTURE_2D, 0, gl.RGBA, gl.RGBA, gl.UNSIGNED_BYTE, image);
    gl.texParameteri(gl.TEXTURE_2D, gl.TEXTURE_MIN_FILTER, gl.LINEAR);
    gl.texParameteri(gl.TEXTURE_2D, gl.TEXTURE_WRAP_S, wrap);
    gl.texParameteri(gl.TEXTURE_2D, gl.TEXTURE_WRAP_T, wrap);
    return t;
  }
  free(t: WebGLTexture) { this.gl.deleteTexture(t); if (this.bound === t) this.bound = null; }

  /** `pixel` is the size of a screen pixel in units, `cover` lies over everything. */
  draw(scene: Node, width: number, height: number, pixel: number, back: Ink, cover: Ink, time: number) {
    if (this.lost) return;
    const gl = this.gl;
    [this.width, this.height, this.pixel, this.time] = [width, height, pixel, time];
    gl.viewport(0, 0, this.canvas.width, this.canvas.height);
    gl.clearColor(back.r, back.g, back.b, 1);
    gl.clear(gl.COLOR_BUFFER_BIT);
    gl.uniform4f(this.view, 2 / width, 2 / height, -1, -1);
    this.shown.length = 0;
    this.visit(scene, 1, 0, 0, 1, 0, 0, 1, 0);
    this.shown.sort((a, b) => a.drawnZ - b.drawnZ || a.drawnAfter - b.drawnAfter);
    for (const n of this.shown) if (n instanceof Sprite) this.sprite(n); else this.band(n as Band);
    if (cover.a > 0.002) {
      this.use(this.white);
      this.quad(0, 0, width, 0, 0, height, width, height, 0, 0, 1, 1, this.premultiplied(cover, 1));
    }
    this.flush();
  }

  /** Works out where everything lies, and leaves out what cannot be seen. */
  private visit(n: Node, a: number, b: number, c: number, d: number, x: number, y: number, strength: number, level: number) {
    strength *= n.alpha;
    if (n.hidden || strength < 0.004) return;
    x += a * n.x + c * n.y;
    const oy = y + b * n.x + d * n.y;
    let p = a, q = b, r = c, s = d;
    if (n.turn !== 0) {
      const cos = Math.cos(n.turn), sin = Math.sin(n.turn);
      [p, q, r, s] = [a * cos + c * sin, b * cos + d * sin, c * cos - a * sin, d * cos - b * sin];
    }
    p *= n.sx; q *= n.sx; r *= n.sy; s *= n.sy;
    level += n.z;
    if (n instanceof Sprite ? this.visible(n, p, q, r, s, x, oy) : n instanceof Band) {
      const m = n.m;
      m[0] = p; m[1] = q; m[2] = r; m[3] = s; m[4] = x; m[5] = oy;
      n.drawnAlpha = strength;
      n.drawnZ = level;
      n.drawnAfter = this.shown.length;
      this.shown.push(n);
    }
    const all = n.children;
    for (let i = 0; i < all.length; i++) this.visit(all[i], p, q, r, s, x, oy, strength, level);
  }

  private visible(n: Sprite, a: number, b: number, c: number, d: number, x: number, y: number): boolean {
    if (!n.picture && !n.tint) return false;
    const u = (0.5 - n.ax) * n.w, v = (0.5 - n.ay) * n.h, mx = x + a * u + c * v, my = y + b * u + d * v;
    const rx = (Math.abs(a * n.w) + Math.abs(c * n.h)) / 2, ry = (Math.abs(b * n.w) + Math.abs(d * n.h)) / 2;
    return mx + rx > 0 && mx - rx < this.width && my + ry > 0 && my - ry < this.height;
  }

  private sprite(n: Sprite) {
    const p = n.picture, m = n.m;
    let left = -n.ax * n.w, bottom = -n.ay * n.h, w = n.w, h = n.h, u0 = 0, v0 = 0, u1 = 1, v1 = 1;
    if (p) {
      if (!p.sheet.texture) { void p.sheet.want(); return; }
      this.use(p.sheet.texture);
      if (n.slide) {
        // Counted from the foot, like everything else.
        const { across, up, vx, vy } = n.slide, s = this.time * vx % 1, t = this.time * vy % 1;
        u0 = s; u1 = s + across; v1 = -t; v0 = -t - up;
      } else {
        const kx = n.w / p.width, ky = n.h / p.height;
        left += p.left * kx; bottom += p.bottom * ky; w = p.w * kx; h = p.h * ky;
        u0 = p.u0; v0 = p.v0; u1 = p.u1; v1 = p.v1;
      }
    } else this.use(this.white);
    const right = left + w, top = bottom + h, [a, b, c, d, x, y] = m;
    this.quad(x + a * left + c * bottom, y + b * left + d * bottom, x + a * right + c * bottom, y + b * right + d * bottom,
      x + a * left + c * top, y + b * left + d * top, x + a * right + c * top, y + b * right + d * top, u0, v1, u1, v0,
      n.tint ? this.premultiplied(n.tint, n.drawnAlpha) : this.plain(n.drawnAlpha));
  }

  /** A band with edges that fade over one pixel, which is as good as a painted one. */
  private band(n: Band) {
    const { points: q, widths, closed } = n, count = q.length / 2, [a, b, c, d, x, y] = n.m, soft = this.pixel * 0.6;
    if (count < 2) return;
    this.use(this.white);
    const full = this.premultiplied(n.ink, n.drawnAlpha), none = 0;
    let before: number[] | null = null;
    const row = (px: number, py: number, nx: number, ny: number, half: number) => {
      const now: number[] = [];
      const core = Math.max(0, half - soft);
      for (const k of [half + soft, core, -core, -half - soft]) {
        const u = px + nx * k, v = py + ny * k;
        now.push(x + a * u + c * v, y + b * u + d * v);
      }
      if (before) for (let i = 0; i < 6; i += 2) {
        const inner = i === 2;
        this.quad(before[i], before[i + 1], now[i], now[i + 1], before[i + 2], before[i + 3], now[i + 2], now[i + 3], 0, 0, 1, 1,
          inner || i === 4 ? full : none, inner || i === 0 ? full : none);
      }
      before = now;
    };
    const end = (i: number, tx: number, ty: number, way: number) => {
      // Round, like a brush.
      const half = typeof widths === 'number' ? widths : widths[i];
      for (let k = 0; k <= 4; k++) {
        const u = (way < 0 ? 4 - k : k) / 4 * Math.PI / 2, far = Math.sin(u) * half * way;
        row(q[i * 2] + tx * far, q[i * 2 + 1] + ty * far, -ty, tx, Math.max(soft, Math.cos(u) * half));
      }
    };
    for (let i = 0; i < count + (closed ? 1 : 0); i++) {
      const k = i % count, p = closed ? (k + count - 1) % count : Math.max(0, k - 1), f = closed ? (k + 1) % count : Math.min(count - 1, k + 1);
      let tx = q[f * 2] - q[p * 2], ty = q[f * 2 + 1] - q[p * 2 + 1];
      const l = Math.hypot(tx, ty) || 1;
      tx /= l; ty /= l;
      if (!closed && k === 0) end(0, tx, ty, -1);
      else if (!closed && k === count - 1) end(k, tx, ty, 1);
      else row(q[k * 2], q[k * 2 + 1], -ty, tx, typeof widths === 'number' ? widths : widths[k]);
    }
  }

  private plain(k: number) { const v = Math.round(Math.min(1, k) * 255); return (v << 24 | v << 16 | v << 8 | v) >>> 0; }
  private premultiplied(c: Ink, k: number) {
    const a = Math.min(1, c.a * k), v = (s: number) => Math.round(s * a * 255);
    return (Math.round(a * 255) << 24 | v(c.b) << 16 | v(c.g) << 8 | v(c.r)) >>> 0;
  }

  private use(t: WebGLTexture) {
    if (t === this.bound) return;
    this.flush();
    this.gl.bindTexture(this.gl.TEXTURE_2D, t);
    this.bound = t;
  }

  private readonly colours = new Uint32Array(this.room);
  /** Corners: lower left, lower right, upper left, upper right. */
  private quad(x0: number, y0: number, x1: number, y1: number, x2: number, y2: number, x3: number, y3: number,
    u0: number, v0: number, u1: number, v1: number, low: number, high = low) {
    if (this.quads === QUADS) this.flush();
    const f = this.floats, c = this.colours;
    let i = this.quads++ * 4 * CORNER;
    f[i] = x0; f[i + 1] = y0; f[i + 2] = u0; f[i + 3] = v0; c[i + 4] = low; i += CORNER;
    f[i] = x1; f[i + 1] = y1; f[i + 2] = u1; f[i + 3] = v0; c[i + 4] = low; i += CORNER;
    f[i] = x2; f[i + 1] = y2; f[i + 2] = u0; f[i + 3] = v1; c[i + 4] = high; i += CORNER;
    f[i] = x3; f[i + 1] = y3; f[i + 2] = u1; f[i + 3] = v1; c[i + 4] = high;
  }

  private flush() {
    if (!this.quads) return;
    const gl = this.gl;
    gl.bufferSubData(gl.ARRAY_BUFFER, 0, this.bytes, 0, this.quads * 4 * BYTES);
    gl.drawElements(gl.TRIANGLES, this.quads * 6, gl.UNSIGNED_SHORT, 0);
    this.quads = 0;
  }
}
