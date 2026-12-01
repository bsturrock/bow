import { sfx } from './audio.js';

// Her voice: words pushed into the hunter's head from somewhere else. Early on most of it arrives
// as glyphs; `clarity` (0..1) is the share of letters that come through as letters. Which ones do
// is fixed per line, so a line reads the same each time; the rest flicker now and then.

const GLYPHS = '⟊⟟⏃⊑⋔⍙⌇⟒⊬⍜⋏⏁⟓⌰⟐⍀⏚⋉⎎⟒';
const FADE = 0.45;

function hash(s, i) {
  let h = 2166136261 ^ i;
  for (let k = 0; k < s.length; k++) h = Math.imul(h ^ s.charCodeAt(k), 16777619);
  h = Math.imul(h ^ (h >>> 15), 2246822507);
  return ((h ^ (h >>> 13)) >>> 0) / 4294967296;
}

export class Voice {
  constructor() {
    this.el = document.getElementById('voice');
    this.edge = document.getElementById('voiceedge');
    this.queue = [];
    this.cur = null;
    this.timer = null;
    this.last = 0;
  }

  get busy() {
    return !!this.cur || this.queue.length > 0;
  }

  /** Queue lines; each shows for `each` seconds at the given clarity. */
  say(lines, { clarity = 0.5, each = 3.5 } = {}) {
    for (const text of lines) this.queue.push({ text, clarity, each });
    if (!this.timer) {
      this.last = performance.now();
      this.timer = setInterval(() => this.tick(), 50);
      this.next();
    }
  }

  next() {
    const n = this.queue.shift();
    if (!n) return this.stop();
    // which letters come through, fixed per line
    const keep = [...n.text].map((ch, i) => ch === ' ' || /[.,…'’!?-]/.test(ch) || hash(n.text, i) < n.clarity);
    this.cur = { ...n, keep, t: 0, flick: 0 };
    this.el.classList.add('on');
    this.edge.classList.add('on');
    sfx.whisper?.(n.each, 0.8);
    this.render();
  }

  stop() {
    clearInterval(this.timer);
    this.timer = null;
    this.cur = null;
    this.el.classList.remove('on');
    this.edge.classList.remove('on');
  }

  /** Clear everything at once (map change, death). */
  hush() {
    this.queue.length = 0;
    this.stop();
  }

  tick() {
    const now = performance.now(), dt = Math.min(0.2, (now - this.last) / 1000);
    this.last = now;
    const c = this.cur;
    if (!c) return;
    c.t += dt;
    c.flick -= dt;
    if (c.flick <= 0) {
      c.flick = 0.09 + Math.random() * 0.08;
      this.render();
    }
    const a = Math.min(1, c.t / FADE, (c.each - c.t) / FADE);
    this.el.style.opacity = Math.max(0, a).toFixed(2);
    if (c.t >= c.each) this.next();
  }

  render() {
    const c = this.cur;
    if (!c) return;
    const k = c.clarity;
    let html = '';
    [...c.text].forEach((ch, i) => {
      let show = c.keep[i];
      // now and then a hidden letter surfaces, or a clear one slips back into glyphs
      if (!show && k > 0 && Math.random() < 0.12 * k) show = true;
      else if (show && k < 1 && ch !== ' ' && Math.random() < 0.03 * (1 - k)) show = false;
      if (show) html += ch === ' ' ? ' ' : ch.replace(/[<>&]/g, '');
      else html += `<i>${GLYPHS[(Math.random() * GLYPHS.length) | 0]}</i>`;
    });
    this.el.innerHTML = `<span>${html}</span>`;
  }
}
