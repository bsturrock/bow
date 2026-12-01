import * as THREE from 'three';
import { geoBox, mat } from './rig.js';

// Loadout: slot 1 is always the bow; slot 2 holds one melee weapon found in the world.
// Melee damage is flat, so a weapon that two-shots early zombies falls off as wave health climbs;
// tiers/upgrades can raise dmg later without touching the swing code.
export const WEAPONS = {
  bow: { id: 'bow', name: 'BOW', type: 'bow' },
  machete: {
    id: 'machete',
    name: 'MACHETE',
    type: 'melee',
    dmg: 60, // wave 1-2 walkers (90 / 115 hp) die in two hits; three from wave 3
    range: 2.0, // m from the hunter's centre to the zombie's edge
    arc: 1.1, // half-angle of the swing in front of the hunter (rad)
    swing: 0.72, // seconds per swing
    hitAt: 0.42, // fraction of the swing where the blade connects
    cleave: 2, // zombies hit per swing
    power: 0.75, // knockback / gore
    points: 130, // melee kills pay more than arrow kills
  },
};

export function createWeapon(id) {
  return { ...WEAPONS[id], tier: 0 };
}

// ---------------------------------------------------------------- models
function part(g, w, h, d, x, y, z, color, rot) {
  const m = new THREE.Mesh(geoBox(w, h, d), mat(color));
  m.position.set(x, y, z);
  if (rot) m.rotation.set(...rot);
  m.castShadow = true;
  g.add(m);
  return m;
}

/** Handle below the origin (-y), blade up +y, cutting edge toward +z, flat faces on ±x. */
export function makeMachete() {
  const g = new THREE.Group();
  part(g, 0.04, 0.15, 0.05, 0, -0.08, 0, '#2a1a10');
  for (const y of [-0.04, -0.11]) part(g, 0.044, 0.012, 0.012, 0, y, 0, '#b89a5a');
  part(g, 0.05, 0.022, 0.08, 0, 0.005, 0.004, '#3a3a3a');
  part(g, 0.012, 0.26, 0.06, 0, 0.14, 0.006, '#9ea3a8');
  part(g, 0.012, 0.22, 0.078, 0, 0.37, 0.012, '#a9aeb3');
  part(g, 0.012, 0.12, 0.064, 0, 0.5, 0.006, '#a9aeb3', [0.55, 0, 0]);
  part(g, 0.013, 0.46, 0.012, 0, 0.27, 0.046, '#e6eaee'); // honed edge
  part(g, 0.014, 0.07, 0.03, 0, 0.3, 0.02, '#5c140e'); // old blood
  return g;
}

let glintTex;
function glintTexture() {
  if (glintTex) return glintTex;
  const c = document.createElement('canvas');
  c.width = c.height = 64;
  const x = c.getContext('2d');
  const gr = x.createRadialGradient(32, 32, 0, 32, 32, 32);
  gr.addColorStop(0, 'rgba(255,255,255,1)');
  gr.addColorStop(0.2, 'rgba(255,240,200,0.8)');
  gr.addColorStop(1, 'rgba(255,220,150,0)');
  x.fillStyle = gr;
  x.fillRect(0, 0, 64, 64);
  // four-point star
  x.fillStyle = 'rgba(255,250,230,0.9)';
  x.fillRect(31, 4, 2, 56);
  x.fillRect(4, 31, 56, 2);
  return (glintTex = new THREE.CanvasTexture(c));
}

/** Pulsing star that marks a pickup; shows through roofs so an indoor find still catches the eye. */
export function glintSprite() {
  const s = new THREE.Sprite(new THREE.SpriteMaterial({ map: glintTexture(), color: '#ffe9b0', transparent: true, depthWrite: false, depthTest: false, blending: THREE.AdditiveBlending }));
  s.scale.setScalar(0.7);
  s.renderOrder = 4;
  return s;
}
