// Flow field toward the hunter on a grid (1 m so zombies can thread doorways). Rebuilt when the hunter changes cell
// or when the map opens up (gates).
const NB = [
  [1, 0], [-1, 0], [0, 1], [0, -1],
  [1, 1], [1, -1], [-1, 1], [-1, -1],
];

export class Nav {
  constructor(world, bounds, cell = 2) {
    this.world = world;
    this.cell = cell;
    this.clearR = cell >= 2 ? 0.45 : 0.3; // a cell is walkable if a body this wide fits at its centre
    this.x0 = bounds.minX;
    this.z0 = bounds.minZ;
    this.w = Math.ceil((bounds.maxX - bounds.minX) / cell);
    this.h = Math.ceil((bounds.maxZ - bounds.minZ) / cell);
    this.blocked = new Uint8Array(this.w * this.h);
    // bit 1: wall between this cell and its +x neighbour; bit 2: ... and its +z neighbour.
    // Walls are thinner than a cell, so both sides can be clear while the step between them isn't.
    this.edges = new Uint8Array(this.w * this.h);
    this.dist = new Int32Array(this.w * this.h);
    this.queue = new Int32Array(this.w * this.h);
    this.target = -1;
    this.rebuild();
  }

  rebuild() {
    const { w, h, cell, blocked, edges } = this;
    const a = { x: 0, y: 0.3, z: 0 }, b = { x: 0, y: 0.3, z: 0 };
    for (let j = 0; j < h; j++)
      for (let i = 0; i < w; i++) {
        const x = this.x0 + (i + 0.5) * cell, z = this.z0 + (j + 0.5) * cell;
        blocked[j * w + i] = this.world.isClear(x, z, this.clearR) ? 0 : 1;
      }
    for (let j = 0; j < h; j++)
      for (let i = 0; i < w; i++) {
        const c = j * w + i;
        let e = 0;
        a.x = this.x0 + (i + 0.5) * cell;
        a.z = this.z0 + (j + 0.5) * cell;
        if (!blocked[c]) {
          if (i + 1 < w && !blocked[c + 1] && this.world.raySegment(a, ((b.x = a.x + cell), (b.z = a.z), b))) e |= 1;
          if (j + 1 < h && !blocked[c + w] && this.world.raySegment(a, ((b.x = a.x), (b.z = a.z + cell), b))) e |= 2;
        }
        edges[c] = e;
      }
    this.target = -1;
  }

  /** Can a body step from cell c in 4-direction k (index into NB)? */
  open(c, k) {
    const { w, edges } = this;
    if (k === 0) return !(edges[c] & 1);
    if (k === 1) return !(edges[c - 1] & 1);
    if (k === 2) return !(edges[c] & 2);
    return !(edges[c - w] & 2);
  }

  cellOf(x, z) {
    const i = Math.floor((x - this.x0) / this.cell), j = Math.floor((z - this.z0) / this.cell);
    if (i < 0 || j < 0 || i >= this.w || j >= this.h) return -1;
    return j * this.w + i;
  }

  update(px, pz) {
    const c = this.cellOf(px, pz);
    if (c < 0 || c === this.target) return;
    this.target = c;
    const { w, h, dist, queue, blocked } = this;
    dist.fill(1e9);
    let head = 0, tail = 0;
    dist[c] = 0;
    queue[tail++] = c;
    while (head < tail) {
      const cur = queue[head++];
      const ci = cur % w, cj = (cur / w) | 0;
      const d = dist[cur] + 1;
      for (let k = 0; k < 4; k++) {
        const ni = ci + NB[k][0], nj = cj + NB[k][1];
        if (ni < 0 || nj < 0 || ni >= w || nj >= h) continue;
        const n = nj * w + ni;
        if (blocked[n] || dist[n] <= d || !this.open(cur, k)) continue;
        dist[n] = d;
        queue[tail++] = n;
      }
    }
  }

  /** Writes a unit heading toward the next cell downhill. Returns false if unreachable.
   *  A body wedged into a blocked cell (against a wall) steps out to the best open neighbour. */
  dirTo(x, z, out) {
    const { w, h, dist, blocked, cell } = this;
    const c = this.cellOf(x, z);
    if (c < 0) return false;
    const ci = c % w, cj = (c / w) | 0;
    let best = -1, bestD = dist[c];
    for (let k = 0; k < 8; k++) {
      const ni = ci + NB[k][0], nj = cj + NB[k][1];
      if (ni < 0 || nj < 0 || ni >= w || nj >= h) continue;
      const n = nj * w + ni;
      if (blocked[n]) continue;
      if (k < 4) {
        if (!this.open(c, k)) continue;
      } else {
        // diagonal: both L-shaped routes round the corner must be walkable (no corner cutting)
        const a = cj * w + ni, b = nj * w + ci; // step x first / step z first
        if (blocked[a] || blocked[b]) continue;
        const kx = NB[k][0] > 0 ? 0 : 1, kz = NB[k][1] > 0 ? 2 : 3;
        if (!this.open(c, kx) || !this.open(a, kz) || !this.open(c, kz) || !this.open(b, kx)) continue;
      }
      const d = dist[n] + (k >= 4 ? 0.4 : 0);
      if (d < bestD) (bestD = d), (best = n);
    }
    if (best < 0) return false;
    const tx = this.x0 + ((best % w) + 0.5) * cell, tz = this.z0 + (((best / w) | 0) + 0.5) * cell;
    const dx = tx - x, dz = tz - z, l = Math.hypot(dx, dz) || 1;
    out.x = dx / l;
    out.z = dz / l;
    return true;
  }

  /** Path distance to the hunter in cells (1e9 = unreachable). */
  distAt(x, z) {
    const c = this.cellOf(x, z);
    return c < 0 ? 1e9 : this.dist[c];
  }
}
