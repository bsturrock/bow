// Godot look test: export a slice of the built map (and the hunter's rig) so the Godot project can
// render exactly the same geometry. Loaded only with ?export in the URL.
//
// Output (all returned to the caller, who writes the files):
//   slice.glb  every visible mesh inside the slice box, world transforms baked, merged per material
//              group into meshes named G<n>; meta.groups[n] says which material, roof and shadow flags
//   hunter.glb the hunter's rig with its hierarchy (pivots P_<part>, boxes M_<part>), at the origin
//   meta       materials, groups, lights, sprites (+ textures as data URLs), colliders, roofs/rooms,
//              global lighting and fog, viewpoints
import * as THREE from 'three';
import { GLTFExporter } from 'three/addons/exporters/GLTFExporter.js';
import { mergeGeometries } from 'three/addons/utils/BufferGeometryUtils.js';
import { makeArrowGeometry } from './arrows.js';
import { buildRig } from './rig.js';
import { ZOMBIE, zombieColors } from './characters.js';

export const BOX = { x0: -24, x1: 32, z0: -60, z1: 36 };
const MARGIN = 2;
const inBox = (x, z, m = MARGIN) => x > BOX.x0 - m && x < BOX.x1 + m && z > BOX.z0 - m && z < BOX.z1 + m;
const hex = (c) => c.getHexString();
const r4 = (v) => Math.round(v * 1e4) / 1e4;

function visibleChain(o, camera) {
  for (let p = o; p; p = p.parent) if (!p.visible) return false;
  return o.layers.test(camera.layers);
}

export async function exportSlice(game) {
  const { scene, camera, map, world } = game;
  scene.updateMatrixWorld(true);
  const materials = [], matIndex = new Map();
  const textures = [], texIndex = new Map();
  const texId = (t) => {
    if (!t?.image) return -1;
    if (!texIndex.has(t.uuid)) {
      const img = t.image;
      let url;
      if (img.toDataURL) url = img.toDataURL('image/png');
      else {
        const c = document.createElement('canvas');
        c.width = img.width;
        c.height = img.height;
        c.getContext('2d').drawImage(img, 0, 0);
        url = c.toDataURL('image/png');
      }
      texIndex.set(t.uuid, textures.length);
      textures.push(url);
    }
    return texIndex.get(t.uuid);
  };
  const cutZone = (cut) => Object.keys(map.roofs).find((z) => map.roofs[z].cut === cut) ?? '';
  const anim = new Map();
  const hm = map.hm;
  if (hm?.lake) anim.set(hm.lake.material, 'lake');
  if (hm?.shipMat) anim.set(hm.shipMat, 'ship');
  if (hm?.coals) anim.set(hm.coals.material, 'coals');
  const matId = (m) => {
    if (!matIndex.has(m)) {
      const occl = m.userData.occl;
      matIndex.set(m, materials.length);
      materials.push({
        kind: m.isMeshBasicMaterial ? 'basic' : m.isMeshPhongMaterial ? 'phong' : m.isMeshLambertMaterial ? 'lambert' : m.type,
        color: m.color ? hex(m.color) : 'ffffff',
        emissive: m.emissive ? hex(m.emissive) : '000000',
        emissiveIntensity: m.emissiveIntensity ?? 1,
        opacity: m.opacity,
        transparent: m.transparent,
        side: m.side === THREE.DoubleSide ? 'double' : m.side === THREE.BackSide ? 'back' : 'front',
        flat: !!m.flatShading,
        blend: m.blending === THREE.AdditiveBlending ? 'add' : 'normal',
        depthWrite: m.depthWrite,
        depthTest: m.depthTest,
        fog: m.fog !== false,
        fade: occl ? (occl.aim ? 'aim' : 'noaim') : '',
        cut: occl?.cut ? cutZone(occl.cut) : '',
        map: texId(m.map),
        anim: anim.get(m) || '',
        name: m.name || '',
      });
    }
    return matIndex.get(m);
  };

  // roofs: indoor zones (a roof group, walls slice down) and buildings (a roof group, lifts off)
  const roofs = {}, roofOf = new Map();
  for (const [zone, r] of Object.entries(map.roofs)) {
    const rects = [];
    for (let j = 0; j < map.H; j++)
      for (let i = 0; i < map.W; i++) if (map.ch(i, j) === zone) rects.push([-64 + i * 4, -60 + i * 4, -64 + j * 4, -60 + j * 4]);
    roofs[zone] = { kind: 'zone', h: r.h, rects };
    roofOf.set(r.group, zone);
  }
  map.buildings.forEach((b, i) => {
    if (!b.roof) return;
    const id = `b${i}`;
    roofs[id] = { kind: 'building', name: b.name, rects: b.rooms.map((r) => r.slice()) };
    roofOf.set(b.roof, id);
  });
  const roofFor = (o) => {
    for (let p = o; p; p = p.parent) if (roofOf.has(p)) return roofOf.get(p);
    return '';
  };

  // occluders: what can stand between the hunter and the camera. Every building (its walls, roof and
  // everything else under its root) and every indoor zone (the walls that slice down) is one; its
  // meshes go in groups of their own so Godot can lower one building at a time. Trees are tagged
  // 'trees' (they fade, not lower).
  const occluders = {}, occOf = new Map();
  map.buildings.forEach((b, i) => {
    const [x0, x1, z0, z1] = b.areas.reduce((a, r) => [Math.min(a[0], r[0]), Math.max(a[1], r[1]), Math.min(a[2], r[2]), Math.max(a[3], r[3])], [1e9, -1e9, 1e9, -1e9]);
    if (!b.areas.length || !inBox((x0 + x1) / 2, (z0 + z1) / 2, 2)) return;
    const id = `b${i}`;
    occluders[id] = { kind: 'building', name: b.name, h: b.wallH, areas: b.areas.map((r) => r.map(r4)), rooms: b.rooms.map((r) => r.map(r4)), walls: b.walls.map((r) => r.map(r4)) };
    occOf.set(b.root, id);
  });
  for (const [zone, r] of Object.entries(roofs)) if (r.kind === 'zone') occluders[zone] = { kind: 'zone', name: map.zones?.[zone]?.name || zone, h: r.h, areas: r.rects, rooms: r.rects, walls: [] };
  const occFor = (o, info) => {
    for (let p = o; p; p = p.parent) if (occOf.has(p)) return occOf.get(p);
    if (o.name === 'trees') return 'trees';
    return info.cut || '';
  };
  const trees = [];

  // ---- geometry: bake every visible mesh, keep triangles whose centroid is in the box
  const skip = new Set([game.player.root]);
  const groups = new Map(); // key -> { mat, roof, cast, vc, uv, geos: [] }
  const _m = new THREE.Matrix4(), _c = new THREE.Color();
  const addGeo = (srcGeo, matrix, material, o, range, instColor) => {
    const m = matId(material);
    const info = materials[m];
    const vc = !!(material.vertexColors && srcGeo.attributes.color) || !!instColor;
    const uv = info.map >= 0 && !!srcGeo.attributes.uv;
    let g = srcGeo.index ? srcGeo.toNonIndexed() : srcGeo.clone();
    for (const k of Object.keys(g.attributes)) if (!['position', 'normal', 'uv', 'color'].includes(k)) g.deleteAttribute(k);
    for (const k of Object.keys(g.morphAttributes)) delete g.morphAttributes[k];
    if (!g.attributes.normal) g.computeVertexNormals();
    g.applyMatrix4(matrix);
    const pos = g.attributes.position, nor = g.attributes.normal, uvs = g.attributes.uv, col = g.attributes.color;
    const start = range ? range.start : 0, end = range ? Math.min(pos.count, range.start + range.count) : pos.count;
    const P = [], N = [], U = [], C = [];
    for (let t = start; t + 2 < end; t += 3) {
      const cx = (pos.getX(t) + pos.getX(t + 1) + pos.getX(t + 2)) / 3, cz = (pos.getZ(t) + pos.getZ(t + 1) + pos.getZ(t + 2)) / 3;
      if (!inBox(cx, cz)) continue;
      for (let v = t; v < t + 3; v++) {
        P.push(pos.getX(v), pos.getY(v), pos.getZ(v));
        N.push(nor.getX(v), nor.getY(v), nor.getZ(v));
        if (uv) U.push(uvs.getX(v), uvs.getY(v));
        if (vc) {
          if (col && material.vertexColors) _c.setRGB(col.getX(v), col.getY(v), col.getZ(v));
          else _c.setRGB(1, 1, 1);
          if (instColor) _c.multiply(instColor);
          C.push(_c.r, _c.g, _c.b);
        }
      }
    }
    g.dispose();
    if (!P.length) return;
    const out = new THREE.BufferGeometry();
    out.setAttribute('position', new THREE.Float32BufferAttribute(P, 3));
    out.setAttribute('normal', new THREE.Float32BufferAttribute(N, 3));
    if (uv) out.setAttribute('uv', new THREE.Float32BufferAttribute(U, 2));
    if (vc) out.setAttribute('color', new THREE.Float32BufferAttribute(C, 3));
    const roof = roofFor(o);
    const occ = occFor(o, info);
    const cast = !!o.castShadow, recv = !!o.receiveShadow;
    const key = `${m}|${roof}|${occ}|${cast}|${recv}|${vc}|${uv}`;
    if (!groups.has(key)) groups.set(key, { mat: m, roof, occ, cast, recv, vc, uv, geos: [] });
    groups.get(key).geos.push(out);
  };

  const sprites = [], lights = [];
  const stack = [scene];
  while (stack.length) {
    const o = stack.pop();
    if (skip.has(o) || !o.visible) continue;
    for (const c of o.children) stack.push(c);
    if (o.isSprite) {
      if (!visibleChain(o, camera)) continue;
      const p = o.getWorldPosition(new THREE.Vector3()), s = o.getWorldScale(new THREE.Vector3());
      if (!inBox(p.x, p.z, 4)) continue;
      const m = o.material;
      sprites.push({
        pos: [r4(p.x), r4(p.y), r4(p.z)], scale: [r4(s.x), r4(s.y)], color: hex(m.color), opacity: m.opacity, rotation: m.rotation,
        blend: m.blending === THREE.AdditiveBlending ? 'add' : 'normal', depthWrite: m.depthWrite, depthTest: m.depthTest, fog: m.fog !== false,
        tex: texId(m.map), center: [o.center.x, o.center.y],
      });
      continue;
    }
    if (o.isPointLight || o.isSpotLight) {
      const p = o.getWorldPosition(new THREE.Vector3());
      if (o.intensity <= 0 || !inBox(p.x, p.z, o.distance || 30)) continue;
      lights.push({ type: o.isSpotLight ? 'spot' : 'point', pos: [r4(p.x), r4(p.y), r4(p.z)], color: hex(o.color), intensity: o.intensity, distance: o.distance, decay: o.decay, shadow: o.castShadow });
      continue;
    }
    if (!(o.isMesh || o.isInstancedMesh) || o.isSkinnedMesh) continue;
    if (!visibleChain(o, camera)) continue;
    const mats = Array.isArray(o.material) ? o.material : [o.material];
    const parts = Array.isArray(o.material) ? o.geometry.groups.map((gr) => ({ m: o.material[gr.materialIndex], range: gr })) : [{ m: mats[0], range: null }];
    if (o.isInstancedMesh) {
      for (let i = 0; i < o.count; i++) {
        o.getMatrixAt(i, _m);
        _m.premultiply(o.matrixWorld);
        if (o.name === 'trees' && o.geometry.type !== 'CylinderGeometry') {
          // a canopy: where it stands and how wide it is (for the see-through fade)
          const e = _m.elements, sx = Math.hypot(e[0], e[1], e[2]);
          if (inBox(e[12], e[14], 4)) trees.push([r4(e[12]), r4(e[14]), r4(1.5 * sx), r4(4.8 * Math.hypot(e[4], e[5], e[6]))]);
        }
        const inst = o.instanceColor ? new THREE.Color().fromArray(o.instanceColor.array, i * 3) : null;
        for (const { m, range } of parts) if (m?.visible !== false) addGeo(o.geometry, _m, m, o, range, inst);
      }
    } else for (const { m, range } of parts) if (m?.visible !== false) addGeo(o.geometry, o.matrixWorld, m, o, range, null);
  }

  // ---- slice.glb
  const out = new THREE.Scene();
  const groupMeta = [];
  for (const g of groups.values()) {
    const geo = mergeGeometries(g.geos, false);
    for (const x of g.geos) x.dispose();
    const info = materials[g.mat];
    const src = [...matIndex.entries()].find(([, i]) => i === g.mat)[0];
    const pm = new THREE.MeshBasicMaterial({ name: `BH${g.mat}`, map: g.uv && src.map ? src.map : null, vertexColors: g.vc });
    const mesh = new THREE.Mesh(geo, pm);
    mesh.name = `G${groupMeta.length}`;
    out.add(mesh);
    groupMeta.push({ name: mesh.name, mat: g.mat, roof: g.roof, occ: g.occ, cast: g.cast, recv: g.recv, vc: g.vc, uv: g.uv, tris: geo.attributes.position.count / 3, kind: info.kind });
  }
  const exporter = new GLTFExporter();
  const slice = await exporter.parseAsync(out, { binary: true, onlyVisible: true });

  // ---- hunter.glb: hierarchy kept, at the origin facing +z
  const p = game.player;
  for (const part of p.rig.list) {
    part.pivot.name = `P_${part.name}`;
    part.mesh.name = `M_${part.name}`;
  }
  p.root.name = 'hunter';
  // weapon nodes the Godot side poses or toggles by name
  p.bow.group.name = 'bow';
  p.bow.limb.name = 'bow_limb';
  const nocked = p.bow.group.children.find((o) => o.isMesh && o.geometry === makeArrowGeometry());
  if (nocked) nocked.name = 'nocked';
  p.machete.name = 'machete';
  p.slung.name = 'slung';
  const saved = new Map();
  p.root.traverse((o) => (saved.set(o, o.userData), (o.userData = {})));
  const clone = p.root.clone(true);
  for (const [o, u] of saved) o.userData = u;
  clone.position.set(0, 0, 0);
  clone.rotation.set(0, 0, 0);
  const drop = [];
  clone.traverse((o) => {
    if (o.isLight || o.isLine || o.isPoints || o.isSprite) drop.push(o);
    else if (o.isMesh) {
      const m = Array.isArray(o.material) ? o.material[0] : o.material;
      o.material = new THREE.MeshBasicMaterial({ name: `BH${matId(m)}`, map: m.map || null });
    }
  });
  for (const o of drop) o.removeFromParent();
  const hunter = await exporter.parseAsync(clone, { binary: true, onlyVisible: false });
  const rig = p.rig.list.map((part) => ({ name: part.name, parent: part.parent?.name || '', rest: part.restPos.toArray().map(r4), rot: [part.pivot.rotation.x, part.pivot.rotation.y, part.pivot.rotation.z].map(r4), order: part.pivot.rotation.order, visible: part.mesh.visible }));

  // ---- zombies.glb: 8 random looks of the box zombie at scale 1, rest pose (Z<k>/P_<part>/M_<part>)
  const zgroup = new THREE.Group();
  for (let k = 0; k < 8; k++) {
    const rig = buildRig(ZOMBIE, { scale: 1, colors: zombieColors() });
    rig.root.name = `Z${k}`;
    for (const part of rig.list) {
      part.pivot.name = `P_${part.name}`;
      part.mesh.name = `M_${part.name}`;
    }
    rig.root.traverse((o) => {
      o.userData = {};
      if (o.isMesh) {
        const m = Array.isArray(o.material) ? o.material[0] : o.material;
        o.material = new THREE.MeshBasicMaterial({ name: `BH${matId(m)}`, map: m.map || null });
      }
    });
    zgroup.add(rig.root);
  }
  const zombies = await exporter.parseAsync(zgroup, { binary: true, onlyVisible: false });
  const zparts = ZOMBIE.parts.map((d) => ({
    name: d.name, parent: d.parent || '', joint: d.joint, size: d.size, offset: d.offset, mass: d.mass,
    cone: d.cone ?? 0, twist: d.twist ?? 0, head: !!d.head, vital: !!d.vital, limb: !!d.limb, arm: !!d.arm, leg: !!d.leg,
  }));
  const spawns = [];
  for (const zone in map.spawns) for (const s of map.spawns[zone]) if (inBox(s.x, s.z, -1)) spawns.push([r4(s.x), r4(s.z), zone]);

  // ---- colliders, rooms, globals
  const colliders = world.colliders
    .filter((c) => {
      const [x0, x1, z0, z1] = world.ext(c);
      return inBox((x0 + x1) / 2, (z0 + z1) / 2, 2);
    })
    .map((c) => (c.type === 'box' ? { type: 'box', min: [r4(c.minX), r4(c.minZ)], max: [r4(c.maxX), r4(c.maxZ)], h: c.h, kind: c.kind } : { type: 'circle', pos: [r4(c.x), r4(c.z)], r: c.r, h: c.h, kind: c.kind }));
  const hemi = scene.children.find((o) => o.isHemisphereLight);
  const meta = {
    box: BOX,
    materials,
    groups: groupMeta,
    textures,
    sprites,
    lights,
    colliders,
    roofs,
    occluders,
    trees,
    rig,
    hunterLeg: 0.88,
    zombie: { parts: zparts, leg: 0.93, radius: 0.36 },
    spawns,
    // bow: limb curve tips and string rest (bow local frame), arrow leaves from tip, string colour
    bow: { tips: [[0, 0.24, 0.66], [0, 0.24, -0.66]], restY: 0.24, tip: [0, -0.12, 0], nockY: -0.9, string: '#efe6cf' },
    globals: {
      background: hex(scene.background),
      fog: { color: hex(scene.fog.color), density: scene.fog.density },
      hemi: { sky: hex(hemi.color), ground: hex(hemi.groundColor), intensity: hemi.intensity },
      moon: { color: hex(game.sun.color), intensity: game.sun.intensity, offset: [-18, 42, 14], shadowBox: 34, mapSize: 2048, bias: game.sun.shadow.bias, normalBias: game.sun.shadow.normalBias },
      camera: { fov: camera.fov, near: camera.near, far: camera.far, offset: [0, 27, 18], lookY: 0.6 },
      fade: { radius: 0.24, aimRadius: 0.15, playerY: 1.1 },
      cut: 1.8,
    },
  };
  return { slice: new Uint8Array(slice), hunter: new Uint8Array(hunter), zombies: new Uint8Array(zombies), meta };
}
