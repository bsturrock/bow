import * as THREE from 'three';
import { addBox, mat } from './rig.js';
import { pick } from './util.js';
import { makeArrowGeometry, arrowMaterial } from './arrows.js';

// Part fields: joint (relative to parent pivot), size, offset (box center from joint),
// mass, cone/twist (ragdoll joint limits), head/vital/limb/arm/leg flags, decor().

// ---------------------------------------------------------------- bows
const BOW_WOOD = '#6b4423';
const STRING = '#efe6cf';
const CURVES = {
  held: (t, o) => o.set(0, 0.24 * t * t, 0.66 * t), // tips toward -/+z, belly toward +y
  slung: (t, o) => o.set(0, 0.62 * t, -0.13 * t * t), // upright, tips curling back
};

/** Bare bow (limb + string) that can take on perk glow. kind: 'held' | 'slung'. */
export function bowModel(kind = 'held') {
  const curve = CURVES[kind];
  const g = new THREE.Group();
  const pts = [];
  for (let i = 0; i <= 6; i++) pts.push(curve(-1 + i / 3, new THREE.Vector3()));
  const limb = new THREE.Mesh(new THREE.TubeGeometry(new THREE.CatmullRomCurve3(pts), 10, kind === 'held' ? 0.028 : 0.026, 4), mat(BOW_WOOD));
  limb.castShadow = true;
  g.add(limb);
  const a = curve(-1, new THREE.Vector3()), b = curve(1, new THREE.Vector3());
  const sGeo = new THREE.BufferGeometry();
  sGeo.setAttribute('position', new THREE.BufferAttribute(new Float32Array([b.x, b.y, b.z, (a.x + b.x) / 2, (a.y + b.y) / 2, (a.z + b.z) / 2, a.x, a.y, a.z]), 3));
  const string = new THREE.Line(sGeo, new THREE.LineBasicMaterial({ color: STRING }));
  g.add(string);
  const bands = [];
  const _o = new THREE.Vector3();
  const model = {
    group: g,
    limb,
    string,
    sGeo,
    glowMat: null,
    limbPoint: (t, out) => g.localToWorld(curve(t, out)),
    /** Perk colours: the last one lights the limb and string, each one wraps a pair of bands. */
    setGlow(colors) {
      for (const m of bands) m.removeFromParent();
      bands.length = 0;
      if (!colors.length) {
        limb.material = mat(BOW_WOOD);
        string.material.color.set(STRING);
        model.glowMat = null;
        return;
      }
      const c = colors[colors.length - 1];
      model.glowMat = new THREE.MeshLambertMaterial({ color: new THREE.Color(BOW_WOOD).lerp(new THREE.Color(c), 0.25), emissive: c, emissiveIntensity: 0.9, flatShading: true });
      limb.material = model.glowMat;
      string.material.color.set(c).lerp(new THREE.Color('#ffffff'), 0.4);
      colors.forEach((col, i) => {
        const bm = new THREE.MeshBasicMaterial({ color: col });
        for (const t of [-(0.3 + 0.2 * i), 0.3 + 0.2 * i]) {
          if (Math.abs(t) > 0.95) continue;
          const m = new THREE.Mesh(new THREE.BoxGeometry(0.09, 0.09, 0.09), bm);
          m.position.copy(curve(t, _o));
          g.add(m);
          bands.push(m);
        }
      });
    },
  };
  return model;
}

// ---------------------------------------------------------------- hunter
function makeBow(forearm, s) {
  const handY = -forearm.geometry.parameters.height / 2;
  const model = bowModel('held');
  const g = model.group;
  g.position.set(0, handY, 0);
  forearm.add(g);
  addBox(g, [0.07, 0.09, 0.16], [0, 0, 0], '#2b1d12'); // grip wrap
  const sGeo = model.sGeo;
  const nocked = new THREE.Mesh(makeArrowGeometry(), arrowMaterial());
  nocked.rotation.x = Math.PI / 2; // arrow +Z -> local -Y (toward target)
  nocked.visible = false;
  g.add(nocked);
  addBox(g, [0.1, 0.1, 0.1], [0, 0.0, 0], '#d9a066'); // fist
  let vib = 0;
  return Object.assign(model, {
    setDraw(d, drawing, ready, dt) {
      vib = drawing ? 0 : Math.max(0, vib - dt * 3);
      const wobble = vib > 0 ? Math.sin(vib * 90) * 0.08 * vib : 0;
      const midY = 0.24 + d * 0.5 + wobble;
      const a = sGeo.attributes.position;
      a.setY(1, midY);
      a.needsUpdate = true;
      nocked.visible = ready; // empty bow = still reloading
      nocked.position.set(0, midY - 0.9, 0);
    },
    release() {
      vib = 1;
    },
    tipWorld(out) {
      return g.localToWorld(out.set(0, -0.12, 0));
    },
  });
}

export const HUNTER = {
  colors: { skin: '#d9a066', shirt: '#4a6b3a', vest: '#6b4a2b', pants: '#4b3f2e', boot: '#2e2218', hat: '#5e4128' },
  parts: [
    {
      name: 'torso', joint: [0, 0.92, 0], size: [0.46, 0.62, 0.26], offset: [0, 0.31, 0], color: 'shirt', mass: 6, vital: true,
      decor(m, s, c) {
        addBox(m, [0.48 * s, 0.4 * s, 0.28 * s], [0, 0.04 * s, 0], c.vest);
        addBox(m, [0.48 * s, 0.07 * s, 0.28 * s], [0, -0.24 * s, 0], '#2a1d12');
        const quiver = addBox(m, [0.14, 0.55, 0.14], [0.1, 0.1, -0.2], '#5a3a1e', { rot: [0.15, 0, -0.35] });
        for (let i = 0; i < 4; i++) addBox(quiver, [0.025, 0.12, 0.05], [(i - 1.5) * 0.03, 0.32, 0], i % 2 ? '#f0e6d0' : '#c0392b');
      },
    },
    {
      name: 'head', parent: 'torso', joint: [0, 0.62, 0], size: [0.28, 0.3, 0.28], offset: [0, 0.16, 0], color: 'skin', mass: 1.4, head: true, cone: 0.7, twist: 0.5,
      decor(m, s, c) {
        const brim = new THREE.Mesh(new THREE.CylinderGeometry(0.3, 0.3, 0.035, 8), mat(c.hat));
        brim.position.y = 0.14;
        brim.castShadow = true;
        m.add(brim);
        const crown = new THREE.Mesh(new THREE.CylinderGeometry(0.15, 0.18, 0.16, 7), mat(c.hat));
        crown.position.y = 0.23;
        crown.castShadow = true;
        m.add(crown);
        addBox(m, [0.24, 0.12, 0.06], [0, -0.1, 0.13], '#4a3020'); // beard
        addBox(m, [0.04, 0.04, 0.02], [0.07, 0.03, 0.141], '#1a1410');
        addBox(m, [0.04, 0.04, 0.02], [-0.07, 0.03, 0.141], '#1a1410');
      },
    },
    { name: 'armUL', parent: 'torso', joint: [0.3, 0.56, 0], size: [0.13, 0.34, 0.13], offset: [0, -0.16, 0], color: 'shirt', mass: 1.1, limb: true, arm: true, cone: 1.5, twist: 0.6 },
    {
      name: 'armLL', parent: 'armUL', joint: [0, -0.32, 0], size: [0.11, 0.32, 0.11], offset: [0, -0.15, 0], color: 'shirt', mass: 0.8, limb: true, arm: true, cone: 1.2, twist: 0.3,
      decor(m, s) {
        m.userData.bow = makeBow(m, s);
      },
    },
    { name: 'armUR', parent: 'torso', joint: [-0.3, 0.56, 0], size: [0.13, 0.34, 0.13], offset: [0, -0.16, 0], color: 'shirt', mass: 1.1, limb: true, arm: true, cone: 1.5, twist: 0.6 },
    {
      name: 'armLR', parent: 'armUR', joint: [0, -0.32, 0], size: [0.11, 0.32, 0.11], offset: [0, -0.15, 0], color: 'shirt', mass: 0.8, limb: true, arm: true, cone: 1.2, twist: 0.3,
      decor(m, s, c) {
        addBox(m, [0.1, 0.1, 0.1], [0, -0.17, 0], c.skin);
      },
    },
    { name: 'legUL', parent: 'torso', joint: [0.12, 0, 0], size: [0.17, 0.44, 0.17], offset: [0, -0.21, 0], color: 'pants', mass: 2, limb: true, leg: true, cone: 1.1, twist: 0.3 },
    {
      name: 'legLL', parent: 'legUL', joint: [0, -0.42, 0], size: [0.15, 0.46, 0.15], offset: [0, -0.22, 0], color: 'pants', mass: 1.4, limb: true, leg: true, cone: 1.2, twist: 0.2,
      decor(m, s, c) {
        addBox(m, [0.17, 0.14, 0.24], [0, -0.17, 0.04], c.boot);
      },
    },
    { name: 'legUR', parent: 'torso', joint: [-0.12, 0, 0], size: [0.17, 0.44, 0.17], offset: [0, -0.21, 0], color: 'pants', mass: 2, limb: true, leg: true, cone: 1.1, twist: 0.3 },
    {
      name: 'legLR', parent: 'legUR', joint: [0, -0.42, 0], size: [0.15, 0.46, 0.15], offset: [0, -0.22, 0], color: 'pants', mass: 1.4, limb: true, leg: true, cone: 1.2, twist: 0.2,
      decor(m, s, c) {
        addBox(m, [0.17, 0.14, 0.24], [0, -0.17, 0.04], c.boot);
      },
    },
  ],
};

// ---------------------------------------------------------------- zombie
export function zombieColors() {
  return {
    skin: pick(['#7d9a62', '#8aa56e', '#6f8c5a', '#9aa77a', '#7f8f6a']),
    shirt: pick(['#4f5d7a', '#6b3b3b', '#7a7350', '#3f5a52', '#8a8a80', '#5a4a6b']),
    pants: pick(['#3b352c', '#2f3a4a', '#4a3f30', '#2a2a2a']),
  };
}

export const ZOMBIE = {
  colors: { skin: '#7d9a62', shirt: '#4f5d7a', pants: '#3b352c' },
  parts: [
    {
      name: 'torso', joint: [0, 0.95, 0], size: [0.5, 0.68, 0.28], offset: [0, 0.34, 0], color: 'shirt', mass: 6, vital: true,
      decor(m, s) {
        const n = 2 + ((Math.random() * 3) | 0);
        for (let i = 0; i < n; i++) {
          const w = (0.08 + Math.random() * 0.16) * s;
          addBox(m, [w, w * (0.6 + Math.random()), 0.012 * s], [(Math.random() - 0.5) * 0.36 * s, (Math.random() - 0.5) * 0.5 * s, 0.145 * s], pick(['#5c0d0a', '#3a0806', '#6e1410']), { shadow: false });
        }
        if (Math.random() < 0.4) {
          const g = addBox(m, [0.2 * s, 0.22 * s, 0.014 * s], [0.06 * s, 0.05 * s, 0.146 * s], '#3a0806', { shadow: false });
          for (let i = 0; i < 3; i++) addBox(g, [0.17 * s, 0.025 * s, 0.012], [0, (i - 1) * 0.06 * s, 0.006], '#e6dcc0', { shadow: false });
        }
      },
    },
    {
      name: 'head', parent: 'torso', joint: [0, 0.68, 0.03], size: [0.3, 0.32, 0.3], offset: [0, 0.17, 0.02], color: 'skin', mass: 1.5, head: true, cone: 0.75, twist: 0.5,
      decor(m, s) {
        addBox(m, [0.07 * s, 0.045 * s, 0.02 * s], [0.075 * s, 0.035 * s, 0.152 * s], '#ff2a12', { basic: true, shadow: false });
        addBox(m, [0.07 * s, 0.045 * s, 0.02 * s], [-0.075 * s, 0.035 * s, 0.152 * s], '#ff2a12', { basic: true, shadow: false });
        addBox(m, [0.16 * s, 0.05 * s, 0.02 * s], [0, -0.08 * s, 0.152 * s], '#1e0806', { shadow: false });
        addBox(m, [0.05 * s, 0.09 * s, 0.015 * s], [0.03 * s, -0.13 * s, 0.153 * s], '#6e1410', { shadow: false });
        for (let i = 0; i < 3; i++) addBox(m, [0.08 * s, 0.05 * s, 0.1 * s], [(Math.random() - 0.5) * 0.2 * s, 0.17 * s, (Math.random() - 0.5) * 0.2 * s], '#2a2620');
      },
    },
    { name: 'armUL', parent: 'torso', joint: [0.32, 0.62, 0], size: [0.14, 0.38, 0.14], offset: [0, -0.17, 0], color: 'shirt', mass: 1.2, limb: true, arm: true, cone: 1.6, twist: 0.6 },
    { name: 'armLL', parent: 'armUL', joint: [0, -0.36, 0], size: [0.12, 0.38, 0.12], offset: [0, -0.18, 0], color: 'skin', mass: 0.9, limb: true, arm: true, cone: 1.3, twist: 0.3 },
    { name: 'armUR', parent: 'torso', joint: [-0.32, 0.62, 0], size: [0.14, 0.38, 0.14], offset: [0, -0.17, 0], color: 'shirt', mass: 1.2, limb: true, arm: true, cone: 1.6, twist: 0.6 },
    { name: 'armLR', parent: 'armUR', joint: [0, -0.36, 0], size: [0.12, 0.38, 0.12], offset: [0, -0.18, 0], color: 'skin', mass: 0.9, limb: true, arm: true, cone: 1.3, twist: 0.3 },
    { name: 'legUL', parent: 'torso', joint: [0.13, 0, 0], size: [0.19, 0.46, 0.19], offset: [0, -0.22, 0], color: 'pants', mass: 2, limb: true, leg: true, cone: 1.2, twist: 0.3 },
    { name: 'legLL', parent: 'legUL', joint: [0, -0.44, 0], size: [0.16, 0.5, 0.16], offset: [0, -0.24, 0], color: 'pants', mass: 1.4, limb: true, leg: true, cone: 1.3, twist: 0.2 },
    { name: 'legUR', parent: 'torso', joint: [-0.13, 0, 0], size: [0.19, 0.46, 0.19], offset: [0, -0.22, 0], color: 'pants', mass: 2, limb: true, leg: true, cone: 1.2, twist: 0.3 },
    { name: 'legLR', parent: 'legUR', joint: [0, -0.44, 0], size: [0.16, 0.5, 0.16], offset: [0, -0.24, 0], color: 'pants', mass: 1.4, limb: true, leg: true, cone: 1.3, twist: 0.2 },
  ],
};

