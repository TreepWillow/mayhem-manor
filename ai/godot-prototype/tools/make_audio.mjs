// Every sound in Mayhem Manor, synthesised from scratch. Nothing is sampled.
//
//   node tools/make_audio.mjs              everything
//   node tools/make_audio.mjs music_game   just the names given
//
// Writes OGG files into audio/. Needs node and ffmpeg.
import { writeFileSync, mkdirSync, rmSync } from 'node:fs';
import { execFileSync } from 'node:child_process';
import { tmpdir } from 'node:os';
import { join, dirname } from 'node:path';
import { fileURLToPath } from 'node:url';

const SR = 44100, TAU = Math.PI * 2;
const OUT = join(dirname(fileURLToPath(import.meta.url)), '..', 'audio');
mkdirSync(OUT, { recursive: true });

let seed = 1;
const rnd = () => { seed = (seed * 1664525 + 1013904223) >>> 0; return seed / 4294967296; };
const rr = (a, b) => a + (b - a) * rnd();
const nz = () => rnd() * 2 - 1;
const buf = s => new Float64Array(Math.ceil(s * SR));
const clamp = (x, a, b) => Math.min(b, Math.max(a, x));

// --- filters ---------------------------------------------------------------
// State-variable filter; `f` may be a number or a function of seconds.
function svf(x, type, f, q = 0.8) {
  let a = 0, b = 0; const y = new Float64Array(x.length);
  for (let i = 0; i < x.length; i++) {
    const fc = clamp(typeof f === 'function' ? f(i / SR) : f, 20, SR * 0.45);
    const g = Math.tan(Math.PI * fc / SR), k = 1 / q, h = 1 / (1 + g * (g + k));
    const hp = (x[i] - (g + k) * a - b) * h, bp = g * hp + a, lp = g * bp + b;
    a = g * hp + bp; b = g * bp + lp;
    y[i] = type === 'lp' ? lp : type === 'hp' ? hp : bp * k;
  }
  return y;
}
const env = (x, f) => { for (let i = 0; i < x.length; i++) x[i] *= f(i / SR); return x; };
const noise = s => { const b = buf(s); for (let i = 0; i < b.length; i++) b[i] = nz(); return b; };
const ad = (a, d) => t => t < a ? t / a : Math.exp(-(t - a) / d);
const bell = (len, p = 1) => t => t <= 0 || t >= len ? 0 : Math.max(0, Math.sin(Math.PI * t / len)) ** p;
function mix(dst, src, at = 0, g = 1) {
  const o = Math.round(at * SR);
  for (let i = 0; i < src.length && i + o < dst.length; i++) if (i + o >= 0) dst[i + o] += src[i] * g;
  return dst;
}
// Struck object: [ratio, gain, decay seconds] partials.
function modal(s, f0, parts, hit = 0.002) {
  const y = buf(s);
  for (const [r, g, d] of parts) {
    const w = TAU * f0 * r / SR, ph = rr(0, 0.4);
    if (f0 * r > SR * 0.45) continue;
    for (let i = 0; i < y.length; i++) { const t = i / SR; y[i] += Math.sin(w * i + ph) * g * Math.exp(-t / d) * Math.min(1, t / hit); }
  }
  return y;
}
// Sine or richer tone following a pitch curve.
function glide(s, f, amp, harm = [1]) {
  const y = buf(s); let p = 0;
  for (let i = 0; i < y.length; i++) {
    const t = i / SR; p += TAU * f(t) / SR; let v = 0;
    for (let h = 0; h < harm.length; h++) v += harm[h] * Math.sin(p * (h + 1));
    y[i] = v * amp(t);
  }
  return y;
}
// Wood under strain: a train of tiny stick-slip clicks through body resonances.
function creak(s, rate, tone, res = [1, 1.9, 2.8]) {
  const x = buf(s); let t = 0.01;
  while (t < s - 0.02) { x[Math.floor(t * SR)] += rr(0.5, 1); t += 1 / (rate(t / s) * rr(0.88, 1.14)); }
  const y = buf(s);
  res.forEach((r, i) => mix(y, svf(x, 'bp', u => tone * r * (1 + 0.14 * Math.sin(u * 5 + i)), 14), 0, 7 / (i + 1)));
  return y;
}
const woodKnock = (f, s = 0.4, g = 1) => {
  const y = modal(s, f, [[1, 1, 0.07], [1.62, 0.6, 0.05], [2.43, 0.45, 0.035], [3.9, 0.25, 0.02]]);
  mix(y, env(svf(noise(0.05), 'lp', 2600), ad(0.0005, 0.008)), 0, 0.9);
  return env(y, () => g);
};
const thud = (f = 70, d = 0.12) => glide(d * 6, t => f * (1 + 1.6 * Math.exp(-t / 0.018)), ad(0.002, d));
const whoosh = (s, lo, hi, q = 1.4) => env(svf(noise(s), 'bp', t => lo + (hi - lo) * Math.sin(Math.PI * t / s), q), bell(s, 1.6));

function reverb(x, room = 0.84, damp = 0.35) {       // Schroeder/Freeverb, stereo out
  const C = [1116, 1188, 1277, 1356, 1422, 1491, 1557, 1617], A = [556, 441, 341, 225];
  return [0, 23].map(sp => {
    const y = new Float64Array(x.length);
    for (const c of C) {
      const d = new Float64Array(c + sp); let p = 0, l = 0;
      for (let i = 0; i < x.length; i++) { const o = d[p]; l = o * (1 - damp) + l * damp; d[p] = x[i] * 0.02 + l * room; if (++p >= d.length) p = 0; y[i] += o; }
    }
    for (const a of A) {
      const d = new Float64Array(a + sp); let p = 0;
      for (let i = 0; i < y.length; i++) { const o = d[p]; const v = y[i]; y[i] = o - v; d[p] = v + o * 0.5; if (++p >= d.length) p = 0; }
    }
    return y;
  });
}

// --- output ----------------------------------------------------------------
function save(name, chans, peak = 0.89, q = 5) {
  let m = 0; for (const c of chans) for (const v of c) m = Math.max(m, Math.abs(v));
  if (!(m > 0)) throw new Error(name + ' is silent or broken');
  const n = chans[0].length, w = Buffer.alloc(44 + n * chans.length * 2), g = peak / m;
  w.write('RIFF', 0); w.writeUInt32LE(36 + n * chans.length * 2, 4); w.write('WAVEfmt ', 8);
  w.writeUInt32LE(16, 16); w.writeUInt16LE(1, 20); w.writeUInt16LE(chans.length, 22); w.writeUInt32LE(SR, 24);
  w.writeUInt32LE(SR * chans.length * 2, 28); w.writeUInt16LE(chans.length * 2, 32); w.writeUInt16LE(16, 34);
  w.write('data', 36); w.writeUInt32LE(n * chans.length * 2, 40);
  let o = 44; for (let i = 0; i < n; i++) for (const c of chans) { w.writeInt16LE(Math.round(clamp(c[i] * g, -1, 1) * 32767), o); o += 2; }
  const tmp = join(tmpdir(), `mm_${process.pid}_${name}.wav`);
  writeFileSync(tmp, w);
  execFileSync('ffmpeg', ['-y', '-v', 'error', '-i', tmp, '-map_metadata', '-1', '-fflags', '+bitexact', '-flags:a', '+bitexact', '-c:a', 'libvorbis', '-q:a', String(q), join(OUT, name + '.ogg')]);
  rmSync(tmp);
}
// One-shot: fade the last few ms, soft-clip for punch.
function sfx(name, y, drive = 1.2, q = 5, peak = 0.89) {
  let m = 0; for (const v of y) m = Math.max(m, Math.abs(v));
  const f = Math.min(y.length, SR * 0.02);
  for (let i = 0; i < y.length; i++) y[i] = Math.tanh(y[i] / m * drive) * Math.min(1, (y.length - i) / f);
  save(name, [y], peak, q);
}

// --- instruments: each returns a mono buffer --------------------------------
const NOTE = { C: 0, D: 2, E: 4, F: 5, G: 7, A: 9, B: 11 };
const hz = n => { const m = /^([A-G])([#b]?)(-?\d)$/.exec(n); if (!m) throw new Error('note ' + n); return 440 * 2 ** ((NOTE[m[1]] + (m[2] === '#' ? 1 : m[2] === 'b' ? -1 : 0) + (+m[3] + 1) * 12 - 69) / 12); };
const I = {
  pizz(f, d, s = 0.9) {               // Karplus-Strong, plucked near the bridge
    const y = buf(s), exact = SR / f + 0.5, N = Math.floor(exact), fr = exact - N, l = new Float64Array(N + 1);
    for (let i = 0; i < N; i++) l[i] = nz(); for (let k = 0; k < 2; k++) for (let i = 1; i < N; i++) l[i] = (l[i] + l[i - 1]) / 2;
    const loss = Math.exp(-1 / (f * 0.20)); let p = 0, ap = 0, px = 0;
    for (let i = 0; i < y.length; i++) { const a = l[p], b = l[(p + 1) % N]; const v = (a + b) / 2 * loss, c = (1 - fr) / (1 + fr); const o = c * v + px - c * ap; px = v; ap = o; l[p] = o; y[i] = a; p = (p + 1) % N; }
    mix(y, modal(0.12, 190, [[1, 0.12, 0.03], [2.1, 0.07, 0.02]]));
    return y;
  },
  bass(f, d) { const y = I.pizz(f, d, 1.0); return mix(svf(y, 'lp', 900), glide(0.7, () => f, ad(0.004, 0.18)), 0, 0.55); },
  xylo: f => mix(modal(0.6, f, [[1, 1, 0.12], [3, 0.35, 0.05], [6.1, 0.14, 0.02]], 0.001), env(noise(0.01), ad(0.0003, 0.002)), 0, 0.3),
  cel: f => modal(1.6, f, [[1, 1, 0.45], [2, 0.10, 0.3], [4, 0.28, 0.12], [9.2, 0.05, 0.03]]),
  box: f => modal(2.2, f, [[1, 1, 0.7], [2.01, 0.18, 0.4], [5.4, 0.16, 0.12], [8.9, 0.06, 0.05]], 0.001),
  ther(f, d, prev) {                  // a singing saw / theremin, sliding in from the last note
    const from = prev || f; return glide(d + 0.12, t => (from + (f - from) * (1 - Math.exp(-t / 0.035))) * (1 + 0.013 * Math.min(1, t * 3) * Math.sin(TAU * 5.8 * t)),
      t => Math.min(1, t / 0.05) * (t > d ? Math.max(0, 1 - (t - d) / 0.12) : 1), [1, 0.28, 0.10, 0.03]);
  },
  reed(f, d) {                        // bassoon-ish: odd-leaning harmonics through a nasal formant
    const y = glide(d + 0.06, t => f * (1 + 0.004 * Math.sin(TAU * 5 * t)), t => Math.min(1, t / 0.018) * (t > d ? Math.max(0, 1 - (t - d) / 0.06) : 0.75 + 0.25 * Math.exp(-t / 0.09)), [0.7, 0.55, 0.6, 0.35, 0.3, 0.18, 0.14, 0.08, 0.06]);
    return mix(svf(y, 'lp', 1700), svf(y, 'bp', 520, 2.5), 0, 0.5);
  },
  organ(f, d) { const y = buf(d + 0.1); [[0.5, 0.5], [1, 1], [2, 0.6], [3, 0.35], [4, 0.3], [6, 0.12]].forEach(([r, g], k) => mix(y, glide(d + 0.1, t => f * r * (1 + 0.0015 * Math.sin(TAU * 6.1 * t + k)), t => Math.min(1, t / 0.02) * Math.min(1, (d + 0.1 - t) / 0.09)), 0, g * 0.5)); return y; },
  trem(f, d, rate) {                  // string section, bowing in sixteenths
    const y = buf(d + 0.08);
    for (const dt of [-0.0045, 0, 0.005]) { let p = rnd(); const st = f * (1 + dt) / SR; for (let i = 0; i < y.length; i++) { p += st; p -= Math.floor(p); let v = 2 * p - 1; if (p < st) v -= ((p / st) - 1) ** 2 * -1; else if (p > 1 - st) v -= (((p - 1) / st) + 1) ** 2; y[i] += v; } }
    return env(svf(svf(y, 'lp', 2600), 'hp', 180), t => 0.4 * (0.35 + 0.65 * Math.abs(Math.cos(Math.PI * rate * t))) * Math.min(1, t / 0.02) * Math.min(1, Math.max(0, d + 0.08 - t) / 0.08));
  },
  timp: f => mix(modal(1.4, f, [[1, 1, 0.38], [1.5, 0.5, 0.25], [1.98, 0.3, 0.18], [2.44, 0.18, 0.12]], 0.003), env(svf(noise(0.06), 'lp', 500), ad(0.001, 0.015)), 0, 0.9),
  snare: () => mix(env(svf(noise(0.22), 'hp', 1500), ad(0.001, 0.045)), modal(0.15, 190, [[1, 0.7, 0.04], [1.6, 0.4, 0.03]])),
  brush: () => env(svf(noise(0.12), 'hp', 5200), ad(0.004, 0.022)),
  kick: () => glide(0.4, t => 48 + 95 * Math.exp(-t / 0.022), ad(0.002, 0.10)),
  block: f => modal(0.16, f, [[1, 1, 0.022], [1.51, 0.5, 0.014], [2.7, 0.2, 0.007]], 0.0008),
};

// --- a small sequencer -------------------------------------------------------
class Song {
  constructor(bpm, beats, swing = 0.5) {
    this.e = 30 / bpm; this.swing = swing; this.N = Math.round(beats * 60 / bpm * SR);
    const n = this.N + SR * 5; this.L = new Float64Array(n); this.R = new Float64Array(n); this.V = new Float64Array(n);
  }
  at(e) { const o = Math.floor(e), odd = ((o % 2) + 2) % 2, fr = e - o; return ((o - odd) + (odd ? 2 * this.swing : 0) + fr * (odd ? 2 - 2 * this.swing : 2 * this.swing)) * this.e; }
  add(y, e, g, pan = 0, send = 0.25, human = 0.004) {
    const t = Math.max(0, this.at(e) + rr(-human, human)); g *= rr(0.93, 1.05);
    mix(this.L, y, t, g * Math.cos((pan + 1) * Math.PI / 4)); mix(this.R, y, t, g * Math.sin((pan + 1) * Math.PI / 4)); mix(this.V, y, t, g * send);
  }
  // "D5 . F5 - | ..." one token per eighth: "." rest, "-" hold.
  tune(inst, text, g, pan, send, start = 0, up = 1) {
    const k = text.replace(/\|/g, ' ').trim().split(/\s+/); let prev = 0;
    k.forEach((n, i) => {
      if (n === '.' || n === '-') { if (n === '.') prev = 0; return; }
      let l = 1; while (k[i + l] === '-') l++;
      const f = hz(n) * up; this.add(I[inst](f, l * this.e * (inst === 'reed' ? 0.8 : 0.96), inst === 'ther' ? prev : undefined), start + i, g, pan, send, inst === 'ther' ? 0 : 0.004); prev = f;
    });
    return k.length;
  }
  done(room, wet) {
    const [a, b] = reverb(this.V, room), out = [this.L, this.R].map((c, k) => {
      const w = k ? b : a, y = new Float64Array(this.N);
      for (let i = 0; i < c.length; i++) y[i % this.N] += c[i] + w[i] * wet;    // the tail wraps round, so the loop has no seam
      return y;
    });
    return out;
  }
}
const glue = (raw, drive) => { const ch = raw.map(c => svf(c, 'hp', 32, 0.7)); let m = 0; for (const c of ch) for (const v of c) m = Math.max(m, Math.abs(v)); return ch.map(c => c.map(v => Math.tanh(v / m * drive))); };
const CH = { Dm: ['D', 'F', 'A'], A: ['A', 'C#', 'E'], A7: ['A', 'C#', 'G'], Bb: ['Bb', 'D', 'F'], Gm: ['G', 'Bb', 'D'], Eb: ['Eb', 'G', 'Bb'], C: ['C', 'E', 'G'], F: ['F', 'A', 'C'], E7: ['E', 'G#', 'D'] };
const low = { Dm: ['D2', 'A2'], A: ['A2', 'E2'], A7: ['A2', 'E2'], Bb: ['Bb2', 'F2'], Gm: ['G2', 'D2'], Eb: ['Eb2', 'Bb2'], C: ['C3', 'G2'], F: ['F2', 'C3'], E7: ['E2', 'B2'] };

// The game: a skeleton's gallop in D minor. A A' B C, eight bars each.
const GAME = 'Dm A Bb A Dm Gm A Dm  Dm A Eb A7 Dm Gm A Dm  Gm Gm Dm Dm Eb Eb A A7  Bb C Dm Dm Gm Eb A A7'.split(/\s+/);
const T_A = 'D5 . A4 D5 F5 . E5 D5 | C#5 . E5 . A4 . . . | Bb4 . D5 F5 Bb5 . A5 F5 | E5 . C#5 . A4 . G#4 A4 | D5 . A4 D5 F5 . E5 F5 | G5 . D5 G5 Bb5 . A5 G5 | A5 G5 F5 E5 D5 C#5 Bb4 C#5 | D5 . A5 . D5 . . .';
const T_A2 = 'D5 . A4 D5 F5 . E5 D5 | C#5 . E5 . A4 . . . | Eb5 . G5 . Bb5 . G5 Eb5 | E5 C#5 G5 E5 C#5 . A4 . | D5 . A4 D5 F5 . E5 F5 | G5 . D5 G5 Bb5 . A5 G5 | A5 G5 F5 E5 D5 C#5 Bb4 C#5 | D5 . D6 . D5 . . .';
const T_B = 'Bb5 - - - A5 - G5 - | D5 - - - - - . . | A5 - - - G5 - F5 - | D5 - - - - - . . | G5 - - - Bb5 - G5 - | Eb5 - - - - - . . | E5 - C#5 - E5 - G5 - | A5 - - - - - - .';
const T_C = 'F5 F5 . D5 . Bb4 . D5 | G5 G5 . E5 . C5 . E5 | A5 . F5 . A5 . D6 . | A5 G#5 A5 F5 D5 . . . | Bb5 . G5 . D5 . G5 . | Eb5 . G5 . Bb5 . Eb6 . | C#6 . A5 . E5 . C#5 . | A4 Bb4 B4 C5 C#5 D5 Eb5 E5';
function game(heat) {
  const s = new Song(150, 128, 0.53);
  GAME.forEach((c, b) => {
    const e = b * 8, [r, f] = low[c], t = CH[c], part = Math.floor(b / 8);
    if (!heat) {
      s.add(I.bass(hz(r)), e, 0.75, 0, 0.12); s.add(I.bass(hz(f)), e + 4, 0.68, 0, 0.12);
      if (b % 4 === 3) { s.add(I.bass(hz(f)), e + 6, 0.5, 0, 0.12); }
      for (const o of [2, 6]) t.forEach((n, k) => s.add(I.pizz(hz(n + 4)), e + o, 0.26, 0.35 - 0.15 * k, 0.3));
      s.add(I.kick(), e, 0.5, 0, 0.05); s.add(I.kick(), e + 4, 0.42, 0, 0.05);
      for (const o of [1, 3, 5, 7]) s.add(I.brush(), e + o, o % 4 === 3 ? 0.13 : 0.08, 0.3, 0.1);
      for (const o of [2, 6]) s.add(I.block(1150), e + o, 0.16, -0.45, 0.3);
      if (b % 2) { s.add(I.block(870), e + 5, 0.13, -0.5, 0.3); s.add(I.block(1500), e + 7, 0.11, -0.4, 0.3); }
      if (part === 2) for (let k = 0; k < 8; k++) s.add(I.cel(hz(t[[0, 1, 2, 1][k % 4]] + (k < 4 ? 5 : 6))), e + k, 0.13, k % 2 ? 0.5 : -0.5, 0.5);
      if (part === 3 && b % 8 < 2) s.tune('reed', b % 8 ? '. . C3 . . E3 . G3' : '. . Bb2 . . D3 . F3', 0.4, -0.3, 0.25, e);
      if (b % 8 === 7) for (let k = 0; k < 4; k++) s.add(I.snare(), e + 6 + k / 2, 0.10 + k * 0.04, 0.1, 0.2);
    } else {
      s.add(I.timp(hz(r)), e, 0.7, -0.1, 0.35); s.add(I.timp(hz(r)), e + 3, 0.4, -0.1, 0.3); s.add(I.timp(hz(f)), e + 6, 0.55, 0.1, 0.3);
      for (const o of [2, 6]) s.add(I.snare(), e + o, 0.34, 0.1, 0.25);
      for (let k = 0; k < 16; k++) if (k % 4) s.add(I.snare(), e + k / 2, 0.07, 0.15, 0.15);
      t.forEach((n, k) => s.add(I.trem(hz(n + (k ? 4 : 5)), 8 * s.e * 0.98, 1 / s.e), e, 0.24, (k - 1) * 0.6, 0.4, 0));
      for (const o of b % 2 ? [0, 3, 6] : [0, 3]) t.forEach(n => s.add(I.organ(hz(n + 4), s.e * 0.8), e + o, 0.13, 0.25, 0.4));
    }
  });
  if (!heat) {
    s.tune('xylo', T_A, 0.5, 0.15, 0.3, 0); s.tune('reed', T_A, 0.26, -0.3, 0.25, 0, 0.25);
    s.tune('xylo', T_A2, 0.5, 0.15, 0.3, 64); s.tune('cel', T_A2, 0.2, -0.3, 0.4, 64, 2); s.tune('reed', T_A2, 0.24, -0.3, 0.25, 64, 0.25);
    s.tune('ther', T_B, 0.23, 0.1, 0.6, 128);
    s.tune('xylo', T_C, 0.5, 0.15, 0.3, 192); s.tune('pizz', T_C, 0.42, -0.25, 0.3, 192, 0.5);
  }
  return s.done(0.80, 1.0);
}
// The menu: a music box waltz that somebody left running.
function menu() {
  const s = new Song(138, 96);
  const c = 'Dm Dm Gm Gm A A Dm Dm  Bb Bb Gm Eb A A7 Dm Dm  F F C C Gm Gm A A  Bb Bb Eb Eb A A7 Dm Dm'.split(/\s+/);
  c.forEach((n, b) => {
    const e = b * 6, t = CH[n];
    s.add(I.bass(hz(low[n][b % 2])), e, 0.6, 0, 0.25);
    for (const o of [2, 4]) t.forEach((x, k) => s.add(I.pizz(hz(x + 4)), e + o, 0.17, 0.4 - 0.2 * k, 0.4));
    if (b >= 16) t.forEach((x, k) => s.add(I.organ(hz(x + 4), 6 * s.e * 0.97), e, 0.055, (k - 1) * 0.5, 0.7, 0));
  });
  s.tune('box', 'A5 - - - F5 - | D5 - E5 - F5 - | G5 - - - D5 - | Bb4 - - - . . | A5 - - - G5 - | E5 - C#5 - E5 - | D5 - - - - - | . . A4 - D5 - |'
    + 'F5 - - - D5 - | Bb4 - D5 - F5 - | G5 - - - Bb5 - | G5 - Eb5 - G5 - | A5 - - - E5 - | C#5 - E5 - G5 - | F5 - E5 - C#5 - | D5 - - - . .', 0.42, 0.1, 0.45);
  s.tune('ther', 'C6 - - - A5 - | F5 - G5 - A5 - | G5 - - - E5 - | C5 - - - . . | Bb5 - - - G5 - | D5 - Eb5 - D5 - | C#5 - - - E5 - | A5 - - - . . |'
    + 'D6 - - - Bb5 - | F5 - G5 - A5 - | Bb5 - - - G5 - | Eb5 - - - . . | A5 - - - G5 - | E5 - C#5 - Bb4 - | D5 - - - - - | - - - - . .', 0.17, -0.15, 0.7, 96);
  for (let b = 16; b < 32; b++) { const t = CH[c[b]]; for (let k = 0; k < 6; k++) if (k % 2 || b % 2) s.add(I.box(hz(t[k % 3] + 6)), b * 6 + k, 0.10, k % 2 ? 0.5 : -0.5, 0.6); }
  return s.done(0.86, 1.2);
}

// A struck string: partials a little sharp of true, as real ones are.
const piano = (f, s) => mix(modal(s, f, [1, 2, 3, 4, 5, 6, 7, 8].map(n => [n * Math.sqrt(1 + 0.0004 * n * n), 0.9 / n ** 1.15, s * 0.42 / n ** 0.55]), 0.003), env(svf(noise(0.04), 'lp', 1400), ad(0.0008, 0.008)), 0, 0.5);

// --- the catalogue -----------------------------------------------------------
const S = {
  music_game: () => save('music_game', glue(game(false), 1.7), 0.60, 6),
  music_game_heat: () => save('music_game_heat', glue(game(true), 1.4), 0.42, 5),
  music_menu: () => save('music_menu', glue(menu(), 1.5), 0.60, 6),
  rain() {
    const n = 16, y = [0, 1].map(() => {
      const L = n + 1, a = svf(noise(L), 'bp', 1400, 0.5), b = svf(noise(L), 'hp', 5000), c = svf(noise(L), 'lp', 220), o = buf(L);
      for (let i = 0; i < o.length; i++) { const t = i / SR; o[i] = a[i] * 0.30 + b[i] * 0.07 + c[i] * (0.55 + 0.35 * Math.sin(TAU * t / 8) + 0.2 * Math.sin(TAU * t / (16 / 3))); }
      for (let k = 0; k < 150; k++) mix(o, modal(0.05, rr(1500, 4200), [[1, rr(0.1, 0.35), 0.006]]), rr(0, L - 0.1));
      const N = n * SR, r = o.slice(0, N);                                    // crossfade the spare second over the start
      for (let i = 0; i < SR; i++) { const u = i / SR; r[i] = o[i] * Math.sqrt(u) + o[N + i] * Math.sqrt(1 - u); }
      return r;
    });
    save('rain', y, 0.4, 4);
  },
  possess() { const y = buf(0.95); mix(y, whoosh(0.5, 300, 2600, 2.5), 0, 1.3); mix(y, glide(0.55, t => 780 * Math.exp(-t * 3.4) + 90, bell(0.5, 0.8), [1, 0.3, 0.15]), 0, 0.5); mix(y, woodKnock(210), 0.42, 0.8); mix(y, creak(0.4, () => 60, 620), 0.45, 0.5); sfx('possess', y); },
  release() { const y = buf(0.7); mix(y, whoosh(0.55, 400, 3200, 2), 0, 1); mix(y, glide(0.5, t => 180 + 900 * t, bell(0.48), [1, 0.3]), 0.02, 0.45); mix(y, woodKnock(260), 0, 0.5); sfx('release', y); },
  // --- Ghost Roles ---
  teleport() { const y = buf(0.6); mix(y, glide(0.16, t => 300 + 5200 * t, bell(0.16), [1, 0.4]), 0, 0.6); mix(y, whoosh(0.3, 500, 4200, 2.2), 0, 1.2); mix(y, glide(0.3, t => 900 * Math.exp(-t * 9) + 80, ad(0.002, 0.09), [1, 0.3]), 0.16, 0.8); sfx('teleport', y); },
  clone_rise() { const y = buf(0.75); mix(y, svf(glide(0.6, t => 70 + 160 * t * t + 9 * Math.sin(TAU * 27 * t), t => (t / 0.6) ** 1.5, [1, 0.9, 0.7, 0.5, 0.4, 0.3]), 'lp', 1500), 0, 0.8); mix(y, whoosh(0.6, 250, 2600, 1.6), 0.02, 1); sfx('clone_rise', y); },
  haunt() { const y = buf(1.2); [0, 0.09, 0.19].forEach((t, k) => mix(y, glide(0.8, u => [392, 466, 554][k] * (1 + 0.02 * Math.sin(TAU * 6.5 * u)), bell(0.8, 1.2), [1, 0.2, 0.1]), t, 0.4)); mix(y, whoosh(0.7, 700, 3200, 3), 0, 0.6); mix(y, creak(0.4, () => 50, 560), 0.3, 0.35); sfx('haunt', y); },
  chase() { const y = buf(0.8); mix(y, whoosh(0.7, 300, 2400, 1.2), 0, 1.4); mix(y, svf(glide(0.6, t => 150 + 130 * Math.sin(Math.PI * t / 0.6) + 12 * Math.sin(TAU * 33 * t), bell(0.6, 0.7), [1, 0.8, 0.6, 0.5, 0.3]), 'bp', 700, 1), 0, 0.8); sfx('chase', y); },
  manifest() { const y = buf(3.0); mix(y, svf(glide(2.95, t => 55 + 24 * t * t + (3 + 4 * t) * Math.sin(TAU * (5 + 6 * t) * t), t => 0.25 + 0.25 * t, [1, 0.8, 0.7, 0.5, 0.4, 0.3, 0.2]), 'lp', 1300), 0, 0.7); for (let t = 0, g = 0.5; t < 2.9; t += g, g = Math.max(0.12, g * 0.87)) mix(y, thud(58 + 14 * t, 0.07), t, 0.5 + 0.2 * t); mix(y, env(svf(noise(3), 'bp', t => 300 + 700 * t, 1.5), t => (t / 3) ** 2), 0, 0.8); sfx('manifest', y); },
  blast() { const y = buf(1.8); mix(y, thud(46, 0.3), 0, 1.7); mix(y, env(svf(noise(1.2), 'lp', t => 4200 * Math.exp(-t * 5) + 160), ad(0.002, 0.2)), 0, 1.6); mix(y, glide(0.7, t => 700 * Math.exp(-t * 6) + 60, ad(0.004, 0.2), [1, 0.7, 0.5, 0.3]), 0, 0.8); sfx('blast', y, 1.7); },
  creak() { sfx('creak', env(creak(0.75, u => 34 + 60 * Math.sin(Math.PI * u), 540), bell(0.75, 0.5))); },
  shelf_creak() { const y = creak(0.95, u => 22 + 120 * u * u, 330, [1, 1.7, 2.6, 4.1]); mix(y, creak(0.95, u => 15 + 60 * u, 210), 0, 0.8); sfx('shelf_creak', env(y, t => 0.35 + 0.7 * t)); },
  transfer() { const y = buf(1.9); mix(y, glide(1.2, t => 1300 * Math.exp(-t * 2.4) + 70, bell(1.15, 0.6), [1, 0.4, 0.25, 0.1]), 0, 0.6); mix(y, whoosh(0.9, 200, 3000, 1.6), 0, 1); mix(y, thud(55, 0.2), 0.5, 1.1); ['D4', 'Ab4', 'D5', 'F5'].forEach((n, k) => mix(y, I.organ(hz(n), 0.75), 0.5, 0.2)); mix(y, I.timp(hz('D2')), 0.5, 0.8); sfx('transfer', y, 1.5); },
  hurt() { const y = buf(0.6); mix(y, thud(95, 0.07), 0, 1); mix(y, env(svf(noise(0.12), 'bp', 900, 1), ad(0.001, 0.03)), 0, 1.1); mix(y, svf(glide(0.38, t => 330 * (1 + 0.25 * Math.sin(Math.min(t * 14, Math.PI))) * (1 - 0.7 * t), bell(0.36, 0.7), [1, 0.8, 0.6, 0.4, 0.25, 0.15]), 'bp', 850, 1.1), 0.04, 0.8); sfx('hurt', y, 1.5); },
  dodge() { const y = buf(0.5); mix(y, whoosh(0.34, 350, 1900, 1.1), 0, 1.4); mix(y, env(svf(noise(0.25), 'lp', 700), bell(0.24)), 0.12, 0.7); mix(y, thud(80, 0.05), 0.2, 0.35); sfx('dodge', y); },
  block() { const y = modal(1.0, 1174.7, [[1, 1, 0.22], [1.5, 0.7, 0.2], [2, 0.5, 0.15], [3.01, 0.35, 0.08], [4.2, 0.2, 0.05]]); mix(y, env(svf(noise(0.1), 'hp', 3000), ad(0.001, 0.02)), 0, 0.7); mix(y, thud(110, 0.05), 0, 0.8); sfx('block', y); },
  trunk_open() { const y = buf(0.55); mix(y, creak(0.42, u => 40 + 170 * u, 720), 0, 1.1); mix(y, modal(0.2, 1900, [[1, 0.4, 0.03], [1.37, 0.3, 0.025], [2.2, 0.2, 0.015]]), 0.01, 1); mix(y, glide(0.45, t => 70 + 90 * t + 14 * Math.sin(TAU * 31 * t), bell(0.45, 0.7), [1, 0.8, 0.6, 0.4, 0.3]), 0, 0.35); sfx('trunk_open', y); },
  trunk_lunge() { const y = buf(0.6); mix(y, whoosh(0.4, 250, 1500, 1), 0, 1.3); mix(y, svf(glide(0.42, t => 125 - 60 * t + 16 * Math.sin(TAU * 38 * t), bell(0.42, 0.6), [1, 0.9, 0.8, 0.6, 0.5, 0.4]), 'lp', 1300), 0, 0.5); mix(y, woodKnock(140), 0.03, 0.6); sfx('trunk_lunge', y, 1.6); },
  trunk_bite() { const y = buf(0.5); mix(y, woodKnock(330), 0, 1.2); mix(y, woodKnock(520), 0.012, 0.8); mix(y, thud(90, 0.06), 0, 1); mix(y, modal(0.25, 2300, [[1, 0.5, 0.04], [1.41, 0.4, 0.03]]), 0.008, 0.7); mix(y, woodKnock(300), 0.13, 0.35); sfx('trunk_bite', y, 1.8); },
  book_throw() { const y = buf(0.5); mix(y, whoosh(0.3, 500, 2600, 1.4), 0.03, 1.1); for (let k = 0; k < 9; k++) mix(y, env(svf(noise(0.025), 'bp', 2600, 0.9), ad(0.002, 0.006)), 0.06 + k * 0.034, 0.7); mix(y, woodKnock(280), 0, 0.5); sfx('book_throw', y); },
  book_hit() { const y = buf(0.4); mix(y, env(svf(noise(0.12), 'lp', 1500), ad(0.001, 0.025)), 0, 1.4); mix(y, thud(120, 0.045), 0, 1); for (let k = 0; k < 6; k++) mix(y, env(svf(noise(0.03), 'bp', 3000, 0.8), ad(0.003, 0.007)), 0.07 + k * 0.035, 0.35); sfx('book_hit', y, 1.4); },
  wood_hit() { const y = buf(0.5); mix(y, woodKnock(190), 0, 1.2); mix(y, woodKnock(305), 0.01, 0.6); mix(y, thud(85, 0.05), 0, 0.8); sfx('wood_hit', y, 1.6); },
  wood_break() { const y = buf(1.1); mix(y, env(svf(noise(0.3), 'bp', 1400, 0.7), ad(0.001, 0.05)), 0, 1.4); mix(y, thud(75, 0.09), 0, 1); for (let k = 0; k < 20; k++) mix(y, woodKnock(rr(260, 1100), 0.2), 0.02 + 0.75 * rnd() ** 1.8, rr(0.15, 0.7)); mix(y, creak(0.25, () => 140, 900), 0, 0.8); sfx('wood_break', y, 1.8); },
  shelf_crash() { const y = buf(1.9); mix(y, thud(48, 0.25), 0, 1.5); mix(y, env(svf(noise(0.7), 'lp', 1200), ad(0.002, 0.12)), 0, 1.5); for (let k = 0; k < 4; k++) mix(y, woodKnock(rr(110, 240), 0.5), k * 0.03, 0.9); for (let k = 0; k < 22; k++) { const t = 0.05 + 1.3 * rnd() ** 1.6; mix(y, env(svf(noise(0.08), 'lp', rr(900, 2200)), ad(0.001, 0.018)), t, rr(0.2, 0.8)); mix(y, thud(rr(100, 170), 0.03), t, rr(0.15, 0.5)); } sfx('shelf_crash', y, 2.2); },
  tick() { const y = buf(2); [0, 1].forEach(k => { mix(y, I.block(k ? 1250 : 1680), k + 0.01, 1); mix(y, modal(0.08, 3600, [[1, 0.25, 0.01], [1.7, 0.15, 0.008]]), k + 0.012, 1); }); save('tick', [y], 0.7, 4); },
  chime() { const y = buf(2.6); ['A4', 'F4', 'G4', 'D4'].forEach((n, k) => mix(y, modal(2.4, hz(n), [[0.5, 0.35, 0.8], [1, 1, 0.6], [1.19, 0.35, 0.4], [2, 0.5, 0.35], [2.74, 0.3, 0.2], [4.1, 0.15, 0.1]]), k * 0.13, 0.8)); mix(y, glide(1.6, t => 420 * Math.exp(-t * 1.1), bell(1.6), [1, 0.4, 0.2]), 0, 0.25); sfx('chime', y); },
  toll() { const y = modal(3.6, 146.8, [[0.5, 0.6, 1.5], [1, 1, 1.2], [1.19, 0.6, 0.9], [1.5, 0.35, 0.7], [2, 0.7, 0.6], [2.51, 0.35, 0.4], [3.01, 0.3, 0.3], [4.2, 0.2, 0.15], [5.6, 0.12, 0.08]]); mix(y, env(svf(noise(0.1), 'bp', 1800, 1), ad(0.001, 0.02)), 0, 0.8); mix(y, thud(60, 0.15), 0, 0.8); sfx('toll', y, 1.5); },
  door_open() { const y = buf(0.85); mix(y, modal(0.15, 1500, [[1, 0.5, 0.02], [1.6, 0.4, 0.015]]), 0, 1); mix(y, woodKnock(240), 0.02, 0.5); mix(y, env(creak(0.7, u => 45 + 75 * Math.sin(u * 2.6), 480), bell(0.7, 0.6)), 0.08, 1.1); sfx('door_open', y); },
  door_close() { const y = buf(0.7); mix(y, whoosh(0.16, 200, 900, 1), 0, 0.5); mix(y, thud(72, 0.09), 0.1, 1.3); mix(y, woodKnock(150), 0.1, 1.1); mix(y, modal(0.15, 1300, [[1, 0.5, 0.025], [1.55, 0.4, 0.02]]), 0.14, 0.7); sfx('door_close', y, 1.6); },
  door_lock() { const y = buf(1.0); [0, 0.11].forEach((t, k) => { mix(y, modal(0.3, 980 + k * 420, [[1, 0.9, 0.05], [1.47, 0.6, 0.04], [2.3, 0.4, 0.02]]), t, 1); mix(y, woodKnock(200), t, 0.6); }); mix(y, glide(0.8, t => 220 - 60 * t, bell(0.8), [1, 0, 0.4, 0, 0.2]), 0.12, 0.3); sfx('door_lock', y, 1.4); },
  fragment() { const y = buf(2.2); ['D5', 'F5', 'A5', 'C#6', 'D6'].forEach((n, k) => mix(y, I.box(hz(n)), k * 0.075, 0.6)); mix(y, env(svf(noise(0.9), 'hp', 7000), bell(0.9)), 0.1, 0.12); sfx('fragment', y); },
  // --- the rest of the furniture ---
  chair_scrape() { const y = buf(0.4); mix(y, env(creak(0.34, u => 90 + 150 * u, 640), bell(0.34, 0.5)), 0, 1.1); mix(y, woodKnock(300), 0.0, 0.5); mix(y, woodKnock(360), 0.24, 0.5); sfx('chair_scrape', y); },
  barrel_roll() { const y = buf(0.42); mix(y, env(svf(noise(0.42), 'lp', 260), bell(0.42, 0.7)), 0, 1.6); [0.02, 0.15, 0.28].forEach(t => { mix(y, woodKnock(rr(120, 165)), t, 0.6); mix(y, thud(62, 0.04), t, 0.5); }); sfx('barrel_roll', y, 1.4); },
  rug_whip() { const y = buf(0.75); mix(y, whoosh(0.4, 180, 1600, 0.9), 0, 1.4); for (let k = 0; k < 10; k++) mix(y, env(svf(noise(0.05), 'lp', 900), ad(0.002, 0.012)), 0.03 + k * 0.034, 0.7); mix(y, env(svf(noise(0.08), 'bp', 1500, 0.7), ad(0.0008, 0.015)), 0.38, 1.6); mix(y, thud(80, 0.07), 0.38, 1); sfx('rug_whip', y, 1.5); },
  dish_float() { const y = buf(2.0); for (let k = 0; k < 26; k++) mix(y, modal(0.35, rr(1700, 4200), [[1, 0.6, 0.06], [1.52, 0.4, 0.04], [2.3, 0.25, 0.02]]), 0.02 + 1.85 * Math.sqrt(k / 26), 0.15 + 0.5 * k / 26); mix(y, glide(1.95, t => 260 + 170 * t + 9 * Math.sin(TAU * 7 * t), t => 0.45 * t / 1.95 * Math.min(1, (1.95 - t) / 0.03), [1, 0.3, 0.1]), 0, 0.5); sfx('dish_float', y); },
  dish_smash() { const y = buf(0.7); mix(y, env(svf(noise(0.08), 'hp', 2500), ad(0.0005, 0.012)), 0, 1.2); for (let k = 0; k < 16; k++) mix(y, modal(0.25, rr(2200, 6500), [[1, 0.8, 0.03], [1.43, 0.5, 0.02]]), 0.45 * rnd() ** 2, rr(0.15, 0.7)); mix(y, woodKnock(420, 0.2), 0, 0.4); sfx('dish_smash', y, 1.4); },
  glass_creak() { const y = buf(0.6); for (let k = 0; k < 14; k++) mix(y, modal(0.1, rr(2600, 5200), [[1, 0.6, 0.012], [1.6, 0.4, 0.008]]), 0.56 * Math.sqrt(k / 14), 0.25 + 0.05 * k); mix(y, glide(0.58, t => 1500 + 1500 * t * t, t => 0.3 * t / 0.58 * Math.min(1, (0.58 - t) / 0.02), [1, 0, 0.3]), 0, 0.5); sfx('glass_creak', y); },
  glass_break() { const y = buf(1.8); mix(y, env(svf(noise(0.5), 'hp', 1800), ad(0.0008, 0.07)), 0, 1.6); mix(y, thud(90, 0.06), 0, 0.8); for (let k = 0; k < 60; k++) mix(y, modal(0.4, rr(1800, 7800), [[1, 0.7, 0.05], [1.38, 0.5, 0.035], [2.1, 0.3, 0.02]]), 1.35 * rnd() ** 2, rr(0.08, 0.5)); sfx('glass_break', y, 1.7, 5, 0.8); },
  doll_giggle() { const y = buf(1.1); [0, 0.13, 0.25, 0.36, 0.50].forEach((t, k) => { const f = [980, 1120, 1040, 900, 760][k]; const v = glide(0.12, u => f * (1.12 - 1.6 * u) * (1 + 0.02 * Math.sin(TAU * 28 * u)), bell(0.115, 0.7), [1, 0.55, 0.3, 0.12]); mix(y, svf(v, 'bp', 1500, 0.9), t, 1); mix(y, env(svf(noise(0.05), 'bp', 3200, 1), bell(0.05)), t, 0.18); }); ['A5', 'Eb6'].forEach((n, k) => mix(y, I.box(hz(n)).slice(0, SR * 0.6), 0.02 + k * 0.4, 0.22)); sfx('doll_giggle', y); },
  doll_step() { const y = buf(0.12); mix(y, woodKnock(900, 0.1), 0, 1); mix(y, modal(0.08, 2400, [[1, 0.5, 0.008]]), 0, 0.6); sfx('doll_step', y); },
  doll_slash() { const y = buf(0.45); mix(y, whoosh(0.18, 1200, 6500, 1.6), 0, 1.4); mix(y, modal(0.4, 3400, [[1, 0.5, 0.09], [1.34, 0.4, 0.07], [2.1, 0.2, 0.04]]), 0.05, 0.6); sfx('doll_slash', y, 1.2, 5, 0.72); },
  candle_wake() { const y = buf(0.9); mix(y, env(svf(noise(0.6), 'bp', t => 500 + 1500 * t, 0.7), ad(0.05, 0.15)), 0, 1.4); mix(y, glide(0.6, t => 240 + 380 * t, bell(0.55), [1, 0.3, 0.15]), 0.05, 0.4); for (let k = 0; k < 12; k++) mix(y, env(svf(noise(0.012), 'hp', 2500), ad(0.0005, 0.002)), rr(0.1, 0.8), rr(0.2, 0.6)); sfx('candle_wake', y); },
  flame_burst() { const y = buf(1.5); mix(y, env(svf(noise(1.4), 'lp', t => 2600 * Math.exp(-t * 2) + 200), t => Math.min(1, t / 0.03) * Math.exp(-t / 0.35)), 0, 1.6); mix(y, thud(50, 0.16), 0, 1.1); mix(y, env(svf(noise(0.7), 'bp', 900, 0.7), t => (0.6 + 0.4 * Math.sin(TAU * 17 * t)) * bell(0.7, 0.8)(t)), 0.02, 0.8); for (let k = 0; k < 20; k++) mix(y, env(svf(noise(0.015), 'hp', 2000), ad(0.0005, 0.003)), rr(0.2, 1.3), rr(0.15, 0.6)); sfx('flame_burst', y, 1.9); },
  candle_out() { const y = buf(0.8); mix(y, env(svf(noise(0.6), 'hp', t => 5200 - 3500 * t), ad(0.01, 0.14)), 0, 1); mix(y, glide(0.6, t => 420 * Math.exp(-t * 2.4), bell(0.55), [1, 0.4]), 0, 0.5); for (let k = 0; k < 4; k++) mix(y, glide(0.09, t => 240 + 900 * t, bell(0.08)), 0.25 + k * 0.11, 0.5); sfx('candle_out', y, 1.2, 5, 0.65); },
  portal_open() { const y = buf(2.0); mix(y, env(svf(noise(1.9), 'bp', t => 350 + 260 * Math.sin(TAU * 1.7 * t) + 300 * t, 2.2), bell(1.9, 0.5)), 0, 1.3); ['D3', 'Ab3', 'C#4'].forEach((n, k) => mix(y, glide(1.9, t => hz(n) * (1 + 0.012 * Math.sin(TAU * (3 + k) * t)), bell(1.9, 0.6), [1, 0.5, 0.3, 0.2]), 0, 0.25)); mix(y, thud(50, 0.14), 0, 0.8); sfx('portal_open', y, 1.4); },
  warp() { const y = buf(1.1); mix(y, whoosh(0.7, 300, 5200, 2.2), 0, 1.3); mix(y, glide(0.75, t => 200 * Math.exp(t * 3), bell(0.72, 0.8), [1, 0.35, 0.1]), 0, 0.45); mix(y, I.cel(hz('D6')).slice(0, SR * 0.6), 0.45, 0.5); mix(y, I.cel(hz('Ab5')).slice(0, SR * 0.5), 0.55, 0.4); sfx('warp', y); },
  lamp_out() { const y = buf(1.8); mix(y, modal(0.1, 2200, [[1, 0.8, 0.008], [1.7, 0.5, 0.006]]), 0, 1); mix(y, glide(1.6, t => 520 * Math.exp(-t * 1.9) + 42, t => Math.min(1, t / 0.02) * Math.exp(-t / 0.7), [1, 0.5, 0.35, 0.2]), 0.03, 0.8); mix(y, env(svf(noise(1.4), 'lp', t => 1800 * Math.exp(-t * 3) + 80), bell(1.4, 0.6)), 0.03, 0.9); sfx('lamp_out', y, 1.4); },
  piano_charge() { const y = buf(1.0); ['D3', 'F3', 'Ab3', 'B3', 'D4', 'F4', 'Ab4', 'B4', 'D5', 'F5', 'Ab5', 'B5'].forEach((n, k) => mix(y, piano(hz(n), 0.5), 0.02 + k * 0.072, 0.25 + k * 0.04)); sfx('piano_charge', y); },
  piano_slam() { const y = buf(2.6); ['D2', 'Eb2', 'A2', 'D3', 'G#3', 'C#4', 'D4', 'F4', 'A4'].forEach((n, k) => mix(y, piano(hz(n), 2.5), k * 0.003, 0.5)); mix(y, thud(48, 0.2), 0, 1.4); mix(y, whoosh(0.7, 150, 1800, 0.8), 0.02, 0.9); mix(y, woodKnock(130), 0, 0.8); sfx('piano_slam', y, 1.9); },
  hover() { sfx('hover', I.block(760)); },
  click() { const y = buf(0.3); mix(y, I.block(620), 0, 1); mix(y, I.xylo(hz('D5')), 0.012, 0.6); sfx('click', y); },
  win: () => sting('win', 'D5 F5 A5 D6 - Bb5 C6 D6 - - - .', [['D4', 'F4', 'A4'], ['Bb3', 'D4', 'F4'], ['D4', 'F#4', 'A4']]),
  lose: () => sting('lose', 'D5 C#5 C5 B4 - Bb4 A4 D4 - - - .', [['D4', 'F4', 'A4'], ['Eb4', 'G4', 'Bb4'], ['D3', 'F3', 'A3']]),
};
for (let k = 1; k <= 4; k++) S['step' + k] = () => { const y = buf(0.22); mix(y, woodKnock(125 + k * 13, 0.2), 0, 0.7); mix(y, thud(88 + k * 5, 0.03), 0, 0.9); mix(y, env(svf(noise(0.07), 'bp', 1500 + k * 200, 0.8), ad(0.003, 0.014)), 0.012, 0.4); sfx('step' + k, y); };
function sting(name, tune, ch) {
  const s = new Song(160, 12);
  s.tune('xylo', tune, 0.5, 0.1, 0.3); s.tune('cel', tune, 0.35, -0.2, 0.4); s.tune('pizz', tune, 0.4, 0, 0.3, 0, 0.5);
  ch.forEach((c, k) => { const e = [0, 4.98, 7][k]; c.forEach(n => s.add(I.organ(hz(n), [0.8, 0.3, 1.0][k]), e, 0.16, 0, 0.4)); s.add(I.timp(hz('D2') * (k === 1 ? 1.12 : 1)), e, 0.7, 0, 0.3); });
  const [a, b] = reverb(s.V, 0.82), n = Math.floor(SR * 3.8);
  const out = [[s.L, a], [s.R, b]].map(([d, w]) => { const y = new Float64Array(n); for (let i = 0; i < n; i++) y[i] = (d[i] + w[i]) * Math.min(1, (n - i) / (SR * 0.8)); return y; });
  save(name, glue(out, 1.4), 0.8);
}

const want = process.argv.slice(2);
for (const n of want.length ? want : Object.keys(S)) {
  if (!S[n]) throw new Error('no such sound: ' + n);
  seed = [...n].reduce((a, c) => (a * 31 + c.charCodeAt(0)) >>> 0, 7);     // same sound every time, in any order
  S[n]();
}
