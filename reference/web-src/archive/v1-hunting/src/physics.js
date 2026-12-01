import * as CANNON from 'cannon-es';

const world = new CANNON.World({ gravity: new CANNON.Vec3(0, -16, 0) });
world.broadphase = new CANNON.SAPBroadphase(world);
world.allowSleep = true;
world.solver.iterations = 12;
world.defaultContactMaterial.friction = 0.6;
world.defaultContactMaterial.restitution = 0.06;

const ground = new CANNON.Body({ type: CANNON.Body.STATIC, shape: new CANNON.Plane() });
ground.quaternion.setFromEuler(-Math.PI / 2, 0, 0);
world.addBody(ground);

export const physics = { world, ground };

export function stepPhysics(dt) {
  if (dt > 0) world.step(1 / 60, dt, 5);
}
