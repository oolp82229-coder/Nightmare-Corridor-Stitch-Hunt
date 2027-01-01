import * as THREE from "three";
import { CONFIG } from "./config.js";

const vec = (x, y, z) => new THREE.Vector3(x, y, z);
const shared = {};

function boxGeometry(w, h, d) {
  const key = `box-${w}-${h}-${d}`;
  return shared[key] ||= new THREE.BoxGeometry(w, h, d);
}

function material(color, roughness = 0.82, metalness = 0.04, extra = {}) {
  return new THREE.MeshStandardMaterial({ color, roughness, metalness, ...extra });
}

export class World {
  constructor(canvas, quality = "cinematic") {
    this.canvas = canvas;
    this.quality = quality;
    this.renderer = new THREE.WebGLRenderer({
      canvas,
      antialias: quality === "cinematic",
      alpha: false,
      powerPreference: "high-performance"
    });
    this.renderer.setPixelRatio(Math.min(window.devicePixelRatio || 1, quality === "power" ? 1 : CONFIG.dprMax));
    this.renderer.setSize(window.innerWidth, window.innerHeight, false);
    this.renderer.outputColorSpace = THREE.SRGBColorSpace;
    this.renderer.toneMapping = THREE.ACESFilmicToneMapping;
    this.renderer.toneMappingExposure = 1.24;
    this.renderer.shadowMap.enabled = false;
    this.scene = new THREE.Scene();
    this.scene.background = new THREE.Color(0x08090d);
    this.scene.fog = new THREE.FogExp2(0x170b11, CONFIG.difficulties.normal.fog);
    this.camera = new THREE.PerspectiveCamera(CONFIG.difficulties.normal.fov, window.innerWidth / window.innerHeight, 0.1, 150);
    this.camera.position.set(0, 3.4, -7);
    this.camera.lookAt(0, 1.25, 12);
    this.time = 0;
    this.distance = 0;
    this.biomeIndex = 0;
    this.blackout = false;
    this.strobe = 0;
    this.sanity = 100;
    this.playerX = 0;
    this.playerY = 0;
    this.difficulty = CONFIG.difficulties.normal;
    this.isTitle = true;
    this.segments = [];
    this.obstaclePool = [];
    this.pickupPool = [];
    this.particles = [];
    this.flashlightTarget = new THREE.Object3D();
    this.scene.add(this.flashlightTarget);
    this.buildLighting();
    this.buildCorridor();
    this.buildActors();
    this.buildPools();
    this.setBiome(0);
    this.onResize = () => this.resize();
    window.addEventListener("resize", this.onResize);
    this.prewarm();
  }

  buildLighting() {
    this.ambient = new THREE.HemisphereLight(0x667587, 0x08080b, 0.34);
    this.scene.add(this.ambient);
    this.keyLight = new THREE.DirectionalLight(0x9ab2c4, 0.48);
    this.keyLight.position.set(-4, 7, -1);
    this.scene.add(this.keyLight);
    this.flashlight = new THREE.SpotLight(0xdcecff, 54, 45, Math.PI / 6, 0.5, 1.35);
    this.flashlight.position.set(0.32, 1.2, 0.45);
    this.flashlight.target = this.flashlightTarget;
    this.scene.add(this.flashlight);
    this.lamps = [];
    for (let i = 0; i < 4; i += 1) {
      const fixture = new THREE.Group();
      const body = new THREE.Mesh(boxGeometry(1.35, 0.08, 0.36), material(0x272b31, 0.5, 0.3));
      body.position.y = 5.16;
      fixture.add(body);
      const bulb = new THREE.Mesh(boxGeometry(0.86, 0.035, 0.18), new THREE.MeshBasicMaterial({ color: 0xc3e6ee }));
      bulb.position.y = 5.1;
      fixture.add(bulb);
      const light = new THREE.PointLight(0xc3e6ee, 2.4, 16, 1.7);
      light.position.set(0, 4.95, 4 + i * 19);
      this.scene.add(light);
      this.scene.add(fixture);
      this.lamps.push({ light, bulb, phase: i * 2.13, zOffset: 4 + i * 19 });
    }
    this.ambientFlash = new THREE.PointLight(0xa6e8ff, 0, 19, 1.3);
    this.scene.add(this.ambientFlash);
  }

  buildCorridor() {
    this.floorMat = material(0x292126, 0.32, 0.25);
    this.wallMat = material(0x33262b, 0.86, 0.1);
    this.ceilingMat = material(0x17171c, 0.93, 0.02);
    this.trimMat = material(0x645058, 0.36, 0.62, { emissive: 0x230f18 });
    this.laneMat = new THREE.MeshBasicMaterial({ color: 0x6d3034, transparent: true, opacity: 0.56 });
    this.riftMat = new THREE.MeshBasicMaterial({ color: 0x8e3156, transparent: true, opacity: 0.52, side: THREE.DoubleSide });
    for (let i = 0; i < CONFIG.segmentCount; i += 1) {
      const group = new THREE.Group();
      const floor = new THREE.Mesh(boxGeometry(CONFIG.corridorWidth, 0.3, CONFIG.segmentLength), this.floorMat);
      floor.position.y = -0.18;
      group.add(floor);
      const left = new THREE.Mesh(boxGeometry(0.34, 5.4, CONFIG.segmentLength), this.wallMat);
      left.position.set(-4.75, 2.5, 0);
      group.add(left);
      const right = left.clone();
      right.position.x = 4.75;
      group.add(right);
      const ceiling = new THREE.Mesh(boxGeometry(CONFIG.corridorWidth, 0.28, CONFIG.segmentLength), this.ceilingMat);
      ceiling.position.y = 5.38;
      group.add(ceiling);
      for (const x of [-1.22, 1.22]) {
        const stripe = new THREE.Mesh(boxGeometry(0.035, 0.012, CONFIG.segmentLength - 0.8), this.laneMat);
        stripe.position.set(x, -0.02, 0);
        group.add(stripe);
      }
      const bloodPanel = new THREE.Mesh(boxGeometry(0.14, 2.1, 1.1), this.trimMat);
      bloodPanel.position.set(i % 2 ? -4.54 : 4.54, 3.1, 1.6);
      group.add(bloodPanel);
      const pipes = new THREE.Mesh(boxGeometry(0.16, 0.16, CONFIG.segmentLength - 1), this.trimMat);
      pipes.position.set(i % 2 ? 4.43 : -4.43, 4.9, 0);
      group.add(pipes);
      group.position.z = i * CONFIG.segmentLength;
      this.scene.add(group);
      this.segments.push({ group, floor, left, right, ceiling, stripes: group.children.filter(child => child.geometry === boxGeometry(0.035, 0.012, CONFIG.segmentLength - 0.8)) });
    }
    this.rift = new THREE.Group();
    const ring = new THREE.Mesh(new THREE.TorusGeometry(3.1, 0.22, 10, 52), new THREE.MeshStandardMaterial({ color: 0x9a3e83, emissive: 0x701d61, emissiveIntensity: 2.4, metalness: 0.45, roughness: 0.25 }));
    ring.position.set(0, 2.35, 0);
    this.rift.add(ring);
    const core = new THREE.Mesh(new THREE.CircleGeometry(2.85, 40), this.riftMat);
    core.position.set(0, 2.35, -0.1);
    this.rift.add(core);
    this.rift.visible = false;
    this.scene.add(this.rift);
  }

  buildActors() {
    this.player = new THREE.Group();
    this.playerBody = new THREE.Group();
    const coat = material(0x252a31, 0.92, 0.02);
    const skin = material(0x8a6c68, 0.88, 0);
    const stitch = material(0x8d3f49, 0.5, 0.15, { emissive: 0x340a13 });
    const torso = new THREE.Mesh(boxGeometry(0.76, 1.02, 0.43), coat);
    torso.position.y = 1.08;
    this.playerBody.add(torso);
    const head = new THREE.Mesh(new THREE.SphereGeometry(0.26, 12, 10), skin);
    head.position.set(0, 1.79, 0.03);
    this.playerBody.add(head);
    for (const side of [-1, 1]) {
      const arm = new THREE.Mesh(new THREE.CylinderGeometry(0.09, 0.12, 0.78, 8), coat);
      arm.position.set(side * 0.48, 1.12, 0.04);
      arm.rotation.z = side * -0.12;
      this.playerBody.add(arm);
      const leg = new THREE.Mesh(new THREE.CylinderGeometry(0.12, 0.16, 0.82, 8), coat);
      leg.position.set(side * 0.2, 0.43, -0.02);
      this.playerBody.add(leg);
      for (let j = 0; j < 3; j += 1) {
        const seam = new THREE.Mesh(boxGeometry(0.29, 0.025, 0.012), stitch);
        seam.position.set(side * 0.12, 0.84 + j * 0.12, 0.222);
        seam.rotation.z = side * 0.22;
        this.playerBody.add(seam);
      }
    }
    const hair = new THREE.Mesh(new THREE.SphereGeometry(0.27, 10, 8, 0, Math.PI * 2, 0, Math.PI * 0.48), material(0x17171b, 0.95));
    hair.position.set(0, 1.84, -0.01);
    this.playerBody.add(hair);
    this.player.add(this.playerBody);
    this.scene.add(this.player);
    this.playerCoat = coat;

    this.monster = new THREE.Group();
    const flesh = material(0x5d363a, 0.5, 0.08, { emissive: 0x210509, emissiveIntensity: 0.6 });
    const bone = material(0x9b8580, 0.72, 0.01);
    const eye = new THREE.MeshBasicMaterial({ color: 0xff293a });
    const body = new THREE.Mesh(new THREE.CapsuleGeometry(0.55, 1.2, 4, 8), flesh);
    body.position.y = 1.15;
    this.monster.add(body);
    for (let i = 0; i < 3; i += 1) {
      const headShape = new THREE.Mesh(new THREE.SphereGeometry(0.23 + i * 0.035, 10, 8), flesh);
      headShape.position.set((i - 1) * 0.38, 2.05 - Math.abs(i - 1) * 0.12, 0.18);
      this.monster.add(headShape);
      const eyes = new THREE.Mesh(new THREE.SphereGeometry(0.055, 8, 6), eye);
      eyes.position.set((i - 1) * 0.38 + 0.09, 2.08 - Math.abs(i - 1) * 0.12, 0.39);
      this.monster.add(eyes);
    }
    for (let i = 0; i < 4; i += 1) {
      const arm = new THREE.Mesh(new THREE.CylinderGeometry(0.095, 0.045, 1.18, 7), i < 2 ? flesh : bone);
      arm.position.set((i % 2 ? 1 : -1) * (0.53 + Math.floor(i / 2) * 0.19), 1.25 - Math.floor(i / 2) * 0.14, 0.06);
      arm.rotation.z = (i % 2 ? -1 : 1) * 0.42;
      this.monster.add(arm);
    }
    this.monsterGlow = new THREE.PointLight(0xff263c, 2.6, 8, 1.8);
    this.monsterGlow.position.set(0, 1.8, 0.5);
    this.monster.add(this.monsterGlow);
    this.scene.add(this.monster);
  }

  buildPools() {
    this.obstacleMaterials = {
      stone: material(0x4b3b3d, 0.89, 0.08),
      rusty: material(0x69423c, 0.58, 0.48),
      dark: material(0x07080b, 0.98, 0),
      flesh: material(0x76504d, 0.5, 0.02),
      fake: material(0xa358c9, 0.25, 0.12, { emissive: 0x712397, emissiveIntensity: 1.5, transparent: true, opacity: 0.72 }),
      glow: material(0xd5a64d, 0.18, 0.4, { emissive: 0x8b5014, emissiveIntensity: 1.8 })
    };
    const variants = {};
    for (const kind of ["guillotine", "noose", "pit", "zombie", "barricade", "bloodhand"]) {
      const group = new THREE.Group();
      if (kind === "pit") {
        const hole = new THREE.Mesh(new THREE.CircleGeometry(0.95, 16), this.obstacleMaterials.dark);
        hole.rotation.x = -Math.PI / 2;
        hole.position.y = 0.012;
        group.add(hole);
        const rim = new THREE.Mesh(new THREE.TorusGeometry(0.82, 0.085, 6, 18), this.obstacleMaterials.rusty);
        rim.rotation.x = Math.PI / 2;
        rim.position.y = 0.025;
        group.add(rim);
      } else if (kind === "guillotine") {
        const beam = new THREE.Mesh(boxGeometry(1.35, 0.16, 0.22), this.obstacleMaterials.rusty);
        beam.position.y = 1.76;
        group.add(beam);
        const blade = new THREE.Mesh(new THREE.ConeGeometry(0.48, 0.2, 3), this.obstacleMaterials.stone);
        blade.position.set(0, 1.54, 0.02);
        blade.rotation.x = Math.PI;
        group.add(blade);
      } else if (kind === "noose") {
        const rope = new THREE.Mesh(new THREE.CylinderGeometry(0.025, 0.025, 1.5, 6), this.obstacleMaterials.rusty);
        rope.position.y = 1.78;
        group.add(rope);
        const loop = new THREE.Mesh(new THREE.TorusGeometry(0.26, 0.045, 6, 14), this.obstacleMaterials.rusty);
        loop.position.y = 1.02;
        group.add(loop);
      } else if (kind === "zombie") {
        const torso = new THREE.Mesh(boxGeometry(0.8, 0.48, 0.8), this.obstacleMaterials.flesh);
        torso.position.y = 0.35;
        group.add(torso);
        const head = new THREE.Mesh(new THREE.SphereGeometry(0.22, 8, 8), this.obstacleMaterials.flesh);
        head.position.set(0, 0.58, 0.42);
        group.add(head);
      } else if (kind === "bloodhand") {
        const blood = material(0x751621, 0.25, 0.12, { emissive: 0x9b1024, emissiveIntensity: 1.5, transparent: true, opacity: 0.84 });
        const wall = new THREE.Mesh(boxGeometry(1.9, 2.4, 0.35), blood);
        wall.position.y = 1.2;
        group.add(wall);
        for (let finger = 0; finger < 4; finger += 1) {
          const digit = new THREE.Mesh(new THREE.CapsuleGeometry(0.13, 0.55 + (finger % 2) * 0.2, 3, 5), blood);
          digit.position.set(-0.65 + finger * 0.43, 1.95, 0.22);
          digit.rotation.z = (finger - 1.5) * 0.08;
          group.add(digit);
        }
      } else {
        const crate = new THREE.Mesh(boxGeometry(1.42, 2.1, 0.62), this.obstacleMaterials.stone);
        crate.position.y = 1.04;
        group.add(crate);
        const cross = new THREE.Mesh(boxGeometry(1.45, 0.13, 0.68), this.obstacleMaterials.rusty);
        cross.position.y = 1.02;
        group.add(cross);
      }
      variants[kind] = group;
    }
    for (let i = 0; i < 42; i += 1) {
      const root = new THREE.Group();
      const meshes = {};
      for (const [kind, prototype] of Object.entries(variants)) {
        const variant = prototype.clone(true);
        variant.visible = false;
        root.add(variant);
        meshes[kind] = variant;
      }
      const fakeAura = new THREE.Mesh(new THREE.IcosahedronGeometry(0.9, 0), this.obstacleMaterials.fake);
      fakeAura.visible = false;
      root.add(fakeAura);
      this.scene.add(root);
      this.obstaclePool.push({ root, meshes, fakeAura, active: false, kind: "barricade", lane: 1, z: 0, fake: false });
    }
    this.pickupMaterial = material(0xbde9ef, 0.14, 0.55, { emissive: 0x316875, emissiveIntensity: 1.8 });
    for (let i = 0; i < 22; i += 1) {
      const mesh = new THREE.Mesh(new THREE.IcosahedronGeometry(0.3, 1), this.pickupMaterial);
      mesh.visible = false;
      this.scene.add(mesh);
      this.pickupPool.push({ mesh, active: false, kind: "battery", lane: 1, z: 0, collected: false });
    }
    this.particleMat = new THREE.MeshBasicMaterial({ color: 0xa5eaff, transparent: true, opacity: 0.86 });
    for (let i = 0; i < 40; i += 1) {
      const mesh = new THREE.Mesh(new THREE.SphereGeometry(0.045, 5, 4), this.particleMat);
      mesh.visible = false;
      this.scene.add(mesh);
      this.particles.push({ mesh, velocity: vec(0, 0, 0), life: 0 });
    }
  }

  async prewarm() {
    const warmScene = new THREE.Scene();
    this.scene.traverse(object => {
      if (object.isMesh) warmScene.add(new THREE.Mesh(object.geometry, object.material));
    });
    this.renderer.compile(warmScene, this.camera);
    if (this.renderer.compileAsync) await this.renderer.compileAsync(warmScene, this.camera);
    warmScene.clear();
  }

  setCharacter(character) {
    this.playerCoat.color.setHex(character === "female" ? 0x39252b : 0x252a31);
  }

  resize() {
    const width = window.innerWidth;
    const height = window.innerHeight;
    this.renderer.setPixelRatio(Math.min(window.devicePixelRatio || 1, CONFIG.dprMax));
    this.renderer.setSize(width, height, false);
    this.camera.aspect = width / height;
    this.camera.updateProjectionMatrix();
  }

  setQuality(mode) {
    this.quality = mode;
    const cap = mode === "power" ? 1 : CONFIG.dprMax;
    this.renderer.setPixelRatio(Math.min(window.devicePixelRatio || 1, cap));
    this.renderer.setSize(window.innerWidth, window.innerHeight, false);
    this.renderer.toneMappingExposure = mode === "cinematic" ? 1.24 : 1.08;
    this.renderer.setClearColor(mode === "cinematic" ? 0x08090d : 0x06070a);
  }

  setDifficulty(id) {
    this.difficulty = CONFIG.difficulties[id] || CONFIG.difficulties.normal;
    this.scene.fog.density = this.difficulty.fog;
    this.camera.fov = this.difficulty.fov;
    this.camera.updateProjectionMatrix();
    this.flashlight.angle = THREE.MathUtils.degToRad(id === "easy" ? 34 : id === "hard" ? 20 : 28);
    this.flashlight.distance = id === "easy" ? 54 : id === "hard" ? 27 : 42;
  }

  setBiome(index) {
    this.biomeIndex = ((index % CONFIG.biomes.length) + CONFIG.biomes.length) % CONFIG.biomes.length;
    const biome = CONFIG.biomes[this.biomeIndex];
    this.floorMat.color.setHex(biome.floor);
    this.wallMat.color.setHex(biome.wall);
    this.trimMat.color.set(biome.accent);
    this.laneMat.color.set(biome.accent);
    this.scene.fog.color.setHex(biome.fog);
    this.scene.background.setHex(biome.fog);
    this.ambient.color.set(biome.lamp);
    this.flashlight.color.set(this.biomeIndex === 3 ? 0xb9ffd7 : this.biomeIndex === 4 ? 0xffc19b : 0xdcecff);
    this.lamps.forEach((lamp, index) => {
      lamp.light.color.set(index === 1 ? 0xff394a : biome.lamp);
      lamp.bulb.material.color.set(index === 1 ? 0xff5d66 : biome.lamp);
    });
    const lampGlow = this.lamps[1]?.light;
    if (lampGlow) lampGlow.color.set(this.biomeIndex === 5 ? 0xff3345 : biome.lamp);
  }

  setBlackout(active) {
    this.blackout = active;
  }

  spawnObstacle(kind, lane, z, fake = false) {
    const entry = this.obstaclePool.find(item => !item.active);
    if (!entry) return null;
    entry.active = true;
    entry.kind = kind;
    entry.lane = lane;
    entry.z = z;
    entry.fake = fake;
    entry.root.position.set(CONFIG.lanes[lane], 0, z);
    entry.root.visible = true;
    for (const [name, mesh] of Object.entries(entry.meshes)) mesh.visible = name === kind && !fake;
    entry.fakeAura.visible = fake;
    entry.fakeAura.position.y = kind === "pit" ? 0.18 : 1.0;
    entry.fakeAura.scale.setScalar(kind === "pit" ? 1.1 : 0.84);
    return entry;
  }

  releaseObstacle(entry) {
    if (!entry || !entry.active) return;
    entry.active = false;
    entry.root.visible = false;
    entry.fakeAura.visible = false;
  }

  spawnPickup(kind, lane, z) {
    const entry = this.pickupPool.find(item => !item.active);
    if (!entry) return null;
    entry.active = true;
    entry.collected = false;
    entry.kind = kind;
    entry.lane = lane;
    entry.z = z;
    entry.mesh.visible = true;
    entry.mesh.position.set(CONFIG.lanes[lane], 1.05, z);
    const colors = { pill: 0x74f0bf, talisman: 0xffd976, battery: 0x72ddff, tape: 0xe9a1ff };
    entry.mesh.material.color.setHex(colors[kind] || colors.battery);
    entry.mesh.material.emissive.setHex(colors[kind] || colors.battery);
    return entry;
  }

  releasePickup(entry) {
    if (!entry || !entry.active) return;
    entry.active = false;
    entry.mesh.visible = false;
  }

  clearAhead(distance, clearDistance = CONFIG.portalClearDistance) {
    for (const entry of this.obstaclePool) {
      if (entry.active && entry.z >= distance - 3 && entry.z <= distance + clearDistance) this.releaseObstacle(entry);
    }
    for (const entry of this.pickupPool) {
      if (entry.active && entry.z >= distance - 1 && entry.z <= distance + clearDistance) this.releasePickup(entry);
    }
  }

  burst(position, count = 15, color = 0xa5eaff) {
    for (let i = 0; i < count; i += 1) {
      const particle = this.particles.find(item => item.life <= 0);
      if (!particle) return;
      particle.mesh.material.color.setHex(color);
      particle.mesh.position.copy(position);
      particle.velocity.set((Math.random() - 0.5) * 7, Math.random() * 5, Math.random() * 8);
      particle.life = 0.65 + Math.random() * 0.35;
      particle.mesh.visible = true;
    }
  }

  update(dt, state) {
    this.time += dt;
    this.distance = state.distance;
    this.sanity = state.san;
    this.playerX += (state.playerX - this.playerX) * Math.min(1, dt * (state.adrenaline ? 30 : this.difficulty.laneSpeed));
    this.playerY = state.playerY;
    this.strobe = Math.max(0, state.strobeFlash - dt * 2.1);
    this.scene.fog.density = this.blackout ? this.difficulty.fog * 1.55 : this.difficulty.fog * (1 + (100 - state.san) / 100 * 0.22);
    const segmentOffset = state.distance % CONFIG.segmentLength;
    this.segments.forEach((segment, index) => {
      segment.group.position.z = state.distance - segmentOffset + (index - 2) * CONFIG.segmentLength;
    });
    this.player.position.set(this.playerX, this.playerY, state.distance);
    this.playerBody.rotation.z = state.sliding ? -0.28 : Math.sin(this.time * 9) * 0.022;
    this.playerBody.scale.y = state.sliding ? 0.58 : 1;
    this.player.visible = true;
    this.monster.visible = true;
    if (this.isTitle) {
      this.player.position.set(-1.25 + Math.sin(this.time * 1.1) * 0.035, 0, 1.15);
      this.player.rotation.y = Math.PI;
      this.monster.position.set(1.22 + Math.sin(this.time * 0.9) * 0.04, 0.05, 4.1);
      this.camera.position.set(0.18 + Math.sin(this.time * 0.65) * 0.045, 2.45 + Math.cos(this.time * 0.9) * 0.025, -6.5);
      this.camera.lookAt(0.3, 1.55, 5.8);
    } else {
      this.player.position.set(this.playerX, this.playerY, state.distance);
      this.player.rotation.y = 0;
      this.monster.position.set(this.playerX * 0.76 + Math.sin(this.time * 2.2) * 0.35, Math.abs(Math.sin(this.time * 7)) * 0.08, state.distance - state.monsterDistance);
      this.camera.position.set(this.playerX * 0.55 + Math.sin(this.time * 5.2) * state.shake, 3.45 + this.playerY * 0.22 + Math.sin(this.time * 8) * (0.04 + state.shake), state.distance - 6.4);
      this.camera.lookAt(this.playerX * 0.25, 1.38 + this.playerY * 0.12, state.distance + 11);
    }
    this.monster.rotation.y = Math.sin(this.time * 1.4) * 0.16;
    this.monsterGlow.intensity = 1.8 + state.danger * 3;
    const lowSanity = Math.max(0, (40 - state.san) / 40);
    this.camera.rotation.z += Math.sin(this.time * 2.8) * lowSanity * 0.035;
    this.camera.fov = this.difficulty.fov + lowSanity * Math.sin(this.time * 3.8) * 3.8 + this.strobe * 8;
    this.camera.updateProjectionMatrix();
    const torchSway = state.sliding ? 0.7 : 1;
    this.flashlight.position.set(this.playerX + 0.32 + Math.sin(this.time * 8) * 0.04, 1.28 * torchSway + this.playerY, state.distance + 0.4);
    this.flashlightTarget.position.set(this.playerX + Math.sin(this.time * 4.5) * 0.28, 1 + Math.cos(this.time * 5.4) * 0.13, state.distance + 22);
    const sanityFlicker = state.san < 38 && Math.sin(this.time * 21) > 0.84 ? 0.37 : 1;
    this.flashlight.intensity = (state.flashlightIntensity || 54) * sanityFlicker + this.strobe * 95;
    this.ambientFlash.position.set(this.playerX, 1.4, state.distance + 3);
    this.ambientFlash.intensity = this.strobe * 8;
    this.lamps.forEach((lamp, index) => {
      lamp.light.position.z = state.distance - (state.distance % 18) + lamp.zOffset;
      const wave = Math.sin(this.time * 8.6 + lamp.phase) * Math.sin(this.time * 23.4 + lamp.phase * 2);
      let flicker = wave > 0.78 ? 0.16 : wave > 0.62 ? 1.36 : wave > 0.48 ? 0.61 : 1;
      if (this.biomeIndex === 5 && index === 1) flicker = 0.42 + Math.sin(this.time * 8.5) * 0.45;
      if (this.blackout) flicker = Math.sin(this.time * 39 + lamp.phase) > 0.96 ? 0.35 : 0.018;
      lamp.light.intensity = (2.1 * flicker + this.strobe * 2.4);
      lamp.bulb.material.color.set(this.blackout ? 0x1a232b : CONFIG.biomes[this.biomeIndex].lamp);
    });
    this.rift.visible = state.riftVisible === true;
    if (this.rift.visible) {
      this.rift.position.set(0, 0, state.nextPortal);
      this.rift.rotation.z = Math.sin(this.time * 1.2) * 0.05;
      this.rift.children[0].rotation.z = this.time * 0.55;
    }
    for (const entry of this.obstaclePool) {
      if (!entry.active) continue;
      if (entry.kind === "zombie") entry.z -= dt * 1.8;
      entry.root.position.z = entry.z;
      const activeMesh = entry.meshes[entry.kind];
      if (activeMesh && entry.kind === "noose") activeMesh.rotation.z = Math.sin(this.time * 2.8 + entry.z) * 0.08;
      if (entry.fake) entry.fakeAura.rotation.y += dt * 1.5;
    }
    for (const entry of this.pickupPool) {
      if (!entry.active) continue;
      entry.mesh.rotation.y += dt * 1.8;
      entry.mesh.position.y = 1.08 + Math.sin(this.time * 3 + entry.z) * 0.12;
    }
    for (const particle of this.particles) {
      if (particle.life <= 0) continue;
      particle.life -= dt;
      particle.velocity.y -= dt * 5;
      particle.mesh.position.addScaledVector(particle.velocity, dt);
      particle.mesh.scale.setScalar(Math.max(0.05, particle.life));
      if (particle.life <= 0) particle.mesh.visible = false;
    }
    this.renderer.render(this.scene, this.camera);
  }

  showTitle() {
    this.isTitle = true;
    this.player.visible = false;
    this.monster.visible = false;
    this.camera.position.set(0.22, 2.5, -6.5);
    this.camera.lookAt(0.4, 1.8, 6);
  }

  startRun() {
    this.isTitle = false;
    for (const entry of this.obstaclePool) this.releaseObstacle(entry);
    for (const entry of this.pickupPool) this.releasePickup(entry);
    this.blackout = false;
  }

  dispose() {
    window.removeEventListener("resize", this.onResize);
    this.renderer.dispose();
    this.scene.traverse(object => {
      if (object.geometry && !Object.values(shared).includes(object.geometry)) object.geometry.dispose();
    });
  }
}
