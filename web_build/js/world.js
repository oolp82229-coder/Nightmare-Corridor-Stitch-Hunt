import * as THREE from "three";
import { EffectComposer } from "three/addons/postprocessing/EffectComposer.js";
import { RenderPass } from "three/addons/postprocessing/RenderPass.js";
import { ShaderPass } from "three/addons/postprocessing/ShaderPass.js";
import { UnrealBloomPass } from "three/addons/postprocessing/UnrealBloomPass.js";
import { CONFIG } from "./config.js?v=7";

const vec = (x, y, z) => new THREE.Vector3(x, y, z);
const shared = {};
const taperedGeometryCache = new Map();
const FilmLookShader = {
  uniforms: { tDiffuse: { value: null }, uTime: { value: 0 }, uStrength: { value: 0.22 } },
  vertexShader: "varying vec2 vUv; void main(){ vUv=uv; gl_Position=projectionMatrix*modelViewMatrix*vec4(position,1.0); }",
  fragmentShader: `
    uniform sampler2D tDiffuse;
    uniform float uTime;
    uniform float uStrength;
    varying vec2 vUv;
    float hash(vec2 p){ return fract(sin(dot(p,vec2(127.1,311.7)))*43758.5453); }
    void main(){
      vec4 color=texture2D(tDiffuse,vUv);
      float edge=distance(vUv,vec2(0.5));
      float vignette=1.0-smoothstep(0.22,0.82,edge*1.35);
      float grain=(hash(floor(vUv*vec2(900.0,600.0)+uTime*53.0))-0.5)*0.035;
      color.rgb*=mix(0.58,1.0,vignette);
      color.rgb+=grain*uStrength;
      gl_FragColor=color;
    }`
};

function boxGeometry(w, h, d) {
  const key = `box-${w}-${h}-${d}`;
  return shared[key] ||= new THREE.BoxGeometry(w, h, d);
}

function sphereGeometry(widthSegments = 16, heightSegments = 12) {
  const key = `sphere-${widthSegments}-${heightSegments}`;
  return shared[key] ||= new THREE.SphereGeometry(1, widthSegments, heightSegments);
}

function ellipsoid(parent, position, scale, mat, segments = 16) {
  const mesh = new THREE.Mesh(sphereGeometry(segments, Math.max(8, segments - 4)), mat);
  mesh.position.set(...position);
  mesh.scale.set(...scale);
  parent.add(mesh);
  return mesh;
}

function link(parent, start, end, radius, mat, radialSegments = 8) {
  const from = new THREE.Vector3(...start);
  const to = new THREE.Vector3(...end);
  const direction = to.clone().sub(from);
  const mesh = new THREE.Mesh(
    new THREE.CylinderGeometry(radius * 0.78, radius, direction.length(), radialSegments),
    mat
  );
  mesh.position.copy(from).add(to).multiplyScalar(0.5);
  mesh.quaternion.setFromUnitVectors(new THREE.Vector3(0, 1, 0), direction.normalize());
  parent.add(mesh);
  return mesh;
}

function tube(parent, points, radius, mat, tubularSegments = 16) {
  const curve = new THREE.CatmullRomCurve3(points.map(point => new THREE.Vector3(...point)));
  const mesh = new THREE.Mesh(new THREE.TubeGeometry(curve, tubularSegments, radius, 6, false), mat);
  parent.add(mesh);
  return mesh;
}

function taperedTube(parent, points, radii, mat, tubularSegments = 20, radialSegments = 8) {
  const key = JSON.stringify([points, radii, tubularSegments, radialSegments]);
  let geometry = taperedGeometryCache.get(key);
  if (!geometry) {
    const curve = new THREE.CatmullRomCurve3(points.map(point => new THREE.Vector3(...point)));
    const frames = curve.computeFrenetFrames(tubularSegments, false);
    const vertices = [];
    const indices = [];
    const radiusAt = t => {
      const position = t * (radii.length - 1);
      const lower = Math.floor(position);
      const blend = position - lower;
      return THREE.MathUtils.lerp(radii[lower], radii[Math.min(lower + 1, radii.length - 1)], blend);
    };
    for (let ring = 0; ring <= tubularSegments; ring += 1) {
      const t = ring / tubularSegments;
      const center = curve.getPointAt(t);
      const radius = radiusAt(t);
      for (let segment = 0; segment <= radialSegments; segment += 1) {
        const angle = segment / radialSegments * Math.PI * 2;
        const normal = frames.normals[ring].clone().multiplyScalar(Math.cos(angle));
        const binormal = frames.binormals[ring].clone().multiplyScalar(Math.sin(angle));
        const vertex = center.clone().addScaledVector(normal.add(binormal), radius);
        vertices.push(vertex.x, vertex.y, vertex.z);
      }
    }
    for (let ring = 0; ring < tubularSegments; ring += 1) {
      for (let segment = 0; segment < radialSegments; segment += 1) {
        const a = ring * (radialSegments + 1) + segment;
        const b = a + radialSegments + 1;
        indices.push(a, a + 1, b, b, a + 1, b + 1);
      }
    }
    geometry = new THREE.BufferGeometry();
    geometry.setAttribute("position", new THREE.Float32BufferAttribute(vertices, 3));
    geometry.setIndex(indices);
    geometry.computeVertexNormals();
    geometry.computeBoundingSphere();
    taperedGeometryCache.set(key, geometry);
  }
  const mesh = new THREE.Mesh(geometry, mat);
  parent.add(mesh);
  return mesh;
}

function material(color, roughness = 0.82, metalness = 0.04, extra = {}) {
  return new THREE.MeshStandardMaterial({ color, roughness, metalness, ...extra });
}

function surfaceMaps(size, kind, renderer) {
  const canvases = [document.createElement("canvas"), document.createElement("canvas"), document.createElement("canvas")];
  for (const canvas of canvases) {
    canvas.width = size;
    canvas.height = size;
  }
  const [diffuse, bump, roughness] = canvases;
  const d = diffuse.getContext("2d");
  const b = bump.getContext("2d");
  const r = roughness.getContext("2d");
  const base = {
    floor: 148,
    metal: 132,
    cloth: 116,
    leather: 91,
    flesh: 164,
    ceiling: 132,
    concrete: 139,
    wall: 160
  }[kind] || 160;
  d.fillStyle = `rgb(${base},${base - 7},${base - 5})`;
  d.fillRect(0, 0, size, size);
  b.fillStyle = "rgb(132,132,132)";
  b.fillRect(0, 0, size, size);
  const roughnessBase = { floor: 126, metal: 188, cloth: 224, leather: 176, flesh: 216, ceiling: 232, concrete: 224 }[kind] || 216;
  r.fillStyle = `rgb(${roughnessBase},${roughnessBase},${roughnessBase})`;
  r.fillRect(0, 0, size, size);
  const tile = size / (kind === "floor" ? 4 : 5);
  if (kind === "wall") {
    const rowHeight = tile * 0.52;
    for (let row = 0; row < size / rowHeight; row += 1) {
      const offset = row % 2 ? tile / 2 : 0;
      for (let x = -tile; x < size + tile; x += tile) {
        const left = x + offset;
        const shade = Math.floor(Math.random() * 22);
        d.fillStyle = `rgb(${base - shade},${base - 10 - shade},${base - 7 - shade})`;
        d.fillRect(left + 3, row * rowHeight + 3, tile - 6, rowHeight - 6);
        b.fillStyle = `rgb(${152 + shade},${152 + shade},${152 + shade})`;
        b.fillRect(left + 2, row * rowHeight + 2, tile - 4, rowHeight - 4);
        r.fillStyle = "#b8b8b8";
        r.fillRect(left + 2, row * rowHeight + 2, tile - 4, rowHeight - 4);
      }
      d.fillStyle = "#282326";
      d.fillRect(0, row * rowHeight, size, Math.max(3, size / 260));
      b.fillStyle = "#474747";
      b.fillRect(0, row * rowHeight, size, Math.max(3, size / 260));
      r.fillStyle = "#e7e7e7";
      r.fillRect(0, row * rowHeight, size, Math.max(3, size / 260));
    }
  } else if (kind === "floor" || kind === "metal") {
    for (let x = 0; x <= size; x += tile) {
      d.fillStyle = "#51484a";
      d.fillRect(x, 0, Math.max(2, size / 420), size);
      b.fillStyle = "#555";
      b.fillRect(x, 0, Math.max(2, size / 420), size);
      r.fillStyle = "#e2e2e2";
      r.fillRect(x, 0, Math.max(2, size / 420), size);
    }
    for (let y = 0; y <= size; y += tile) {
      d.fillStyle = "#51484a";
      d.fillRect(0, y, size, Math.max(2, size / 420));
      b.fillStyle = "#555";
      b.fillRect(0, y, size, Math.max(2, size / 420));
      r.fillStyle = "#e2e2e2";
      r.fillRect(0, y, size, Math.max(2, size / 420));
    }
  } else if (kind === "cloth") {
    for (let thread = 0; thread < size; thread += Math.max(2, size / 512)) {
      d.fillStyle = thread % 2 ? "rgba(255,239,221,0.055)" : "rgba(17,14,15,0.075)";
      d.fillRect(thread, 0, 1, size);
      b.fillStyle = thread % 2 ? "rgba(174,174,174,0.4)" : "rgba(88,88,88,0.38)";
      b.fillRect(thread, 0, 1, size);
    }
    for (let thread = 0; thread < size; thread += Math.max(3, size / 256)) {
      d.fillStyle = "rgba(18,15,16,0.04)";
      d.fillRect(0, thread, size, 1);
      b.fillStyle = "rgba(74,74,74,0.28)";
      b.fillRect(0, thread, size, 1);
    }
  } else if (kind === "leather") {
    for (let pore = 0; pore < size * 0.72; pore += 1) {
      const x = Math.random() * size;
      const y = Math.random() * size;
      const radius = 0.4 + Math.random() * 1.8;
      d.fillStyle = `rgba(18,14,13,${0.04 + Math.random() * 0.12})`;
      d.beginPath();
      d.ellipse(x, y, radius, radius * (0.45 + Math.random() * 0.6), Math.random(), 0, Math.PI * 2);
      d.fill();
      b.fillStyle = Math.random() > 0.5 ? "#a5a5a5" : "#5c5c5c";
      b.fillRect(x, y, 1.5, 1.5);
    }
  } else if (kind === "flesh") {
    for (let vein = 0; vein < 42; vein += 1) {
      const x = Math.random() * size;
      const y = Math.random() * size;
      d.strokeStyle = "rgba(92,43,48,0.16)";
      d.lineWidth = 1 + Math.random() * 2;
      d.beginPath();
      d.moveTo(x, y);
      d.lineTo(x + (Math.random() - 0.5) * size * 0.05, y + size * (0.018 + Math.random() * 0.035));
      d.lineTo(x + (Math.random() - 0.5) * size * 0.08, y + size * (0.04 + Math.random() * 0.05));
      d.stroke();
    }
  } else if (kind === "ceiling" || kind === "concrete") {
    const stainCount = kind === "ceiling" ? 150 : 220;
    for (let stain = 0; stain < stainCount; stain += 1) {
      const x = Math.random() * size;
      const y = Math.random() * size;
      const radius = size * (0.008 + Math.random() * 0.04);
      d.fillStyle = `rgba(${kind === "ceiling" ? "52,48,47" : "45,43,42"},${0.025 + Math.random() * 0.09})`;
      d.beginPath();
      d.ellipse(x, y, radius, radius * (0.2 + Math.random() * 0.65), Math.random() * Math.PI, 0, Math.PI * 2);
      d.fill();
      b.fillStyle = Math.random() > 0.5 ? "rgba(190,190,190,0.28)" : "rgba(58,58,58,0.28)";
      b.beginPath();
      b.ellipse(x, y, radius, radius * 0.3, Math.random() * Math.PI, 0, Math.PI * 2);
      b.fill();
    }
    const crackCount = kind === "ceiling" ? 34 : 18;
    for (let crack = 0; crack < crackCount; crack += 1) {
      const x = Math.random() * size;
      const y = Math.random() * size;
      const length = size * (0.025 + Math.random() * 0.12);
      d.strokeStyle = "rgba(38,34,34,0.48)";
      d.lineWidth = Math.max(1, size / 900);
      d.beginPath();
      d.moveTo(x, y);
      d.lineTo(x + length * 0.28, y + length * 0.12);
      d.lineTo(x + length * 0.54, y - length * 0.08);
      d.lineTo(x + length, y + length * 0.18);
      d.stroke();
      b.strokeStyle = "rgba(52,52,52,0.58)";
      b.lineWidth = d.lineWidth;
      b.stroke();
    }
  }
  for (let i = 0; i < (kind === "metal" ? 42 : 90); i += 1) {
    const x = Math.random() * size;
    const y = Math.random() * size;
    const radius = size * (0.008 + Math.random() * 0.045);
    const stain = kind === "metal" ? `rgba(92,35,23,${0.04 + Math.random() * 0.15})` : `rgba(30,18,19,${0.03 + Math.random() * 0.17})`;
    d.fillStyle = stain;
    d.beginPath();
    d.ellipse(x, y, radius, radius * (0.2 + Math.random() * 0.8), Math.random() * 3, 0, Math.PI * 2);
    d.fill();
    b.fillStyle = `rgba(${Math.random() > 0.5 ? 210 : 45},${Math.random() > 0.5 ? 210 : 45},${Math.random() > 0.5 ? 210 : 45},0.24)`;
    b.beginPath();
    b.ellipse(x, y, radius, radius * 0.32, Math.random() * 3, 0, Math.PI * 2);
    b.fill();
    if (kind === "floor" && i % 4 === 0) {
      r.fillStyle = "rgba(35,35,35,0.6)";
      r.beginPath();
      r.ellipse(x, y, radius * 1.4, radius * 0.38, Math.random() * 3, 0, Math.PI * 2);
      r.fill();
      d.fillStyle = "rgba(118,17,26,0.21)";
      d.beginPath();
      d.ellipse(x, y, radius * 0.8, radius * 0.25, Math.random() * 3, 0, Math.PI * 2);
      d.fill();
    }
  }
  if (kind === "wall") {
    for (let i = 0; i < 28; i += 1) {
      const x = Math.random() * size;
      const y = Math.random() * size;
      d.strokeStyle = "rgba(42,35,36,0.7)";
      d.lineWidth = Math.max(2, size / 500);
      d.beginPath();
      d.moveTo(x, y);
      d.lineTo(x + (Math.random() - 0.5) * size * 0.08, y + size * (0.025 + Math.random() * 0.05));
      d.lineTo(x + (Math.random() - 0.5) * size * 0.1, y + size * (0.06 + Math.random() * 0.08));
      d.stroke();
    }
  }
  const makeTexture = (canvas, color) => {
    const texture = new THREE.CanvasTexture(canvas);
    texture.wrapS = texture.wrapT = THREE.RepeatWrapping;
    texture.repeat.set(
      kind === "floor" ? 2 : kind === "cloth" ? 2.8 : kind === "leather" ? 2 : 1.4,
      kind === "floor" ? 8 : kind === "cloth" ? 3.2 : kind === "leather" ? 2.2 : 2
    );
    texture.anisotropy = Math.min(8, renderer.capabilities.getMaxAnisotropy());
    if (color) texture.colorSpace = THREE.SRGBColorSpace;
    return texture;
  };
  return { map: makeTexture(diffuse, true), bumpMap: makeTexture(bump, false), roughnessMap: makeTexture(roughness, false) };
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
    this.renderer.toneMappingExposure = 1.9;
    this.renderer.shadowMap.enabled = false;
    this.renderer.shadowMap.type = THREE.PCFSoftShadowMap;
    this.scene = new THREE.Scene();
    this.scene.background = new THREE.Color(0x08090d);
    this.scene.fog = new THREE.FogExp2(0x170b11, CONFIG.difficulties.normal.fog);
    this.camera = new THREE.PerspectiveCamera(CONFIG.difficulties.normal.fov, window.innerWidth / window.innerHeight, 0.1, 150);
    this.camera.up.set(0, 1, 0);
    this.camera.rotation.set(0, 0, 0);
    this.camera.position.set(0, 3.4, -7);
    this.camera.lookAt(new THREE.Vector3(0, 1.25, 12));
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
    this.firstPerson = false;
    this.segments = [];
    this.obstaclePool = [];
    this.pickupPool = [];
    this.particles = [];
    this.flashlightTarget = new THREE.Object3D();
    this.scene.add(this.flashlightTarget);
    this.buildLighting();
    this.buildCorridor();
    this.buildActors();
    this.buildTitleStage();
    this.buildPools();
    this.setBiome(0);
    if (quality === "cinematic") this.createPostProcessing();
    this.refreshQuality(quality);
    this.onResize = () => this.resize();
    window.addEventListener("resize", this.onResize);
    this.prewarm();
  }

  buildLighting() {
    this.ambient = new THREE.HemisphereLight(0xc3d8e8, 0x514b49, 2.8);
    this.scene.add(this.ambient);
    this.keyLight = new THREE.DirectionalLight(0xd4e7f2, 2.7);
    this.keyLight.position.set(-4, 7, -1);
    this.scene.add(this.keyLight);
    this.flashlight = new THREE.SpotLight(0xf0f6ff, 92, 68, Math.PI / 4.8, 0.5, 1.1);
    this.flashlight.position.set(0.32, 1.2, 0.45);
    this.flashlight.target = this.flashlightTarget;
    this.flashlight.castShadow = true;
    this.flashlight.shadow.mapSize.set(1024, 1024);
    this.flashlight.shadow.camera.near = 0.5;
    this.flashlight.shadow.camera.far = 46;
    this.flashlight.shadow.bias = -0.00015;
    this.scene.add(this.flashlight);
    this.rainPositions = new Float32Array(48 * 6);
    this.rainGeometry = new THREE.BufferGeometry();
    this.rainGeometry.setAttribute("position", new THREE.BufferAttribute(this.rainPositions, 3).setUsage(THREE.DynamicDrawUsage));
    this.rain = new THREE.LineSegments(
      this.rainGeometry,
      new THREE.LineBasicMaterial({ color: 0x9fc8df, transparent: true, opacity: 0.19, depthWrite: false })
    );
    this.scene.add(this.rain);
    this.dustMotes = [];
    const moteMaterial = new THREE.MeshBasicMaterial({ color: 0xd3e7ed, transparent: true, opacity: 0.52, depthWrite: false });
    for (let i = 0; i < 36; i += 1) {
      const mote = new THREE.Mesh(new THREE.SphereGeometry(0.018 + Math.random() * 0.022, 5, 4), moteMaterial);
      mote.userData.noShadow = true;
      mote.userData.phase = Math.random() * Math.PI * 2;
      mote.userData.baseX = (Math.random() - 0.5) * 5.2;
      mote.userData.baseY = 0.35 + Math.random() * 4.1;
      mote.userData.baseZ = 2 + Math.random() * 22;
      this.scene.add(mote);
      this.dustMotes.push(mote);
    }
    this.lamps = [];
    for (let i = 0; i < 4; i += 1) {
      const fixture = new THREE.Group();
      const body = new THREE.Mesh(boxGeometry(1.35, 0.08, 0.36), material(0x272b31, 0.5, 0.3));
      body.position.y = 5.16;
      fixture.add(body);
      const bulb = new THREE.Mesh(boxGeometry(0.86, 0.035, 0.18), new THREE.MeshBasicMaterial({ color: 0xc3e6ee }));
      bulb.position.y = 5.1;
      fixture.add(bulb);
      const light = new THREE.PointLight(0xc3e6ee, 5.6, 30, 1.6);
      light.position.set(0, 4.95, 4 + i * 19);
      fixture.position.z = 4 + i * 19;
      this.scene.add(light);
      this.scene.add(fixture);
      this.lamps.push({ light, bulb, fixture, phase: i * 2.13, zOffset: 4 + i * 19 });
    }
    this.ambientFlash = new THREE.PointLight(0xa6e8ff, 0, 19, 1.3);
    this.scene.add(this.ambientFlash);
    this.playerFill = new THREE.PointLight(0xc7e4f2, 5.2, 12, 1.45);
    this.playerFill.userData.noShadow = true;
    this.scene.add(this.playerFill);
    this.playerRim = new THREE.PointLight(0xa6d7f0, 3.4, 9, 1.55);
    this.playerRim.userData.noShadow = true;
    this.scene.add(this.playerRim);
    this.monsterFill = new THREE.PointLight(0xb3cad8, 1.25, 9, 1.8);
    this.monsterFill.userData.noShadow = true;
    this.scene.add(this.monsterFill);
    this.monsterRim = new THREE.PointLight(0x91b6d2, 2.15, 8, 1.7);
    this.monsterRim.userData.noShadow = true;
    this.scene.add(this.monsterRim);
  }

  buildCorridor() {
    this.floorMat = material(0x393336, 0.28, 0.12);
    this.wallMat = material(0x4a3e3c, 0.9, 0.04);
    this.ceilingMat = material(0x514a48, 0.95, 0.01);
    this.trimMat = material(0x675e57, 0.58, 0.34);
    this.floorSeamMat = material(0x5c5551, 0.78, 0.12);
    this.bloodPanelMat = material(0x642e30, 0.78, 0.02, { emissive: 0x180507, emissiveIntensity: 0.16 });
    this.floorMat.bumpScale = 0.075;
    this.wallMat.bumpScale = 0.11;
    this.trimMat.bumpScale = 0.035;
    this.surfaceMaterials = {
      floor: this.floorMat, wall: this.wallMat, ceiling: this.ceilingMat,
      metal: this.trimMat, stone: material(0x77706a, 0.9, 0.02)
    };
    this.laneMat = new THREE.MeshBasicMaterial({ color: 0x8d4148, transparent: true, opacity: 0.3 });
    this.riftMat = new THREE.MeshBasicMaterial({ color: 0x8e3156, transparent: true, opacity: 0.52, side: THREE.DoubleSide });
    const wetFloor = new THREE.MeshPhysicalMaterial({
      color: 0x71818a,
      roughness: 0.12,
      metalness: 0.22,
      clearcoat: 0.9,
      clearcoatRoughness: 0.08,
      transparent: true,
      opacity: 0.34,
      side: THREE.DoubleSide
    });
    const doorFrameMat = material(0x514b46, 0.68, 0.28);
    const doorMat = material(0x282522, 0.82, 0.12);
    const doorGlassMat = new THREE.MeshStandardMaterial({
      color: 0x101b20,
      roughness: 0.2,
      metalness: 0.38,
      emissive: 0x101d23,
      emissiveIntensity: 0.24
    });
    const pipeMat = material(0x39383a, 0.38, 0.72);
    this.biomeStructures = [];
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
      const bloodPanel = new THREE.Mesh(boxGeometry(0.14, 2.1, 1.1), this.bloodPanelMat);
      bloodPanel.position.set(i % 2 ? -4.54 : 4.54, 3.1, 1.6);
      group.add(bloodPanel);
      const pipes = new THREE.Mesh(boxGeometry(0.16, 0.16, CONFIG.segmentLength - 1), this.trimMat);
      pipes.position.set(i % 2 ? 4.43 : -4.43, 4.9, 0);
      group.add(pipes);
      for (const [pipeX, radius] of [[-3.65, 0.09], [-3.28, 0.055], [3.7, 0.075]]) {
        const ceilingPipe = new THREE.Mesh(
          new THREE.CylinderGeometry(radius * 0.94, radius, CONFIG.segmentLength - 0.8, 12),
          pipeMat
        );
        ceilingPipe.rotation.x = Math.PI / 2;
        ceilingPipe.position.set(pipeX, 4.87 - Math.abs(pipeX) * 0.045, 0);
        group.add(ceilingPipe);
        for (const bracketZ of [-4.7, 0, 4.7]) {
          const bracket = new THREE.Mesh(boxGeometry(radius * 2.6, 0.04, 0.12), doorFrameMat);
          bracket.position.set(pipeX, ceilingPipe.position.y - radius - 0.035, bracketZ);
          group.add(bracket);
        }
      }
      const puddleLayout = [
        [Math.sin(i * 2.1) * 2.65, -3.8, 2.1, 0.8],
        [Math.cos(i * 1.7) * 2.4, 0.25, 1.45, 0.62],
        [Math.sin(i * 0.9 + 1) * 2.75, 4.05, 2.2, 0.72]
      ];
      for (const [x, z, width, depth] of puddleLayout) {
        const puddle = new THREE.Mesh(new THREE.CircleGeometry(1, 28), wetFloor);
        puddle.scale.set(width, depth, 1);
        puddle.rotation.x = -Math.PI / 2;
        puddle.position.set(x, -0.012, z);
        group.add(puddle);
      }
      const columnMaterial = this.trimMat;
      for (const x of [-4.47, 4.47]) {
        for (const z of [0]) {
          const pilaster = new THREE.Mesh(boxGeometry(0.3, 5.12, 0.62), columnMaterial);
          pilaster.position.set(x, 2.45, z);
          group.add(pilaster);
          const reveal = new THREE.Mesh(boxGeometry(0.42, 4.88, 0.1), this.wallMat);
          reveal.position.set(x - Math.sign(x) * 0.19, 2.4, z);
          group.add(reveal);
          const capital = new THREE.Mesh(boxGeometry(0.56, 0.24, 0.74), columnMaterial);
          capital.position.set(x, 4.94, z);
          group.add(capital);
          const plinth = new THREE.Mesh(boxGeometry(0.48, 0.22, 0.72), columnMaterial);
          plinth.position.set(x, 0.18, z);
          group.add(plinth);
        }
      }
      const drainBed = new THREE.Mesh(boxGeometry(0.5, 0.035, CONFIG.segmentLength - 0.25), material(0x161b1f, 0.2, 0.58));
      drainBed.position.set(0, -0.015, 0);
      group.add(drainBed);
      for (let grate = 0; grate < 13; grate += 1) {
        const bar = new THREE.Mesh(boxGeometry(0.42, 0.018, 0.045), this.trimMat);
        bar.position.set(0, 0.008, -5.3 + grate * 0.88);
        group.add(bar);
      }
      for (const side of [-1, 1]) {
        for (const z of [-4.5, -1.5, 1.5, 4.5]) {
          const floorSeam = new THREE.Mesh(boxGeometry(3.55, 0.012, 0.025), this.floorSeamMat);
          floorSeam.position.set(side * 2.45, -0.018, z);
          group.add(floorSeam);
        }
      }
      const crossBeam = new THREE.Mesh(boxGeometry(CONFIG.corridorWidth, 0.24, 0.3), this.ceilingMat);
      crossBeam.position.set(0, 4.95, i % 2 ? -5.8 : 5.8);
      group.add(crossBeam);
      const drip = new THREE.Mesh(boxGeometry(0.045, 1.25, 0.045), this.trimMat);
      drip.position.set(i % 2 ? -3.1 : 3.2, 4.15, i % 2 ? 2 : -2);
      group.add(drip);
      const archMetal = material(0x51474a, 0.52, 0.56);
      for (const archZ of [-4, 0, 4]) {
        for (const side of [-1, 1]) {
          const reveal = new THREE.Mesh(boxGeometry(0.13, 4.55, 0.18), archMetal);
          reveal.position.set(side * 4.18, 2.3, archZ);
          group.add(reveal);
        }
        tube(group, [
          [-4.2, 0.12, archZ - 0.08],
          [-4.2, 3.72, archZ - 0.08],
          [-3.84, 4.33, archZ - 0.08],
          [-3.1, 4.68, archZ - 0.08],
          [0, 4.78, archZ - 0.08],
          [3.1, 4.68, archZ - 0.08],
          [3.84, 4.33, archZ - 0.08],
          [4.2, 3.72, archZ - 0.08],
          [4.2, 0.12, archZ - 0.08]
        ], 0.075, archMetal, 28);
      }
      const ventFrame = new THREE.Mesh(boxGeometry(0.15, 0.92, 1.48), archMetal);
      ventFrame.position.set(i % 2 ? -4.43 : 4.43, 3.42, -3.1);
      group.add(ventFrame);
      for (let slat = 0; slat < 7; slat += 1) {
        const grille = new THREE.Mesh(boxGeometry(0.12, 0.045, 1.32), this.trimMat);
        grille.position.set(i % 2 ? -4.33 : 4.33, 3.04 + slat * 0.12, -3.1);
        group.add(grille);
      }
      const exitHousing = new THREE.Mesh(boxGeometry(0.13, 0.38, 0.9), archMetal);
      exitHousing.position.set(i % 2 ? 4.39 : -4.39, 4.15, 2.4);
      group.add(exitHousing);
      const exitFace = new THREE.Mesh(boxGeometry(0.045, 0.25, 0.7), new THREE.MeshBasicMaterial({ color: i % 3 ? 0x9f302f : 0x8bc98f }));
      exitFace.position.set(i % 2 ? 4.31 : -4.31, 4.15, 2.4);
      group.add(exitFace);
      const cable = material(0x191b1d, 0.46, 0.42);
      tube(group, [
        [-4.3, 4.91, -5.8],
        [-3.6, 4.72, -3.7],
        [-3.3, 4.86, -1.2],
        [-2.7, 4.65, 1.1],
        [-3.1, 4.9, 5.6]
      ], 0.022, cable, 24);
      const outlet = new THREE.Mesh(boxGeometry(0.18, 0.26, 0.08), archMetal);
      outlet.position.set(i % 2 ? 4.27 : -4.27, 2.55, 0.4);
      group.add(outlet);
      for (const z of [-0.08, 0.08]) {
        const socket = new THREE.Mesh(new THREE.SphereGeometry(0.025, 6, 5), material(0xa89b80, 0.3, 0.6));
        socket.position.set(i % 2 ? 4.21 : -4.21, 2.55, 0.4 + z);
        group.add(socket);
      }
      const doorSide = i % 2 ? -1 : 1;
      const doorZ = i % 2 ? 1.85 : -1.85;
      const doorSurfaceX = doorSide * 4.565;
      const doorCenterX = doorSide * 4.48;
      const doorPanel = new THREE.Mesh(boxGeometry(0.055, 2.45, 1.42), doorMat);
      doorPanel.position.set(doorSurfaceX, 1.28, doorZ);
      group.add(doorPanel);
      for (const sideZ of [-0.79, 0.79]) {
        const jamb = new THREE.Mesh(boxGeometry(0.15, 2.78, 0.15), doorFrameMat);
        jamb.position.set(doorCenterX, 1.39, doorZ + sideZ);
        group.add(jamb);
      }
      const doorHeader = new THREE.Mesh(boxGeometry(0.16, 0.16, 1.72), doorFrameMat);
      doorHeader.position.set(doorCenterX, 2.79, doorZ);
      group.add(doorHeader);
      const doorWindow = new THREE.Mesh(boxGeometry(0.035, 0.66, 0.4), doorGlassMat);
      doorWindow.position.set(doorSide * 4.525, 1.85, doorZ - 0.13);
      group.add(doorWindow);
      const kickPlate = new THREE.Mesh(boxGeometry(0.035, 0.28, 1.12), material(0x45413c, 0.42, 0.72));
      kickPlate.position.set(doorSide * 4.525, 0.34, doorZ);
      group.add(kickPlate);
      const handle = new THREE.Mesh(new THREE.SphereGeometry(0.045, 10, 8), material(0xb39465, 0.26, 0.82));
      handle.position.set(doorSide * 4.41, 1.12, doorZ - 0.43);
      group.add(handle);
      const realmParts = [];
      for (let biome = 0; biome < CONFIG.biomes.length; biome += 1) {
        const realm = new THREE.Group();
        realm.visible = biome === 0;
        if (biome === 0) {
          const tile = material(0xb9b8ad, 0.74, 0.02);
          const butcherIron = material(0x514139, 0.4, 0.72);
          const blood = new THREE.MeshBasicMaterial({ color: 0x5c1218, transparent: true, opacity: 0.67, side: THREE.DoubleSide });
          for (const side of [-1, 1]) {
            for (let panel = 0; panel < 4; panel += 1) {
              const tilePanel = new THREE.Mesh(boxGeometry(0.045, 2.8, 2.72), tile);
              tilePanel.position.set(side * 4.48, 2.55, -4.1 + panel * 2.75);
              realm.add(tilePanel);
              const stain = new THREE.Mesh(new THREE.PlaneGeometry(0.9 + panel % 2 * 0.45, 1.15), blood);
              stain.position.set(side * 4.445, 2.12, -3.4 + panel * 2.65);
              stain.rotation.y = side * Math.PI / 2;
              realm.add(stain);
            }
            const barrel = new THREE.Mesh(new THREE.CylinderGeometry(0.34, 0.4, 0.9, 14), butcherIron);
            barrel.position.set(side * 3.65, 0.47, (i % 2 ? -2.5 : 2.5));
            realm.add(barrel);
            const rim = new THREE.Mesh(new THREE.TorusGeometry(0.36, 0.035, 6, 16), this.trimMat);
            rim.position.copy(barrel.position);
            rim.position.y += 0.4;
            rim.rotation.x = Math.PI / 2;
            realm.add(rim);
          }
          for (let hook = 0; hook < 3; hook += 1) {
            const x = -2.3 + hook * 2.3;
            link(realm, [x, 5.12, -2.7], [x, 3.68, -2.7], 0.027, butcherIron, 7);
            tube(realm, [[x, 3.7, -2.7], [x + 0.12, 3.48, -2.7], [x + 0.28, 3.5, -2.7]], 0.045, butcherIron, 10);
            for (const side of [-1, 1]) {
              const chain = new THREE.Mesh(new THREE.TorusGeometry(0.045, 0.012, 5, 8), butcherIron);
              chain.position.set(x + side * 0.025, 4.55 - hook * 0.08, -2.7);
              chain.rotation.x = Math.PI / 2;
              realm.add(chain);
            }
          }
        } else if (biome === 1) {
          const wood = material(0x624837, 0.82, 0.04);
          const porcelain = material(0xb9a797, 0.24, 0.08);
          for (const side of [-1, 1]) {
            const wainscot = new THREE.Mesh(boxGeometry(0.12, 1.22, 10.2), wood);
            wainscot.position.set(side * 4.44, 0.67, 0);
            realm.add(wainscot);
            for (let inset = 0; inset < 5; inset += 1) {
              const panel = new THREE.Mesh(boxGeometry(0.045, 0.84, 1.65), material(0x402c28, 0.74, 0.04));
              panel.position.set(side * 4.35, 0.7, -4.2 + inset * 2.1);
              realm.add(panel);
            }
            for (const y of [0.85, 2.45, 4.05]) {
              const shelf = new THREE.Mesh(boxGeometry(0.62, 0.1, 2.4), wood);
              shelf.position.set(side * 3.82, y, 0);
              realm.add(shelf);
              const post = new THREE.Mesh(boxGeometry(0.08, 1.55, 0.08), wood);
              post.position.set(side * 3.82, y + 0.78, -1.1);
              realm.add(post);
              const doll = new THREE.Group();
              ellipsoid(doll, [0, 0.38, 0], [0.16, 0.22, 0.13], porcelain, 12);
              ellipsoid(doll, [0, 0.69, 0], [0.14, 0.16, 0.12], porcelain, 12);
              for (const dx of [-0.05, 0.05]) ellipsoid(doll, [dx, 0.7, 0.1], [0.025, 0.025, 0.018], new THREE.MeshBasicMaterial({ color: 0x170b0d }), 8);
              link(doll, [-0.09, 0.24, 0], [-0.14, -0.05, 0.02], 0.045, porcelain, 6);
              link(doll, [0.09, 0.24, 0], [0.14, -0.05, 0.02], 0.045, porcelain, 6);
              doll.position.set(side * 3.82, y + 0.08, (i % 3 - 1) * 0.48);
              realm.add(doll);
            }
          }
          const marionetteWire = material(0x777071, 0.36, 0.76);
          for (let string = 0; string < 4; string += 1) {
            link(realm, [-2.7 + string * 1.8, 5.1, -3.2], [-2.7 + string * 1.8, 3.1, -3.2], 0.012, marionetteWire, 5);
          }
          const glass = new THREE.MeshPhysicalMaterial({ color: 0x81919a, metalness: 0.28, roughness: 0.12, transparent: true, opacity: 0.23, transmission: 0.22, thickness: 0.08 });
          for (const side of [-1, 1]) {
            const caseGlass = new THREE.Mesh(boxGeometry(0.06, 1.95, 1.55), glass);
            caseGlass.position.set(side * 4.15, 2.8, 2.5);
            realm.add(caseGlass);
            for (const z of [1.72, 3.28]) {
              const trim = new THREE.Mesh(boxGeometry(0.15, 2.12, 0.1), wood);
              trim.position.set(side * 4.18, 2.8, z);
              realm.add(trim);
            }
          }
        } else if (biome === 2) {
          const mirror = new THREE.MeshStandardMaterial({ color: 0x88afbe, metalness: 0.92, roughness: 0.11, envMapIntensity: 1.5 });
          const frameMaterial = material(0x354854, 0.3, 0.82);
          const fracture = material(0x9bb7c1, 0.2, 0.76, { emissive: 0x182b35, emissiveIntensity: 0.22 });
          for (const side of [-1, 1]) {
            for (const z of [-3.6, 0, 3.6]) {
              const panel = new THREE.Mesh(boxGeometry(0.08, 4.15, 2.95), mirror);
              panel.position.set(side * 4.48, 2.62, z);
              realm.add(panel);
              tube(realm, [[side * 4.42, 4.35, z - 0.82], [side * 4.42, 3.72, z - 0.23], [side * 4.42, 3.58, z + 0.06], [side * 4.42, 2.78, z + 0.32]], 0.014, fracture, 16);
              tube(realm, [[side * 4.42, 3.72, z - 0.23], [side * 4.42, 3.36, z - 0.78]], 0.01, fracture, 10);
              tube(realm, [[side * 4.42, 3.58, z + 0.06], [side * 4.42, 3.85, z + 0.74]], 0.01, fracture, 10);
              for (const y of [0.52, 4.69]) {
                const rail = new THREE.Mesh(boxGeometry(0.16, 0.11, 3.05), frameMaterial);
                rail.position.set(side * 4.42, y, z);
                realm.add(rail);
              }
              const mirrorSeam = new THREE.Mesh(boxGeometry(0.12, 4.18, 0.055), frameMaterial);
              mirrorSeam.position.set(side * 4.4, 2.6, z);
              realm.add(mirrorSeam);
            }
          }
          const reflectiveTile = new THREE.MeshStandardMaterial({ color: 0x365466, metalness: 0.78, roughness: 0.17, transparent: true, opacity: 0.48 });
          const floorReflection = new THREE.Mesh(boxGeometry(7.7, 0.016, 10.8), reflectiveTile);
          floorReflection.position.y = -0.005;
          realm.add(floorReflection);
        } else if (biome === 3) {
          const steel = material(0x66716f, 0.3, 0.74);
          const labels = material(0xbbb7a9, 0.48, 0.22);
          for (const side of [-1, 1]) {
            for (let tier = 0; tier < 3; tier += 1) {
              const drawer = new THREE.Mesh(boxGeometry(0.68, 0.83, 2.25), steel);
              drawer.position.set(side * 4.31, 0.65 + tier * 1.52, 0.1);
              realm.add(drawer);
              const drawerFace = new THREE.Mesh(boxGeometry(0.055, 0.72, 2.05), material(0x3a4947, 0.42, 0.68));
              drawerFace.position.set(side * 3.94, 0.65 + tier * 1.52, 0.1);
              realm.add(drawerFace);
              const handle = new THREE.Mesh(new THREE.TorusGeometry(0.09, 0.022, 5, 12), steel);
              handle.position.set(side * 3.89, 0.68 + tier * 1.52, 0.13);
              handle.rotation.y = Math.PI / 2;
              realm.add(handle);
              const tag = new THREE.Mesh(boxGeometry(0.025, 0.14, 0.28), labels);
              tag.position.set(side * 3.89, 0.44 + tier * 1.52, 0.5);
              realm.add(tag);
            }
          }
          const drain = new THREE.Mesh(new THREE.TorusGeometry(0.48, 0.035, 6, 20), steel);
          drain.position.set(0, 0.02, 0.6);
          drain.rotation.x = Math.PI / 2;
          realm.add(drain);
        } else if (biome === 4) {
          const stone = material(0x473337, 0.91, 0.03);
          const stainedGlass = new THREE.MeshStandardMaterial({ color: 0x8e343e, emissive: 0x4c0c18, emissiveIntensity: 0.8, roughness: 0.3, metalness: 0.12 });
          for (const side of [-1, 1]) {
            const column = new THREE.Mesh(new THREE.CylinderGeometry(0.2, 0.31, 4.7, 7), stone);
            column.position.set(side * 3.7, 2.32, 0);
            realm.add(column);
            for (let rib = 0; rib < 2; rib += 1) {
              tube(realm, [
                [side * 4.25, 0.14, -3.6 + rib * 7.2],
                [side * 4.25, 3.1, -3.6 + rib * 7.2],
                [side * 2.4, 4.55, -3.6 + rib * 7.2],
                [0, 4.95, -3.6 + rib * 7.2]
              ], 0.12, stone, 18);
              tube(realm, [
                [side * 4.25, 0.14, -3.6 + rib * 7.2],
                [side * 4.25, 3.1, -3.6 + rib * 7.2],
                [side * 2.4, 4.55, -3.6 + rib * 7.2],
                [0, 4.95, -3.6 + rib * 7.2]
              ], 0.036, this.trimMat, 18);
            }
            const window = new THREE.Mesh(new THREE.OctahedronGeometry(0.72, 0), stainedGlass);
            window.position.set(side * 4.53, 3.1, (i % 2 ? -2.6 : 2.6));
            window.scale.set(0.12, 1.4, 1);
            realm.add(window);
          }
          const altar = new THREE.Mesh(boxGeometry(1.1, 0.46, 0.8), stone);
          altar.position.set(0, 0.25, 3.1);
          realm.add(altar);
          const charredWood = material(0x211c1a, 0.92, 0.015);
          for (const side of [-1, 1]) {
            for (let pew = 0; pew < 3; pew += 1) {
              const benchZ = -2.7 + pew * 2.05;
              const seat = new THREE.Mesh(boxGeometry(1.5, 0.13, 0.42), charredWood);
              seat.position.set(side * 2.25, 0.63, benchZ);
              seat.rotation.y = side * 0.08;
              realm.add(seat);
              for (const x of [side * 1.62, side * 2.88]) {
                const foot = new THREE.Mesh(new THREE.CylinderGeometry(0.045, 0.07, 0.58, 7), stone);
                foot.position.set(x, 0.34, benchZ);
                realm.add(foot);
              }
              const back = new THREE.Mesh(boxGeometry(1.46, 0.63, 0.1), charredWood);
              back.position.set(side * 2.25, 1.02, benchZ - 0.18);
              back.rotation.x = -0.08;
              realm.add(back);
            }
          }
          const candleMaterial = new THREE.MeshBasicMaterial({ color: 0xff9a62, emissive: 0xff4116 });
          for (const x of [-0.36, 0.36]) {
            const candle = new THREE.Mesh(new THREE.CylinderGeometry(0.045, 0.055, 0.32, 7), material(0xd0c1a8, 0.66));
            candle.position.set(x, 0.62, 3.1);
            realm.add(candle);
            ellipsoid(realm, [x, 0.83, 3.1], [0.04, 0.1, 0.04], candleMaterial, 8);
          }
        } else if (biome === 5) {
          const tankMetal = material(0x47535d, 0.28, 0.8);
          const glass = new THREE.MeshStandardMaterial({ color: 0x62a5bb, metalness: 0.55, roughness: 0.14, transparent: true, opacity: 0.28, side: THREE.DoubleSide });
          const specimen = material(0x668d8c, 0.42, 0.12, { emissive: 0x12363d, emissiveIntensity: 0.8 });
          for (const side of [-1, 1]) {
            const tank = new THREE.Group();
            const cylinder = new THREE.Mesh(new THREE.CylinderGeometry(0.52, 0.58, 2.8, 16, 1, true), glass);
            cylinder.position.y = 2.15;
            tank.add(cylinder);
            for (const y of [0.72, 3.57]) {
              const rim = new THREE.Mesh(new THREE.TorusGeometry(0.55, 0.065, 6, 20), tankMetal);
              rim.position.y = y;
              rim.rotation.x = Math.PI / 2;
              tank.add(rim);
            }
            const fluid = ellipsoid(tank, [0, 1.82, 0], [0.3, 0.78, 0.24], specimen, 14);
            fluid.rotation.z = 0.24;
            link(tank, [-0.08, 2.25, 0], [0.12, 1.75, 0.04], 0.055, specimen, 7);
            tank.position.set(side * 3.55, 0, (i % 2 ? -2.2 : 2.2));
            realm.add(tank);
            for (const offset of [-0.62, 0.62]) {
              link(realm, [side * 4.2 + offset, 0.18, -5.3], [side * 4.2 + offset, 4.9, -5.3], 0.055, tankMetal, 8);
              for (let valve = 0; valve < 3; valve += 1) {
                const wheel = new THREE.Mesh(new THREE.TorusGeometry(0.11, 0.025, 5, 12), this.trimMat);
                wheel.position.set(side * 4.2 + offset, 1.1 + valve * 1.4, -5.25);
                wheel.rotation.y = Math.PI / 2;
                realm.add(wheel);
              }
            }
          }
          const warningStrip = new THREE.Mesh(boxGeometry(0.035, 4.5, 0.18), new THREE.MeshBasicMaterial({ color: 0x28b8cf, emissive: 0x12687f }));
          warningStrip.position.set(0, 2.35, -5.8);
          realm.add(warningStrip);
          const bubbleMaterial = new THREE.MeshBasicMaterial({ color: 0x9ceeff, transparent: true, opacity: 0.6 });
          for (const side of [-1, 1]) {
            for (let bubble = 0; bubble < 8; bubble += 1) {
              const mote = new THREE.Mesh(new THREE.SphereGeometry(0.035 + (bubble % 3) * 0.012, 8, 6), bubbleMaterial);
              mote.position.set(side * (3.45 + Math.sin(bubble * 1.7) * 0.19), 1.05 + (bubble % 4) * 0.5, -2.6 + (bubble % 4) * 1.55);
              realm.add(mote);
            }
          }
        }
        group.add(realm);
        realmParts.push(realm);
      }
      this.biomeStructures.push(realmParts);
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
    this.playerRig = new THREE.Group();
    this.playerArms = [];
    this.playerLegs = [];
    const coat = material(0x1b2b3e, 0.78, 0.04);
    coat.bumpScale = 0.065;
    const burgundy = material(0x54232e, 0.76, 0.03);
    burgundy.bumpScale = 0.045;
    const skin = material(0x9b766c, 0.8, 0);
    const hair = material(0x17171b, 0.93, 0.01);
    const leather = material(0x28201e, 0.68, 0.12);
    const brass = material(0x9b7952, 0.34, 0.68);
    const stitch = material(0xb24b51, 0.62, 0.08);
    const eyeWhite = material(0xc9c5b9, 0.38, 0.02);
    const pupil = new THREE.MeshBasicMaterial({ color: 0x171316 });
    const lens = new THREE.MeshStandardMaterial({ color: 0xd8f3ff, emissive: 0x9bdfff, emissiveIntensity: 1.3, metalness: 0.7, roughness: 0.16 });
    const torso = new THREE.Mesh(new THREE.LatheGeometry([
      new THREE.Vector2(0.2, 0),
      new THREE.Vector2(0.25, 0.11),
      new THREE.Vector2(0.29, 0.34),
      new THREE.Vector2(0.34, 0.62),
      new THREE.Vector2(0.4, 0.82),
      new THREE.Vector2(0.34, 0.98),
      new THREE.Vector2(0.2, 1.08)
    ], 32), coat);
    torso.castShadow = true;
    torso.receiveShadow = true;
    torso.position.y = 0.55;
    this.playerBody.add(torso);
    const femaleCoat = new THREE.Mesh(new THREE.LatheGeometry([
      new THREE.Vector2(0.23, 0),
      new THREE.Vector2(0.29, 0.12),
      new THREE.Vector2(0.32, 0.55),
      new THREE.Vector2(0.39, 0.91),
      new THREE.Vector2(0.47, 1.1),
      new THREE.Vector2(0.42, 1.18),
      new THREE.Vector2(0.23, 1.25)
    ], 32), burgundy);
    femaleCoat.position.set(0, 0.43, 0);
    femaleCoat.visible = false;
    femaleCoat.castShadow = femaleCoat.receiveShadow = true;
    this.playerBody.add(femaleCoat);
    const shoulderMantle = new THREE.Mesh(new THREE.SphereGeometry(1, 16, 10), leather);
    shoulderMantle.scale.set(0.41, 0.13, 0.3);
    shoulderMantle.position.set(0, 1.49, -0.02);
    this.playerBody.add(shoulderMantle);
    const lapel = material(0x35485d, 0.69, 0.08);
    const lapelLeft = new THREE.Mesh(new THREE.ShapeGeometry(new THREE.Shape([
      new THREE.Vector2(-0.18, 0.34), new THREE.Vector2(-0.02, 0.4),
      new THREE.Vector2(0.08, 0.12), new THREE.Vector2(0.02, -0.05)
    ])), lapel);
    lapelLeft.position.set(-0.18, 1.43, 0.255);
    lapelLeft.rotation.x = 0;
    this.playerBody.add(lapelLeft);
    const lapelRight = lapelLeft.clone();
    lapelRight.position.x = 0.15;
    lapelRight.scale.x = -1;
    this.playerBody.add(lapelRight);
    const backpack = new THREE.Mesh(new THREE.BoxGeometry(0.48, 0.66, 0.24, 2, 2, 1), leather);
    backpack.position.set(0, 1.18, -0.3);
    this.playerBody.add(backpack);
    for (const side of [-1, 1]) {
      const strap = new THREE.Mesh(boxGeometry(0.075, 0.72, 0.04), leather);
      strap.position.set(side * 0.22, 1.23, -0.143);
      strap.rotation.z = side * -0.16;
      this.playerBody.add(strap);
      const clasp = new THREE.Mesh(boxGeometry(0.11, 0.13, 0.035), brass);
      clasp.position.set(side * 0.21, 0.97, 0.205);
      this.playerBody.add(clasp);
      const pouch = new THREE.Mesh(boxGeometry(0.2, 0.24, 0.14), leather);
      pouch.position.set(side * 0.3, 0.8, 0.13);
      this.playerBody.add(pouch);
      const shoulderTab = new THREE.Mesh(boxGeometry(0.14, 0.11, 0.04), brass);
      shoulderTab.position.set(side * 0.32, 1.49, 0.16);
      shoulderTab.rotation.z = side * 0.08;
      this.playerBody.add(shoulderTab);
      const pocketFlap = new THREE.Mesh(boxGeometry(0.22, 0.075, 0.025), coat);
      pocketFlap.position.set(side * 0.17, 1.15, 0.255);
      this.playerBody.add(pocketFlap);
      const pocketButton = new THREE.Mesh(new THREE.SphereGeometry(0.025, 8, 6), brass);
      pocketButton.position.set(side * 0.17, 1.12, 0.28);
      this.playerBody.add(pocketButton);
      for (let fold = 0; fold < 3; fold += 1) {
        tube(this.playerBody, [
          [side * (0.12 + fold * 0.08), 0.82 + fold * 0.15, 0.24],
          [side * (0.04 + fold * 0.1), 0.9 + fold * 0.15, 0.26],
          [side * (0.12 + fold * 0.08), 0.96 + fold * 0.15, 0.23]
        ], 0.012, stitch, 8);
      }
    }
    const zipper = material(0xa6a7a4, 0.27, 0.82);
    tube(this.playerBody, [[0, 1.51, 0.25], [0.015, 1.18, 0.29], [0, 0.91, 0.3], [0.01, 0.68, 0.25]], 0.018, zipper, 18);
    const pull = new THREE.Mesh(boxGeometry(0.045, 0.11, 0.035), brass);
    pull.position.set(0.025, 1.16, 0.3);
    this.playerBody.add(pull);
    for (const side of [-1, 1]) {
      const lapelEdge = tube(this.playerBody, [
        [side * 0.18, 1.75, 0.16],
        [side * 0.1, 1.48, 0.275],
        [side * 0.22, 1.22, 0.285],
        [side * 0.18, 1.04, 0.265]
      ], 0.012, zipper, 18);
      lapelEdge.material = zipper;
      const shoulderSeam = tube(this.playerBody, [
        [side * 0.03, 1.57, 0.16],
        [side * 0.19, 1.59, 0.16],
        [side * 0.38, 1.48, 0.1]
      ], 0.012, leather, 12);
      shoulderSeam.material = leather;
    }
    const belt = new THREE.Mesh(boxGeometry(0.66, 0.09, 0.47), leather);
    belt.position.set(0, 0.64, 0.01);
    this.playerBody.add(belt);
    const buckle = new THREE.Mesh(boxGeometry(0.12, 0.12, 0.04), brass);
    buckle.position.set(0, 0.64, 0.26);
    this.playerBody.add(buckle);
    const femaleBelt = new THREE.Mesh(boxGeometry(0.7, 0.075, 0.48), leather);
    femaleBelt.position.set(0, 0.88, 0.025);
    femaleBelt.visible = false;
    this.playerBody.add(femaleBelt);
    const femaleBuckle = new THREE.Mesh(boxGeometry(0.13, 0.12, 0.045), brass);
    femaleBuckle.position.set(0, 0.88, 0.27);
    femaleBuckle.visible = false;
    this.playerBody.add(femaleBuckle);
    this.femaleCoatDetails = new THREE.Group();
    for (let buttonIndex = 0; buttonIndex < 7; buttonIndex += 1) {
      const y = 1.49 - buttonIndex * 0.135;
      const button = new THREE.Mesh(new THREE.SphereGeometry(0.035, 10, 8), brass);
      button.position.set(0.06, y, 0.3);
      this.femaleCoatDetails.add(button);
      const stitchLine = tube(this.femaleCoatDetails, [
        [-0.1, y + 0.04, 0.275], [0, y, 0.31], [0.1, y - 0.04, 0.275]
      ], 0.009, leather, 6);
      stitchLine.material = leather;
    }
    for (const side of [-1, 1]) {
      tube(this.femaleCoatDetails, [
        [side * 0.25, 1.54, 0.245], [side * 0.31, 1.05, 0.28], [side * 0.42, 0.55, 0.17]
      ], 0.012, stitch, 18);
      for (let seam = 0; seam < 4; seam += 1) {
        const seamButton = new THREE.Mesh(new THREE.SphereGeometry(0.028, 8, 6), brass);
        seamButton.position.set(side * 0.21, 0.75 + seam * 0.17, 0.25);
        this.femaleCoatDetails.add(seamButton);
      }
    }
    this.playerBody.add(this.femaleCoatDetails);
    this.femaleBelt = femaleBelt;
    this.femaleBuckle = femaleBuckle;
    this.femaleCoatMesh = femaleCoat;
    this.playerBaseTorso = torso;

    this.playerHead = new THREE.Group();
    this.playerHead.position.set(0, 1.76, 0.03);
    const face = ellipsoid(this.playerHead, [0, 0.015, 0.015], [0.225, 0.29, 0.205], skin, 28);
    face.rotation.x = -0.08;
    const jaw = ellipsoid(this.playerHead, [0, -0.19, 0.06], [0.155, 0.105, 0.15], skin, 24);
    const cheek = material(0x926b65, 0.87, 0);
    for (const side of [-1, 1]) {
      const cheekbone = ellipsoid(this.playerHead, [side * 0.145, -0.065, 0.145], [0.078, 0.061, 0.068], cheek, 20);
      cheekbone.rotation.z = side * 0.18;
      ellipsoid(this.playerHead, [side * 0.112, -0.204, 0.193], [0.012, 0.009, 0.012], stitch, 10);
      tube(this.playerHead, [
        [side * 0.045, -0.112, 0.205],
        [side * 0.09, -0.128, 0.205],
        [side * 0.14, -0.108, 0.186]
      ], 0.008, cheek, 10);
    }
    const nose = new THREE.Mesh(new THREE.ConeGeometry(0.065, 0.16, 5), skin);
    nose.position.set(0, -0.015, 0.213);
    nose.rotation.x = Math.PI / 2;
    this.playerHead.add(nose);
    for (const side of [-1, 1]) {
      const eyeSocket = ellipsoid(this.playerHead, [side * 0.092, 0.048, 0.187], [0.074, 0.052, 0.025], leather, 12);
      eyeSocket.rotation.z = side * -0.12;
      const eye = ellipsoid(this.playerHead, [side * 0.092, 0.044, 0.207], [0.052, 0.035, 0.022], eyeWhite, 12);
      eye.rotation.z = side * -0.12;
      ellipsoid(this.playerHead, [side * 0.089, 0.044, 0.228], [0.027, 0.029, 0.012], material(0x5c382c, 0.34, 0.08), 24);
      ellipsoid(this.playerHead, [side * 0.089, 0.044, 0.239], [0.014, 0.022, 0.008], pupil, 24);
      const glintMaterial = new THREE.MeshBasicMaterial({ color: 0xffffff });
      ellipsoid(this.playerHead, [side * 0.08, 0.057, 0.248], [0.009, 0.009, 0.006], glintMaterial, 10);
      ellipsoid(this.playerHead, [side * 0.099, 0.035, 0.247], [0.0045, 0.0045, 0.004], glintMaterial, 8);
      tube(this.playerHead, [
        [side * 0.035, 0.108, 0.196],
        [side * 0.095, 0.132, 0.19],
        [side * 0.16, 0.105, 0.17]
      ], 0.022, hair, 8);
      tube(this.playerHead, [
        [side * 0.045, 0.092, 0.216],
        [side * 0.095, 0.11, 0.214],
        [side * 0.145, 0.085, 0.196]
      ], 0.009, leather, 10);
      for (let lash = 0; lash < 3; lash += 1) {
        const x = side * (0.06 + lash * 0.025);
        taperedTube(this.playerHead, [
          [x, 0.055, 0.22],
          [x + side * 0.012, 0.075, 0.22],
          [x + side * 0.025, 0.091, 0.209]
        ], [0.009, 0.006, 0.001], hair, 6, 5);
      }
      tube(this.playerHead, [
        [side * 0.16, 0.12, 0.18],
        [side * 0.09, 0.145, 0.2],
        [side * 0.035, 0.11, 0.2]
      ], 0.018, hair, 8);
      ellipsoid(this.playerHead, [side * 0.22, -0.015, 0.01], [0.055, 0.095, 0.07], skin, 10);
      ellipsoid(this.playerHead, [side * 0.224, -0.018, 0.065], [0.026, 0.06, 0.025], leather, 12);
      ellipsoid(this.playerHead, [side * 0.22, -0.018, 0.084], [0.012, 0.034, 0.012], skin, 10);
    }
    taperedTube(this.playerHead, [[0, 0.09, 0.204], [0, 0.015, 0.238], [0, -0.075, 0.205]], [0.033, 0.045, 0.012], skin, 14);
    ellipsoid(this.playerHead, [-0.032, -0.085, 0.214], [0.018, 0.012, 0.012], leather, 10);
    ellipsoid(this.playerHead, [0.032, -0.085, 0.214], [0.018, 0.012, 0.012], leather, 10);
    taperedTube(this.playerHead, [[-0.09, -0.13, 0.184], [0, -0.16, 0.205], [0.09, -0.13, 0.184]], [0.018, 0.014, 0.018], stitch, 12);
    taperedTube(this.playerHead, [[-0.07, -0.155, 0.203], [0, -0.174, 0.207], [0.07, -0.155, 0.203]], [0.008, 0.006, 0.008], leather, 10);
    this.playerBody.add(this.playerHead);

    this.playerHair = new THREE.Group();
    const hairCap = new THREE.Mesh(new THREE.SphereGeometry(0.235, 16, 10, 0, Math.PI * 2, 0, Math.PI * 0.56), hair);
    hairCap.position.set(0, 1.84, 0.015);
    this.playerHair.add(hairCap);
    for (let lock = -2; lock <= 2; lock += 1) {
      const fringe = new THREE.Mesh(new THREE.ConeGeometry(0.074, 0.24 + Math.abs(lock) * 0.025, 5), hair);
      fringe.position.set(lock * 0.075, 1.69 + Math.abs(lock) * 0.015, 0.18);
      fringe.rotation.x = 0.35;
      fringe.rotation.z = lock * 0.08;
      this.playerHair.add(fringe);
    }
    const rearHair = new THREE.Mesh(new THREE.CapsuleGeometry(0.12, 0.34, 4, 8), hair);
    rearHair.position.set(0, 1.55, -0.13);
    this.playerHair.add(rearHair);
    const maleHairShades = [hair, material(0x202126, 0.8, 0.06), material(0x292a30, 0.74, 0.08)];
    for (let strand = 0; strand < 27; strand += 1) {
      const angle = strand * 2.399963;
      const ring = strand < 13 ? 0 : strand < 22 ? 1 : 2;
      const radial = ring === 0 ? 0.17 : ring === 1 ? 0.14 : 0.1;
      const x = Math.cos(angle) * radial;
      const z = Math.sin(angle) * radial * 0.76;
      const lift = ring === 0 ? 1.68 : ring === 1 ? 1.8 : 1.92;
      const flow = (strand % 5 - 2) * 0.026;
      taperedTube(this.playerHair, [
        [x * 0.35, lift + 0.08, z - 0.02],
        [x + flow, lift + 0.11, z + 0.015],
        [x * 1.24 - flow, lift + 0.015, z + 0.11],
        [x * 1.4 + flow, lift - 0.1 - (strand % 3) * 0.025, z + 0.16]
      ], [0.025 + strand % 3 * 0.002, 0.061, 0.044, 0.002], maleHairShades[strand % maleHairShades.length], 14, 7);
    }
    this.playerBody.add(this.playerHair);
    this.playerLongHair = new THREE.Group();
    this.hairStrands = [];
    const femaleHairCap = new THREE.Mesh(new THREE.SphereGeometry(1, 20, 14), hair);
    femaleHairCap.scale.set(0.24, 0.16, 0.23);
    femaleHairCap.position.set(0, 1.98, 0);
    this.playerLongHair.add(femaleHairCap);
    const femaleHairCurtain = new THREE.Mesh(new THREE.CapsuleGeometry(0.19, 0.43, 6, 12), hair);
    femaleHairCurtain.scale.set(1, 1, 0.72);
    femaleHairCurtain.position.set(0, 1.48, -0.15);
    this.playerLongHair.add(femaleHairCurtain);
    for (const side of [-1, 1]) {
      ellipsoid(this.playerLongHair, [side * 0.13, 1.77, -0.03], [0.13, 0.16, 0.16], hair, 14);
      taperedTube(this.playerLongHair, [
        [side * 0.13, 1.93, -0.08],
        [side * 0.22, 1.73, -0.16],
        [side * 0.19, 1.48, -0.2],
        [side * 0.23, 1.22, -0.18],
        [side * 0.17, 1.05, -0.13]
      ], [0.07, 0.13, 0.145, 0.115, 0.012], hair, 22, 9);
      tube(this.playerLongHair, [
        [side * 0.18, 1.78, -0.02],
        [side * 0.25, 1.56, 0.03],
        [side * 0.18, 1.34, 0.02],
        [side * 0.23, 1.13, -0.02],
        [side * 0.17, 0.98, 0.01]
      ], 0.072, hair, 22);
      tube(this.playerLongHair, [
        [side * 0.11, 1.91, 0.14],
        [side * 0.2, 1.78, 0.2],
        [side * 0.1, 1.64, 0.21],
        [side * 0.16, 1.52, 0.16]
      ], 0.065, material(0x342126, 0.78, 0.02), 18);
    }
    ellipsoid(this.playerLongHair, [0, 1.7, -0.14], [0.22, 0.25, 0.2], hair, 16);
    tube(this.playerLongHair, [[-0.1, 1.7, -0.23], [-0.08, 1.42, -0.24], [0, 1.18, -0.25], [0.08, 1.01, -0.22]], 0.1, hair, 20);
    for (let fringe = -2; fringe <= 2; fringe += 1) {
      const bang = new THREE.Mesh(new THREE.SphereGeometry(1, 12, 8), hair);
      bang.scale.set(0.09, 0.16, 0.11);
      bang.position.set(fringe * 0.075, 1.82 - Math.abs(fringe) * 0.018, 0.17);
      bang.rotation.z = fringe * 0.11;
      this.playerLongHair.add(bang);
    }
    const femaleHairShades = [hair, material(0x50342d, 0.82, 0.04), material(0x704638, 0.78, 0.02)];
    this.femaleHairShades = femaleHairShades.slice(1);
    for (let strand = 0; strand < 18; strand += 1) {
      const side = strand % 2 ? 1 : -1;
      const column = Math.floor(strand / 2);
      const x = side * (0.075 + column * 0.014);
      const z = -0.11 + (column % 3) * 0.085;
      const pivot = new THREE.Group();
      pivot.position.set(x, 1.82, z);
      const wave = side * (0.06 + column * 0.012);
      taperedTube(pivot, [
        [0, 0.05, 0],
        [wave, -0.17, 0.025],
        [-wave * 0.72, -0.37, -0.012],
        [wave * 0.9, -0.58, 0.035],
        [wave * 0.18, -0.81, 0.012]
      ], [0.025, 0.064, 0.071, 0.057, 0.006], femaleHairShades[strand % femaleHairShades.length], 18, 8);
      pivot.userData.phase = strand * 1.71;
      this.playerLongHair.add(pivot);
      this.hairStrands.push(pivot);
    }
    this.playerBody.add(this.playerLongHair);

    const neck = new THREE.Mesh(new THREE.CylinderGeometry(0.09, 0.11, 0.18, 10), skin);
    neck.position.set(0, 1.58, 0.02);
    this.playerBody.add(neck);

    for (const side of [-1, 1]) {
      const arm = new THREE.Group();
      arm.position.set(side * 0.34, 1.48, 0.025);
      const shoulder = ellipsoid(arm, [side * 0.045, -0.055, 0], [0.19, 0.2, 0.19], coat, 12);
      const upper = link(arm, [side * 0.05, -0.08, 0], [side * 0.2, -0.42, 0.07], 0.105, coat);
      const elbow = ellipsoid(arm, [side * 0.2, -0.42, 0.07], [0.105, 0.11, 0.105], leather, 10);
      link(arm, [side * 0.2, -0.42, 0.07], [side * 0.29, -0.73, 0.16], 0.082, coat);
      const cuff = new THREE.Mesh(new THREE.CylinderGeometry(0.095, 0.088, 0.13, 10), leather);
      cuff.position.set(side * 0.28, -0.69, 0.14);
      cuff.rotation.z = side * -0.28;
      arm.add(cuff);
      ellipsoid(arm, [side * 0.29, -0.81, 0.18], [0.09, 0.09, 0.12], leather, 10);
      const palmCenter = [side * 0.29, -0.81, 0.18];
      for (let finger = 0; finger < 4; finger += 1) {
        const spread = (finger - 1.5) * 0.042;
        const base = [palmCenter[0] + spread, -0.86, 0.225];
        const mid = [base[0] + spread * 0.25, -0.93 - (finger === 1 || finger === 2 ? 0.015 : 0), 0.255];
        const tip = [mid[0] + spread * 0.12, -0.985, 0.27];
        link(arm, base, mid, 0.027, leather, 8);
        ellipsoid(arm, mid, [0.03, 0.028, 0.03], skin, 10);
        link(arm, mid, tip, 0.023, leather, 8);
      }
      link(arm, [palmCenter[0] + side * 0.07, -0.83, 0.22], [palmCenter[0] + side * 0.13, -0.91, 0.29], 0.032, leather, 8);
      ellipsoid(arm, [palmCenter[0] + side * 0.13, -0.91, 0.29], [0.03, 0.03, 0.03], skin, 10);
      tube(arm, [[side * 0.06, -0.19, 0.16], [side * 0.13, -0.24, 0.16], [side * 0.2, -0.29, 0.15]], 0.012, stitch, 8);
      this.playerBody.add(arm);
      this.playerArms.push(arm);
      shoulder.castShadow = upper.castShadow = elbow.castShadow = true;

      const leg = new THREE.Group();
      leg.position.set(side * 0.18, 0.91, 0);
      const trouserMat = material(0x343b43, 0.89, 0.015);
      const thigh = link(leg, [0, -0.02, 0], [side * 0.015, -0.43, 0.035], 0.145, trouserMat, 12);
      const knee = ellipsoid(leg, [side * 0.015, -0.44, 0.035], [0.13, 0.12, 0.14], coat, 12);
      link(leg, [side * 0.015, -0.48, 0.035], [side * 0.025, -0.84, 0.11], 0.105, trouserMat, 12);
      const boot = new THREE.Mesh(new THREE.CapsuleGeometry(0.11, 0.27, 4, 8), leather);
      boot.position.set(side * 0.025, -0.84, 0.17);
      boot.rotation.x = Math.PI / 2;
      leg.add(boot);
      const sole = new THREE.Mesh(new THREE.SphereGeometry(1, 12, 8), material(0x111216, 0.72, 0.18));
      sole.scale.set(0.14, 0.035, 0.22);
      sole.position.set(side * 0.025, -0.91, 0.2);
      leg.add(sole);
      for (let lace = 0; lace < 3; lace += 1) {
        tube(leg, [
          [-0.065, -0.75 + lace * 0.045, 0.26],
          [0, -0.77 + lace * 0.045, 0.285],
          [0.065, -0.75 + lace * 0.045, 0.26]
        ], 0.009, brass, 6);
      }
      this.playerRig.add(leg);
      this.playerLegs.push(leg);
      thigh.castShadow = knee.castShadow = true;
    }
    this.playerBody.add(this.playerRig);
    this.playerBody.add(this.playerHead);
    this.flashlightProp = new THREE.Group();
    const torchBody = new THREE.Mesh(new THREE.CylinderGeometry(0.065, 0.085, 0.43, 12), material(0x151a20, 0.28, 0.8));
    torchBody.rotation.x = Math.PI / 2;
    this.flashlightProp.add(torchBody);
    const torchHead = new THREE.Mesh(new THREE.CylinderGeometry(0.105, 0.08, 0.1, 12), brass);
    torchHead.rotation.x = Math.PI / 2;
    torchHead.position.z = 0.23;
    this.flashlightProp.add(torchHead);
    const torchLens = new THREE.Mesh(new THREE.CircleGeometry(0.078, 16), lens);
    torchLens.position.z = 0.285;
    this.flashlightProp.add(torchLens);
    for (let fin = 0; fin < 7; fin += 1) {
      const groove = new THREE.Mesh(new THREE.TorusGeometry(0.071, 0.009, 5, 12), brass);
      groove.position.z = -0.14 + fin * 0.045;
      groove.rotation.x = Math.PI / 2;
      this.flashlightProp.add(groove);
    }
    this.flashlightProp.position.set(0.29, -0.78, 0.31);
    this.playerArms[1].add(this.flashlightProp);
    this.playerLegs.forEach((leg, index) => {
      leg.position.x = (index === 0 ? -1 : 1) * 0.18;
    });
    this.player.add(this.playerBody);
    this.scene.add(this.player);
    this.playerCoat = coat;
    this.playerHairMaterial = hair;
    this.surfaceMaterials.cloth = coat;
    this.surfaceMaterials.femaleCoat = burgundy;
    this.surfaceMaterials.leather = leather;
    this.surfaceMaterials.skin = skin;

    this.monster = new THREE.Group();
    const flesh = material(0x75464a, 0.62, 0.02, { emissive: 0x180508, emissiveIntensity: 0.32 });
    flesh.bumpScale = 0.095;
    this.surfaceMaterials.flesh = flesh;
    const bone = material(0x9e817a, 0.62, 0.12);
    const iron = material(0x494348, 0.28, 0.78);
    const eye = new THREE.MeshStandardMaterial({ color: 0xff1e1e, emissive: 0xff1e1e, emissiveIntensity: 1.7, roughness: 0.12 });
    const emptySocket = material(0x100c0d, 0.98, 0);
    const core = ellipsoid(this.monster, [0, 1.32, 0], [0.56, 0.82, 0.42], flesh, 24);
    core.rotation.z = -0.18;
    ellipsoid(this.monster, [-0.26, 1.58, -0.04], [0.38, 0.64, 0.38], flesh, 16).rotation.z = 0.26;
    ellipsoid(this.monster, [0.3, 1.13, -0.06], [0.34, 0.58, 0.31], flesh, 16).rotation.z = -0.36;
    const ribMat = material(0x71393c, 0.82, 0.01);
    const blackSuture = material(0x171719, 0.72, 0.5);
    for (let rib = 0; rib < 3; rib += 1) {
      const y = 1.08 + rib * 0.23;
      tube(this.monster, [
        [-0.42, y + 0.11, 0.29],
        [-0.18, y, 0.39],
        [0.04, y - 0.06, 0.4],
        [0.31, y + 0.03, 0.31]
      ], 0.018, ribMat, 12);
    }
    for (const [position, scale, rotation] of [
      [[-0.44, 1.69, 0.08], [0.32, 0.4, 0.33], 0.44],
      [[0.43, 1.48, 0.02], [0.36, 0.48, 0.31], -0.5],
      [[-0.12, 0.76, 0.08], [0.3, 0.24, 0.28], 0.22],
      [[0.24, 0.91, -0.1], [0.32, 0.29, 0.28], -0.38]
    ]) {
      const growth = ellipsoid(this.monster, position, scale, flesh, 22);
      growth.rotation.z = rotation;
    }
    const chestTear = material(0x270c11, 0.94, 0.02);
    taperedTube(this.monster, [
      [-0.38, 1.53, 0.31], [-0.18, 1.39, 0.4], [0.02, 1.45, 0.43],
      [0.2, 1.28, 0.4], [0.39, 1.18, 0.29]
    ], [0.018, 0.075, 0.11, 0.072, 0.012], chestTear, 24, 9);
    for (let tendon = 0; tendon < 4; tendon += 1) {
      const x = -0.29 + tendon * 0.19;
      taperedTube(this.monster, [
        [x, 1.66, 0.28], [x + 0.04, 1.45, 0.42], [x - 0.03, 1.23, 0.4],
        [x + 0.06, 1.02, 0.32]
      ], [0.012, 0.022, 0.016, 0.004], tendon % 2 ? ribMat : blackSuture, 15, 6);
    }
    for (let seam = 0; seam < 8; seam += 1) {
      const y = 0.91 + seam * 0.19;
      tube(this.monster, [
        [-0.48, y + 0.06, 0.24],
        [-0.22, y - 0.02, 0.39],
        [0.02, y + 0.08, 0.43],
        [0.29, y - 0.025, 0.34],
        [0.48, y + 0.055, 0.2]
      ], 0.014, blackSuture, 20);
      for (let stitch = 0; stitch < 7; stitch += 1) {
        const x = -0.39 + stitch * 0.13;
        const stud = new THREE.Mesh(new THREE.SphereGeometry(0.026, 8, 6), iron);
        stud.position.set(x, y + (stitch % 2 ? 0.055 : -0.015), 0.41 - Math.abs(x) * 0.24);
        this.monster.add(stud);
      }
    }
    const head = ellipsoid(this.monster, [0.03, 2.16, 0.16], [0.36, 0.39, 0.32], flesh, 28);
    head.rotation.z = 0.14;
    const monsterJaw = ellipsoid(this.monster, [0.02, 1.97, 0.3], [0.27, 0.15, 0.22], bone, 24);
    monsterJaw.rotation.x = -0.18;
    for (const side of [-1, 1]) {
      ellipsoid(this.monster, [side * 0.15, 2.22, 0.44], [side < 0 ? 0.045 : 0.082, side < 0 ? 0.04 : 0.067, 0.04], side < 0 ? emptySocket : eye, 24);
      const brow = link(this.monster, [side * 0.07, 2.32, 0.4], [side * 0.26, 2.3, 0.32], 0.045, bone);
      brow.rotation.z = side * 0.2;
      for (let tooth = 0; tooth < 4; tooth += 1) {
        const x = -0.17 + tooth * 0.105;
        const fang = new THREE.Mesh(new THREE.ConeGeometry(tooth % 2 ? 0.032 : 0.041, tooth % 2 ? 0.1 : 0.15, 7), bone);
        fang.position.set(x, 1.88, 0.48);
        fang.rotation.x = Math.PI;
        this.monster.add(fang);
        const lowerFang = new THREE.Mesh(new THREE.ConeGeometry(0.028, 0.1, 7), bone);
        lowerFang.position.set(x + 0.025, 2.035, 0.48);
        this.monster.add(lowerFang);
      }
    }
    ellipsoid(this.monster, [-0.34, 2.33, 0.05], [0.21, 0.28, 0.22], flesh, 14);
    ellipsoid(this.monster, [-0.35, 2.37, 0.25], [0.045, 0.04, 0.035], emptySocket, 18);
    const wound = material(0x791b27, 0.6, 0.02, { emissive: 0x21040a, emissiveIntensity: 0.35 });
    taperedTube(this.monster, [[-0.12, 2.45, 0.43], [-0.05, 2.29, 0.49], [0.04, 2.16, 0.48], [0.16, 2.02, 0.44]], [0.025, 0.075, 0.055, 0.018], wound, 20, 8);
    const dryHair = material(0x6a5941, 0.94, 0.01);
    for (let hairline = 0; hairline < 9; hairline += 1) {
      const x = -0.25 + hairline * 0.064;
      taperedTube(this.monster, [[x, 2.45, 0.13], [x + 0.05, 2.62, 0.11], [x - 0.025, 2.76 + hairline % 3 * 0.025, 0.04]], [0.035, 0.022, 0.001], dryHair, 12, 6);
    }

    this.monsterLimbs = [];
    for (const [limbIndex, spec] of [
      { side: -1, shoulder: [ -0.38, 1.62, 0.04 ], elbow: [ -0.92, 1.17, 0.16 ], wrist: [ -1.12, 0.54, 0.36 ] },
      { side: 1, shoulder: [ 0.4, 1.54, -0.08 ], elbow: [ 0.8, 1.0, 0.14 ], wrist: [ 0.9, 0.28, 0.43 ] },
      { side: -1, shoulder: [ -0.25, 1.08, -0.18 ], elbow: [ -0.72, 0.53, -0.15 ], wrist: [ -0.95, 0.03, 0.02 ] },
      { side: 1, shoulder: [ 0.32, 1.25, -0.15 ], elbow: [ 0.66, 0.72, -0.25 ], wrist: [ 1.04, 0.26, -0.04 ] }
    ].entries()) {
      const limb = new THREE.Group();
      const [sx, sy, sz] = spec.shoulder;
      const [ex, ey, ez] = spec.elbow;
      const [wx, wy, wz] = spec.wrist;
      ellipsoid(limb, spec.shoulder, [0.19, 0.2, 0.18], flesh, 12);
      link(limb, spec.shoulder, spec.elbow, spec.side < 0 ? 0.12 : 0.15, flesh, 10);
      ellipsoid(limb, spec.elbow, [0.12, 0.14, 0.12], bone, 10);
      link(limb, spec.elbow, spec.wrist, 0.09, flesh, 10);
      ellipsoid(limb, spec.wrist, limbIndex === 0 ? [0.19, 0.16, 0.2] : [0.23, 0.19, 0.22], flesh, 14);
      if (limbIndex === 0) {
        for (let finger = 0; finger < 4; finger += 1) {
          const spread = (finger - 1.5) * 0.12;
          const knuckle = [wx + spread, wy - 0.08, wz + 0.05];
          const hook = [wx + spread * 1.45, wy - 0.42 - (finger === 1 ? 0.12 : 0), wz + 0.28];
          link(limb, knuckle, [wx + spread * 1.1, wy - 0.29, wz + 0.18], 0.065, flesh, 8);
          tube(limb, [
            [wx + spread * 1.1, wy - 0.29, wz + 0.18],
            [hook[0], hook[1] + 0.08, hook[2] - 0.03],
            [hook[0] - 0.12, hook[1] - 0.08, hook[2] + 0.06]
          ], 0.044, iron, 12);
          const clawTip = new THREE.Mesh(new THREE.ConeGeometry(0.05, 0.2, 6), material(0xb4aeb0, 0.23, 0.88));
          clawTip.position.set(hook[0] - 0.12, hook[1] - 0.17, hook[2] + 0.06);
          clawTip.rotation.z = Math.PI + 0.15;
          limb.add(clawTip);
        }
      } else {
        for (let knuckle = 0; knuckle < 4; knuckle += 1) {
          const dx = (knuckle - 1.5) * 0.09;
          ellipsoid(limb, [wx + dx, wy - 0.04, wz + 0.14], [0.06, 0.07, 0.07], bone, 9);
          tube(limb, [
            [wx + dx - 0.025, wy - 0.025, wz + 0.2],
            [wx + dx, wy - 0.07, wz + 0.215],
            [wx + dx + 0.025, wy - 0.025, wz + 0.2]
          ], 0.012, blackSuture, 6);
        }
        link(limb, [wx + spec.side * 0.13, wy + 0.01, wz], [wx + spec.side * 0.22, wy - 0.16, wz + 0.12], 0.075, flesh, 8);
      }
      this.monster.add(limb);
      this.monsterLimbs.push({ limb, phase: sx * 2.1 + sy });
    }
    const stapleMat = material(0x321f23, 0.78, 0.08);
    for (let i = 0; i < 12; i += 1) {
      const x = (i % 4 - 1.5) * 0.23;
      const y = 0.93 + Math.floor(i / 4) * 0.43;
      const staple = new THREE.Mesh(new THREE.TorusGeometry(0.046, 0.011, 6, 12, Math.PI), stapleMat);
      staple.position.set(x, y, 0.39 - Math.abs(x) * 0.13);
      staple.rotation.z = Math.PI + (i % 2 ? 0.16 : -0.16);
      this.monster.add(staple);
      ellipsoid(this.monster, [x - 0.04, y, 0.39 - Math.abs(x) * 0.13], [0.014, 0.014, 0.014], blackSuture, 8);
      ellipsoid(this.monster, [x + 0.04, y, 0.39 - Math.abs(x) * 0.13], [0.014, 0.014, 0.014], blackSuture, 8);
    }
    for (let scar = 0; scar < 5; scar += 1) {
      const t = scar / 4;
      const x = THREE.MathUtils.lerp(0.58, 0.96, t);
      const y = THREE.MathUtils.lerp(1.3, 0.46, t);
      const z = THREE.MathUtils.lerp(0.22, 0.38, t);
      tube(this.monster, [
        [x - 0.045, y + 0.08, z],
        [x + 0.06, y, z + 0.04],
        [x - 0.025, y - 0.08, z + 0.02]
      ], 0.018, blackSuture, 8);
    }
    for (let faceStitch = 0; faceStitch < 10; faceStitch += 1) {
      const x = -0.28 + faceStitch * 0.062;
      const y = 2.36 - faceStitch * 0.012;
      const staple = new THREE.Mesh(new THREE.TorusGeometry(0.04, 0.012, 5, 10, Math.PI), stapleMat);
      staple.position.set(x, y, 0.448 - Math.abs(x) * 0.22);
      staple.rotation.z = Math.PI + (faceStitch % 2 ? 0.2 : -0.2);
      this.monster.add(staple);
    }
    const veinMat = new THREE.MeshBasicMaterial({ color: 0x7d2934, transparent: true, opacity: 0.44 });
    for (let vein = 0; vein < 4; vein += 1) {
      const x = (vein - 1.5) * 0.19;
      tube(this.monster, [[x, 0.82, 0.34], [x + 0.05, 1.11, 0.43], [x - 0.035, 1.44, 0.42], [x + 0.07, 1.72, 0.34]], 0.009, veinMat, 10);
    }
    for (let spike = 0; spike < 4; spike += 1) {
      const x = -0.38 + spike * 0.25;
      const y = 1.48 + Math.sin(spike * 1.2) * 0.24;
      const vertebra = ellipsoid(this.monster, [x, y, -0.31], [0.1, 0.13, 0.1], ribMat, 14);
      vertebra.rotation.z = (spike % 2 ? 1 : -1) * 0.2;
      const quill = new THREE.Mesh(new THREE.ConeGeometry(0.06, 0.26 + spike % 2 * 0.08, 8), bone);
      quill.position.set(x, y + 0.12, -0.43);
      quill.rotation.z = -0.72 + spike * 0.27;
      this.monster.add(quill);
    }
    this.monsterGlow = new THREE.PointLight(0xff263c, 2.6, 8, 1.8);
    this.monsterGlow.intensity = 0.18;
    this.monsterGlow.distance = 1.25;
    this.monsterGlow.position.set(0, 2.18, 0.55);
    this.monster.add(this.monsterGlow);
    this.monster.scale.setScalar(1.12);
    this.scene.add(this.monster);
  }

  buildTitleStage() {
    this.titleStage = new THREE.Group();
    const wallSections = [
      { size: [5.45, 5.55, 0.55], position: [-2.675, 2.72, 7.2] },
      { size: [2.75, 5.55, 0.55], position: [4.025, 2.72, 7.2] },
      { size: [2.65, 1.4, 0.55], position: [1.35, 4.85, 7.2] }
    ];
    for (const section of wallSections) {
      const wall = new THREE.Mesh(boxGeometry(...section.size), this.wallMat);
      wall.position.set(...section.position);
      this.titleStage.add(wall);
    }
    const dark = material(0x05070a, 0.98, 0.02);
    const doorDepth = new THREE.Mesh(boxGeometry(2.35, 3.9, 0.13), dark);
    doorDepth.position.set(1.35, 1.96, 7.42);
    this.titleStage.add(doorDepth);
    const iron = this.trimMat;
    const frame = [
      { size: [0.22, 4.35, 0.34], position: [0.13, 2.16, 6.61] },
      { size: [0.22, 4.35, 0.34], position: [2.57, 2.16, 6.61] },
      { size: [2.76, 0.24, 0.4], position: [1.35, 4.28, 6.58] },
      { size: [0.12, 3.55, 0.17], position: [0.38, 1.85, 6.43] }
    ];
    for (const part of frame) {
      const beam = new THREE.Mesh(boxGeometry(...part.size), iron);
      beam.position.set(...part.position);
      this.titleStage.add(beam);
    }
    const door = new THREE.Mesh(boxGeometry(1.08, 3.55, 0.16), material(0x211c1c, 0.74, 0.32));
    door.position.set(2.0, 1.78, 6.47);
    door.rotation.y = -0.28;
    this.titleStage.add(door);
    for (let plate = 0; plate < 4; plate += 1) {
      const panel = new THREE.Mesh(boxGeometry(0.72, 0.08, 0.045), iron);
      panel.position.set(2.0, 0.52 + plate * 0.82, 6.37);
      this.titleStage.add(panel);
    }
    for (let bolt = 0; bolt < 10; bolt += 1) {
      const pin = new THREE.Mesh(new THREE.SphereGeometry(0.035, 8, 6), material(0xc0a28e, 0.3, 0.78));
      pin.position.set(bolt % 2 ? 0.2 : 2.49, 0.4 + Math.floor(bolt / 2) * 0.83, 6.36);
      this.titleStage.add(pin);
    }
    for (const x of [-4.3, 4.3]) {
      const pillar = new THREE.Mesh(new THREE.CylinderGeometry(0.24, 0.3, 5.3, 8), this.trimMat);
      pillar.position.set(x, 2.65, 6.68);
      this.titleStage.add(pillar);
      for (let band = 0; band < 4; band += 1) {
        const collar = new THREE.Mesh(new THREE.TorusGeometry(0.26, 0.045, 5, 12), iron);
        collar.position.set(x, 0.7 + band * 1.32, 6.68);
        collar.rotation.x = Math.PI / 2;
        this.titleStage.add(collar);
      }
    }
    const overhead = new THREE.Mesh(boxGeometry(10.2, 0.28, 0.56), this.ceilingMat);
    overhead.position.set(0, 5.45, 6.83);
    this.titleStage.add(overhead);
    const hookMetal = material(0x5d5050, 0.3, 0.78);
    link(this.titleStage, [-2.7, 5.2, 5.65], [-2.7, 3.42, 5.65], 0.025, hookMetal, 6);
    tube(this.titleStage, [[-2.7, 3.45, 5.65], [-2.59, 3.24, 5.65], [-2.72, 3.07, 5.65], [-2.93, 3.1, 5.65]], 0.045, hookMetal, 12);
    const stainMat = new THREE.MeshBasicMaterial({ color: 0x561419, transparent: true, opacity: 0.6, side: THREE.DoubleSide });
    for (let stain = 0; stain < 5; stain += 1) {
      const mark = new THREE.Mesh(new THREE.PlaneGeometry(0.22 + (stain % 2) * 0.18, 0.55 + stain % 3 * 0.24), stainMat);
      mark.position.set(-3.2 + stain * 0.48, 1.18 + (stain % 2) * 0.36, 6.89);
      mark.rotation.z = (stain - 2) * 0.16;
      this.titleStage.add(mark);
    }
    const lampHousing = new THREE.Mesh(boxGeometry(1.22, 0.16, 0.34), iron);
    lampHousing.position.set(-0.95, 5.14, 6.7);
    this.titleStage.add(lampHousing);
    const lampLens = new THREE.Mesh(boxGeometry(0.9, 0.04, 0.2), new THREE.MeshBasicMaterial({ color: 0x9fcddd }));
    lampLens.position.set(-0.95, 5.04, 6.7);
    this.titleStage.add(lampLens);
    const coldLamp = new THREE.SpotLight(0xc2e8fa, 42, 19, Math.PI / 3, 0.64, 1.2);
    coldLamp.position.set(-0.95, 5, 6.4);
    coldLamp.target.position.set(-0.7, 0, 2.2);
    this.titleStage.add(coldLamp, coldLamp.target);
    this.titleLamp = coldLamp;
    const doorGlow = new THREE.PointLight(0x991525, 2.2, 7, 1.7);
    doorGlow.position.set(1.3, 3.2, 6.1);
    this.titleStage.add(doorGlow);
    const fissure = new THREE.Group();
    fissure.position.set(1.15, 1.65, 6.72);
    const opening = new THREE.Shape();
    opening.moveTo(-0.2, 0);
    opening.lineTo(-0.11, 0.31);
    opening.lineTo(-0.2, 0.62);
    opening.lineTo(-0.04, 0.91);
    opening.lineTo(-0.16, 1.17);
    opening.lineTo(-0.24, 1.44);
    opening.lineTo(-0.1, 1.69);
    opening.lineTo(-0.19, 1.94);
    opening.lineTo(-0.08, 2.22);
    opening.lineTo(0.13, 2.16);
    opening.lineTo(0.08, 1.88);
    opening.lineTo(0.2, 1.62);
    opening.lineTo(0.1, 1.36);
    opening.lineTo(0.23, 1.08);
    opening.lineTo(0.08, 0.82);
    opening.lineTo(0.17, 0.57);
    opening.lineTo(0.03, 0.3);
    opening.lineTo(0.12, 0.04);
    opening.closePath();
    const fissureInterior = new THREE.Mesh(
      new THREE.ShapeGeometry(opening),
      new THREE.MeshBasicMaterial({ color: 0x020204, side: THREE.DoubleSide })
    );
    fissure.add(fissureInterior);
    const fissureEdge = material(0x24171b, 0.92, 0.08, { emissive: 0x26070e, emissiveIntensity: 0.26 });
    for (const side of [-1, 1]) {
      tube(fissure, [
        [side * 0.23, 0.08, 0.015],
        [side * 0.15, 0.48, 0.015],
        [side * 0.22, 0.78, 0.015],
        [side * 0.11, 1.12, 0.015],
        [side * 0.19, 1.42, 0.015],
        [side * 0.08, 1.78, 0.015],
        [side * 0.15, 2.16, 0.015]
      ], 0.025, fissureEdge, 18);
    }
    tube(fissure, [[-0.18, 0.75, 0.02], [-0.39, 0.62, 0.02], [-0.51, 0.42, 0.02]], 0.018, fissureEdge, 10);
    tube(fissure, [[0.13, 1.68, 0.02], [0.35, 1.81, 0.02], [0.46, 2.05, 0.02]], 0.018, fissureEdge, 10);
    const socket = material(0x10090c, 0.5, 0.06);
    const redEye = new THREE.MeshStandardMaterial({
      color: 0xff303c,
      emissive: 0xd00018,
      emissiveIntensity: 2.1,
      roughness: 0.24,
      metalness: 0.08
    });
    const pupilMat = new THREE.MeshBasicMaterial({ color: 0x170408 });
    const eyeGlint = new THREE.MeshBasicMaterial({ color: 0xffd5ce });
    for (const side of [-1, 1]) {
      const eyeX = side * 0.135;
      ellipsoid(fissure, [eyeX, 1.34, 0.085], [0.115, 0.07, 0.045], socket, 20);
      ellipsoid(fissure, [eyeX, 1.34, 0.12], [0.084, 0.041, 0.03], redEye, 24);
      ellipsoid(fissure, [eyeX - 0.018, 1.34, 0.147], [0.018, 0.034, 0.012], pupilMat, 14);
      ellipsoid(fissure, [eyeX - 0.036, 1.356, 0.158], [0.008, 0.008, 0.006], eyeGlint, 8);
      tube(fissure, [
        [eyeX - 0.12, 1.42, 0.085],
        [eyeX - 0.04, 1.47, 0.105],
        [eyeX + 0.06, 1.46, 0.105],
        [eyeX + 0.12, 1.41, 0.085]
      ], 0.022, fissureEdge, 12);
    }
    this.titleGaze = fissure;
    this.titleStage.add(fissure);
    this.titleEyeLight = new THREE.PointLight(0xf21e32, 1.05, 2.6, 2);
    this.titleEyeLight.position.set(1.15, 2.99, 6.58);
    this.titleStage.add(this.titleEyeLight);
    this.titleStage.visible = true;
    this.titleGaze.visible = false;
    this.scene.add(this.titleStage);
  }

  buildPools() {
    this.obstacleCueTextures = [];
    this.obstacleMaterials = {
      stone: material(0x4b3b3d, 0.89, 0.08),
      rusty: material(0x69423c, 0.58, 0.48),
      rustDark: material(0x342628, 0.84, 0.26),
      warning: material(0xffbf4f, 0.42, 0.22, { emissive: 0x6a2c08, emissiveIntensity: 0.5 }),
      dark: material(0x07080b, 0.98, 0),
      flesh: material(0x76504d, 0.5, 0.02),
      fake: material(0xa358c9, 0.25, 0.12, { emissive: 0x712397, emissiveIntensity: 1.5, transparent: true, opacity: 0.72 }),
      glow: material(0xd5a64d, 0.18, 0.4, { emissive: 0x8b5014, emissiveIntensity: 1.8 })
    };
    const cueMaterials = {};
    const makeCue = (symbol, color) => {
      const canvas = document.createElement("canvas");
      canvas.width = 256;
      canvas.height = 256;
      const context = canvas.getContext("2d");
      context.fillStyle = "rgba(5, 9, 14, 0.92)";
      context.beginPath();
      context.arc(128, 128, 116, 0, Math.PI * 2);
      context.fill();
      context.lineWidth = 12;
      context.strokeStyle = color;
      context.stroke();
      context.fillStyle = color;
      context.font = "bold 156px Arial, sans-serif";
      context.textAlign = "center";
      context.textBaseline = "middle";
      context.fillText(symbol, 128, 126);
      const texture = new THREE.CanvasTexture(canvas);
      texture.colorSpace = THREE.SRGBColorSpace;
      this.obstacleCueTextures.push(texture);
      const cueMaterial = new THREE.SpriteMaterial({
        map: texture,
        transparent: true,
        depthTest: false,
        depthWrite: false
      });
      cueMaterials[symbol] = cueMaterial;
      return cueMaterial;
    };
    makeCue("↑", "#ffd34e");
    makeCue("↓", "#65e5ff");
    makeCue("↔", "#ff6872");
    makeCue("?", "#c77aff");
    const addCue = (group, symbol, height) => {
      const sprite = new THREE.Sprite(cueMaterials[symbol]);
      sprite.position.set(0, height, 0.56);
      sprite.scale.set(0.62, 0.62, 1);
      sprite.renderOrder = 5;
      group.add(sprite);
    };
    const makeHazardTexture = () => {
      const canvas = document.createElement("canvas");
      canvas.width = 512;
      canvas.height = 144;
      const context = canvas.getContext("2d");
      context.fillStyle = "#d1a329";
      context.fillRect(0, 0, canvas.width, canvas.height);
      context.fillStyle = "#17191b";
      for (let x = -144; x < canvas.width; x += 74) {
        context.beginPath();
        context.moveTo(x, 0);
        context.lineTo(x + 38, 0);
        context.lineTo(x + 182, canvas.height);
        context.lineTo(x + 144, canvas.height);
        context.closePath();
        context.fill();
      }
      context.fillStyle = "#d1a329";
      context.fillRect(143, 0, 226, canvas.height);
      context.fillStyle = "#151719";
      context.fillRect(151, 9, 210, 126);
      context.fillStyle = "#e3b63b";
      context.beginPath();
      context.moveTo(238, 31);
      context.lineTo(274, 31);
      context.lineTo(274, 76);
      context.lineTo(303, 76);
      context.lineTo(256, 119);
      context.lineTo(209, 76);
      context.lineTo(238, 76);
      context.closePath();
      context.fill();
      const texture = new THREE.CanvasTexture(canvas);
      texture.colorSpace = THREE.SRGBColorSpace;
      this.obstacleCueTextures.push(texture);
      return texture;
    };
    const makeSlideTexture = () => {
      const canvas = document.createElement("canvas");
      canvas.width = 512;
      canvas.height = 256;
      const context = canvas.getContext("2d");
      context.fillStyle = "#07151d";
      context.fillRect(0, 0, canvas.width, canvas.height);
      context.strokeStyle = "#8eeeff";
      context.lineWidth = 12;
      context.strokeRect(10, 10, 492, 236);
      context.shadowColor = "#5cdfff";
      context.shadowBlur = 18;
      context.fillStyle = "#d8f8ff";
      context.font = "900 104px Arial, sans-serif";
      context.textAlign = "center";
      context.textBaseline = "middle";
      context.fillText("SLIDE", 256, 91);
      context.beginPath();
      context.moveTo(256, 222);
      context.lineTo(192, 145);
      context.lineTo(235, 145);
      context.lineTo(235, 124);
      context.lineTo(277, 124);
      context.lineTo(277, 145);
      context.lineTo(320, 145);
      context.closePath();
      context.fill();
      const texture = new THREE.CanvasTexture(canvas);
      texture.colorSpace = THREE.SRGBColorSpace;
      this.obstacleCueTextures.push(texture);
      return texture;
    };
    const hazardTexture = makeHazardTexture();
    const slideTexture = makeSlideTexture();
    const hazardPanelMat = new THREE.MeshStandardMaterial({ map: hazardTexture, roughness: 0.74, metalness: 0.12 });
    const slideSignMat = new THREE.MeshBasicMaterial({ map: slideTexture, side: THREE.DoubleSide });
    this.obstacleMaterials.stone.bumpScale = 0.1;
    this.obstacleMaterials.rusty.bumpScale = 0.08;
    this.obstacleMaterials.flesh.bumpScale = 0.06;
    this.surfaceMaterials.metal = this.trimMat;
    this.surfaceMaterials.stone = this.obstacleMaterials.stone;
    this.surfaceMaterials.rusty = this.obstacleMaterials.rusty;
    this.surfaceMaterials.obstacleFlesh = this.obstacleMaterials.flesh;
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
        const warningRing = new THREE.Mesh(new THREE.TorusGeometry(1.08, 0.045, 6, 24), this.obstacleMaterials.warning);
        warningRing.rotation.x = Math.PI / 2;
        warningRing.position.y = 0.026;
        group.add(warningRing);
        for (let marker = 0; marker < 8; marker += 1) {
          const angle = marker / 8 * Math.PI * 2;
          const stripe = new THREE.Mesh(boxGeometry(0.19, 0.025, 0.065), this.obstacleMaterials.dark);
          stripe.position.set(Math.cos(angle) * 1.08, 0.04, Math.sin(angle) * 1.08);
          stripe.rotation.y = -angle;
          group.add(stripe);
        }
        for (let crack = 0; crack < 12; crack += 1) {
          const angle = crack / 12 * Math.PI * 2;
          const start = [Math.cos(angle) * 0.88, 0.028, Math.sin(angle) * 0.88];
          const mid = [Math.cos(angle + 0.08) * 1.08, 0.03, Math.sin(angle + 0.08) * 1.08];
          const end = [Math.cos(angle - 0.06) * (1.17 + crack % 3 * 0.06), 0.03, Math.sin(angle - 0.06) * (1.17 + crack % 3 * 0.06)];
          tube(group, [start, mid, end], 0.017, crack % 3 ? this.obstacleMaterials.rustDark : this.obstacleMaterials.stone, 8);
          if (crack % 3 === 0) {
            const shard = new THREE.Mesh(new THREE.ConeGeometry(0.07, 0.18, 5), this.obstacleMaterials.stone);
            shard.position.set(mid[0], 0.07, mid[2]);
            shard.rotation.z = angle;
            group.add(shard);
          }
        }
      } else if (kind === "guillotine") {
        for (const x of [-0.62, 0.62]) {
          const support = new THREE.Mesh(boxGeometry(0.13, 1.86, 0.2), this.obstacleMaterials.rusty);
          support.position.set(x, 0.94, 0);
          group.add(support);
          const rivet = new THREE.Mesh(new THREE.SphereGeometry(0.055, 8, 6), this.obstacleMaterials.glow);
          rivet.position.set(x, 0.36, 0.12);
          group.add(rivet);
        }
        const beam = new THREE.Mesh(boxGeometry(1.35, 0.16, 0.22), this.obstacleMaterials.rusty);
        beam.position.y = 1.76;
        group.add(beam);
        const bladeShape = new THREE.Shape();
        bladeShape.moveTo(-0.54, 0.12);
        bladeShape.lineTo(0.54, 0.12);
        bladeShape.lineTo(0.42, -0.02);
        bladeShape.lineTo(0, -0.3);
        bladeShape.lineTo(-0.42, -0.02);
        bladeShape.closePath();
        const bladeMaterial = new THREE.MeshStandardMaterial({
          color: 0xaab4b7, metalness: 0.82, roughness: 0.24, side: THREE.DoubleSide
        });
        const blade = new THREE.Mesh(new THREE.ShapeGeometry(bladeShape), bladeMaterial);
        blade.position.set(0, 1.52, 0.12);
        group.add(blade);
        const bladeEdge = new THREE.Mesh(boxGeometry(0.98, 0.025, 0.08), this.obstacleMaterials.glow);
        bladeEdge.position.set(0, 1.23, 0.16);
        group.add(bladeEdge);
        for (let tooth = 0; tooth < 5; tooth += 1) {
          const toothMesh = new THREE.Mesh(new THREE.ConeGeometry(0.045, 0.13, 4), this.obstacleMaterials.stone);
          toothMesh.position.set(-0.4 + tooth * 0.2, 1.34, 0.08);
          toothMesh.rotation.x = Math.PI;
          group.add(toothMesh);
        }
        for (const x of [-0.46, 0.46]) {
          const pulley = new THREE.Mesh(new THREE.TorusGeometry(0.13, 0.032, 6, 14), this.obstacleMaterials.glow);
          pulley.position.set(x, 1.85, 0.13);
          group.add(pulley);
          const axle = new THREE.Mesh(new THREE.CylinderGeometry(0.04, 0.04, 0.25, 8), this.obstacleMaterials.rustDark);
          axle.rotation.x = Math.PI / 2;
          axle.position.set(x, 1.85, 0.13);
          group.add(axle);
          for (let chainLink = 0; chainLink < 6; chainLink += 1) {
            const linkMesh = new THREE.Mesh(new THREE.TorusGeometry(0.035, 0.009, 4, 8), this.obstacleMaterials.rustDark);
            linkMesh.position.set(x, 1.77 - chainLink * 0.075, 0.15);
            linkMesh.rotation.x = chainLink % 2 ? Math.PI / 2 : 0;
            group.add(linkMesh);
          }
        }
        for (let bloodDrop = 0; bloodDrop < 5; bloodDrop += 1) {
          const drop = new THREE.Mesh(new THREE.ConeGeometry(0.022, 0.12 + bloodDrop % 2 * 0.06, 6), this.obstacleMaterials.flesh);
          drop.position.set(-0.4 + bloodDrop * 0.2, 1.28, 0.12);
          drop.rotation.x = Math.PI;
          group.add(drop);
        }
        const lampMaterial = new THREE.MeshBasicMaterial({ color: 0xff4048 });
        for (const x of [-0.53, 0.53]) {
          const warningLamp = new THREE.Mesh(new THREE.SphereGeometry(0.06, 10, 8), lampMaterial);
          warningLamp.position.set(x, 1.72, 0.18);
          group.add(warningLamp);
        }
      } else if (kind === "noose") {
        const fenceMetal = material(0x424547, 0.68, 0.62);
        const fenceWire = material(0x777d7c, 0.54, 0.72);
        for (const x of [-0.94, 0.94]) {
          const post = new THREE.Mesh(new THREE.CylinderGeometry(0.045, 0.065, 1.46, 10), fenceMetal);
          post.position.set(x, 0.74, 0);
          group.add(post);
          const base = new THREE.Mesh(boxGeometry(0.28, 0.08, 0.34), this.obstacleMaterials.rustDark);
          base.position.set(x, 0.06, 0);
          group.add(base);
          const cap = new THREE.Mesh(new THREE.SphereGeometry(0.065, 10, 8), this.obstacleMaterials.warning);
          cap.position.set(x, 1.48, 0);
          group.add(cap);
        }
        const rail = new THREE.Mesh(boxGeometry(1.92, 0.09, 0.11), fenceMetal);
        rail.position.set(0, 1.43, 0);
        group.add(rail);
        const lowerRail = new THREE.Mesh(boxGeometry(1.86, 0.055, 0.09), fenceMetal);
        lowerRail.position.set(0, 0.96, 0);
        group.add(lowerRail);
        const mesh = new THREE.MeshBasicMaterial({ color: 0x8c9694, transparent: true, opacity: 0.66 });
        for (let row = 0; row <= 7; row += 1) {
          for (let column = 0; column <= 10; column += 1) {
            const x = -0.88 + column * 0.176;
            const y = 0.99 + row * 0.06;
            if (column < 10 && row < 7) {
              const nextX = x + 0.176;
              const nextY = y + (column % 2 ? 0.06 : -0.06);
              link(group, [x, y, -0.07], [nextX, nextY, -0.07], 0.009, mesh, 5);
              link(group, [x, y, -0.07], [nextX, y - (nextY - y), -0.07], 0.009, mesh, 5);
            }
          }
        }
        const signBacking = new THREE.Mesh(boxGeometry(1.24, 0.67, 0.1), fenceMetal);
        signBacking.position.set(0, 2.08, -0.12);
        group.add(signBacking);
        const signFace = new THREE.Mesh(new THREE.PlaneGeometry(1.14, 0.57), slideSignMat);
        signFace.position.set(0, 2.08, -0.18);
        group.add(signFace);
        const lampGlow = new THREE.PointLight(0x55dfff, 2.4, 4.5, 1.8);
        lampGlow.position.set(0, 2.1, -0.35);
        group.add(lampGlow);
      } else if (kind === "zombie") {
        const cabinet = material(0x52605f, 0.38, 0.74);
        const cabinetDark = material(0x273333, 0.48, 0.7);
        const back = new THREE.Mesh(boxGeometry(1.42, 2.12, 0.12), cabinetDark);
        back.position.set(0, 1.06, -0.3);
        group.add(back);
        for (const x of [-0.7, 0.7]) {
          const sidePanel = new THREE.Mesh(boxGeometry(0.1, 2.12, 0.7), cabinet);
          sidePanel.position.set(x, 1.06, 0.02);
          group.add(sidePanel);
          const hinge = new THREE.Mesh(boxGeometry(0.08, 2.1, 0.08), this.obstacleMaterials.rusty);
          hinge.position.set(x * 0.94, 1.06, 0.08);
          group.add(hinge);
        }
        for (const side of [-1, 1]) {
          const door = new THREE.Mesh(boxGeometry(0.68, 2.06, 0.055), side < 0 ? cabinetDark : cabinet);
          door.position.set(side * 0.62, 1.08, 0.26);
          door.rotation.y = side * 0.45;
          group.add(door);
          const vent = new THREE.Mesh(boxGeometry(0.22, 0.28, 0.025), this.obstacleMaterials.rusty);
          vent.position.set(side * 0.62, 1.82, 0.36);
          vent.rotation.y = side * 0.45;
          group.add(vent);
          for (let slot = 0; slot < 4; slot += 1) {
            const slat = new THREE.Mesh(boxGeometry(0.16, 0.025, 0.025), cabinetDark);
            slat.position.set(side * 0.62, 1.72 + slot * 0.065, 0.38);
            slat.rotation.y = side * 0.45;
            group.add(slat);
          }
          const handle = new THREE.Mesh(new THREE.TorusGeometry(0.075, 0.016, 6, 12), this.obstacleMaterials.glow);
          handle.position.set(side * 0.62 + (side < 0 ? 0.21 : -0.21), 1.08, 0.37);
          group.add(handle);
          const numberPlate = new THREE.Mesh(boxGeometry(0.24, 0.13, 0.025), material(0xb9c0b4, 0.45, 0.25));
          numberPlate.position.set(side * 0.62, 1.39, 0.38);
          numberPlate.rotation.y = side * 0.45;
          group.add(numberPlate);
        }
        const corpse = new THREE.Group();
        ellipsoid(corpse, [0, 0.82, 0], [0.35, 0.46, 0.27], this.obstacleMaterials.flesh, 18);
        ellipsoid(corpse, [0.02, 1.38, 0.06], [0.25, 0.27, 0.24], this.obstacleMaterials.flesh, 18);
        ellipsoid(corpse, [0.02, 1.33, 0.27], [0.21, 0.11, 0.08], this.obstacleMaterials.rustDark, 14);
        const corpseEye = new THREE.MeshBasicMaterial({ color: 0xff293a });
        for (const side of [-1, 1]) {
          ellipsoid(corpse, [side * 0.085, 1.4, 0.285], [0.035, 0.028, 0.018], corpseEye, 10);
          link(corpse, [side * 0.25, 1.05, 0.02], [side * 0.82, 0.68, 0.2], 0.09, this.obstacleMaterials.flesh, 10);
          ellipsoid(corpse, [side * 0.84, 0.66, 0.23], [0.14, 0.1, 0.13], this.obstacleMaterials.flesh, 12);
          link(corpse, [side * 0.16, 0.48, 0], [side * 0.54, 0.18, 0.18], 0.12, this.obstacleMaterials.flesh, 10);
        }
        corpse.position.z = 0.43;
        group.add(corpse);
        for (const side of [-1, 1]) {
          const number = new THREE.Mesh(boxGeometry(0.16, 0.1, 0.03), this.obstacleMaterials.warning);
          number.position.set(side * 0.39, 1.36, 0.42);
          number.rotation.y = side * 0.45;
          group.add(number);
        }
      } else if (kind === "bloodhand") {
        const blood = material(0x751621, 0.25, 0.12, { emissive: 0x9b1024, emissiveIntensity: 1.5, transparent: true, opacity: 0.84 });
        const palm = ellipsoid(group, [0, 1.05, 0.14], [0.74, 0.68, 0.18], blood, 16);
        palm.rotation.z = -0.12;
        for (let finger = 0; finger < 5; finger += 1) {
          const offset = (finger - 2) * 0.27;
          const length = 0.72 + (finger % 3) * 0.18;
          link(group, [offset, 1.48, 0.19], [offset * 1.18, 1.48 + length, 0.2], 0.105, blood, 8);
          ellipsoid(group, [offset * 1.18, 1.48 + length, 0.2], [0.11, 0.15, 0.1], blood, 8);
        }
        link(group, [-0.62, 1.18, 0.17], [-1.04, 1.49, 0.2], 0.13, blood, 8);
        link(group, [0.62, 1.18, 0.17], [1.01, 1.52, 0.2], 0.13, blood, 8);
        for (let nail = 0; nail < 5; nail += 1) {
          const tip = new THREE.Mesh(new THREE.ConeGeometry(0.045, 0.19, 5), this.obstacleMaterials.stone);
          tip.position.set((nail - 2) * 0.29, 2.32 + (nail % 3) * 0.13, 0.21);
          tip.rotation.x = Math.PI;
          group.add(tip);
        }
      } else {
        for (const x of [-0.61, 0.61]) {
          const foot = new THREE.Mesh(boxGeometry(0.68, 0.1, 0.38), this.obstacleMaterials.rusty);
          foot.position.set(x, 0.07, 0);
          group.add(foot);
          const upright = new THREE.Mesh(new THREE.CylinderGeometry(0.055, 0.085, 1.02, 10), this.obstacleMaterials.rusty);
          upright.position.set(x, 0.57, 0);
          group.add(upright);
          const wheel = new THREE.Mesh(new THREE.TorusGeometry(0.095, 0.028, 6, 12), this.obstacleMaterials.dark);
          wheel.position.set(x, 0.14, 0.2);
          wheel.rotation.y = Math.PI / 2;
          group.add(wheel);
        }
        const backboard = new THREE.Mesh(boxGeometry(1.72, 0.49, 0.1), this.obstacleMaterials.rusty);
        backboard.position.set(0, 0.88, 0.04);
        group.add(backboard);
        const hazardFace = new THREE.Mesh(new THREE.PlaneGeometry(1.62, 0.39), hazardPanelMat);
        hazardFace.position.set(0, 0.88, -0.016);
        group.add(hazardFace);
        const lowerRail = new THREE.Mesh(boxGeometry(1.48, 0.08, 0.1), this.obstacleMaterials.rustDark);
        lowerRail.position.set(0, 0.53, 0.04);
        group.add(lowerRail);
        const beaconMaterial = new THREE.MeshBasicMaterial({ color: 0xff5448 });
        for (const x of [-0.78, 0.78]) {
          const beacon = new THREE.Mesh(new THREE.SphereGeometry(0.075, 12, 10), beaconMaterial);
          beacon.position.set(x, 1.24, 0.03);
          group.add(beacon);
        }
      }
      if (kind === "barricade" || kind === "pit") addCue(group, "↑", kind === "pit" ? 1.25 : 1.55);
      else if (kind === "guillotine") addCue(group, "↓", 2.12);
      else if (kind === "zombie") addCue(group, "↔", 3.05);
      else if (kind === "bloodhand") addCue(group, "↔", 2.8);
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
      fakeAura.userData.noShadow = true;
      fakeAura.visible = false;
      root.add(fakeAura);
      const fakeCue = new THREE.Sprite(cueMaterials["?"]);
      fakeCue.position.set(0, 2.2, 0.56);
      fakeCue.scale.set(0.58, 0.58, 1);
      fakeCue.renderOrder = 5;
      fakeCue.visible = false;
      root.add(fakeCue);
      this.scene.add(root);
      this.obstaclePool.push({ root, meshes, fakeAura, fakeCue, active: false, kind: "barricade", lane: 1, z: 0, fake: false });
    }
    const pickupMaterials = {
      shell: material(0x35b85a, 0.27, 0.3, { emissive: 0x083b16, emissiveIntensity: 0.55 }),
      glow: material(0x71edaa, 0.18, 0.25, { emissive: 0x30d878, emissiveIntensity: 2.2 }),
      positive: material(0xa6c0c6, 0.2, 0.88, { emissive: 0x4c8790, emissiveIntensity: 0.22 }),
      negative: material(0xd5a64d, 0.24, 0.82),
      pillRed: material(0xe34955, 0.16, 0.05, { transparent: true, opacity: 0.88, emissive: 0x4c0811, emissiveIntensity: 0.25 }),
      pillWhite: material(0xf0eee4, 0.2, 0.04, { transparent: true, opacity: 0.82 }),
      pillBlue: material(0x75b9ed, 0.16, 0.05, { transparent: true, opacity: 0.88, emissive: 0x071c46, emissiveIntensity: 0.25 }),
      tapeGlow: material(0x9d8aff, 0.2, 0.4, { emissive: 0x5d43c9, emissiveIntensity: 1.8 }),
      paper: material(0xe4c992, 0.74, 0.01),
      ink: material(0x701f2b, 0.72, 0.04),
      tape: material(0x252930, 0.32, 0.58)
    };
    const boltShape = new THREE.Shape();
    boltShape.moveTo(-0.025, 0.11);
    boltShape.lineTo(0.055, 0.11);
    boltShape.lineTo(0.012, 0.025);
    boltShape.lineTo(0.06, 0.025);
    boltShape.lineTo(-0.035, -0.11);
    boltShape.lineTo(-0.006, -0.025);
    boltShape.lineTo(-0.06, -0.025);
    boltShape.closePath();
    const boltMaterial = new THREE.MeshBasicMaterial({ color: 0xf3ff97, side: THREE.DoubleSide });
    for (let i = 0; i < 22; i += 1) {
      const mesh = new THREE.Group();
      const variants = {};
      const battery = new THREE.Group();
      const cell = new THREE.Mesh(new THREE.CylinderGeometry(0.12, 0.12, 0.52, 12), pickupMaterials.shell);
      battery.add(cell);
      for (const side of [-1, 1]) {
        const electrode = new THREE.Mesh(new THREE.CylinderGeometry(side > 0 ? 0.075 : 0.045, side > 0 ? 0.075 : 0.045, 0.09, 10), side > 0 ? pickupMaterials.positive : pickupMaterials.negative);
        electrode.position.y = side * 0.3;
        battery.add(electrode);
        const terminal = new THREE.Mesh(new THREE.SphereGeometry(0.045, 8, 6), pickupMaterials.positive);
        terminal.position.y = side * 0.36;
        battery.add(terminal);
      }
      const bolt = new THREE.Mesh(new THREE.ShapeGeometry(boltShape), boltMaterial);
      bolt.position.z = -0.122;
      battery.add(bolt);
      battery.rotation.z = -0.18;
      variants.battery = battery;

      const pill = new THREE.Group();
      const capsule = new THREE.Mesh(new THREE.CapsuleGeometry(0.13, 0.18, 8, 14), pickupMaterials.pillRed);
      capsule.rotation.z = Math.PI / 2;
      pill.add(capsule);
      const half = new THREE.Mesh(new THREE.SphereGeometry(0.13, 12, 10, 0, Math.PI, 0, Math.PI), pickupMaterials.pillWhite);
      half.position.x = 0.16;
      half.scale.set(1, 1, 0.95);
      pill.add(half);
      const seamRing = new THREE.Mesh(new THREE.TorusGeometry(0.13, 0.012, 6, 16), pickupMaterials.paper);
      seamRing.position.x = 0.04;
      seamRing.rotation.y = Math.PI / 2;
      pill.add(seamRing);
      const blueHalf = new THREE.Mesh(new THREE.SphereGeometry(0.13, 12, 10, Math.PI, Math.PI, 0, Math.PI), pickupMaterials.pillBlue);
      blueHalf.position.x = -0.16;
      pill.add(blueHalf);
      variants.pill = pill;

      const talisman = new THREE.Group();
      const plaque = new THREE.Mesh(new THREE.ExtrudeGeometry(new THREE.Shape([
        new THREE.Vector2(-0.2, 0.24), new THREE.Vector2(0.2, 0.24),
        new THREE.Vector2(0.24, -0.18), new THREE.Vector2(0, -0.3), new THREE.Vector2(-0.24, -0.18)
      ]), { depth: 0.06, bevelEnabled: true, bevelSegments: 2, bevelSize: 0.025, bevelThickness: 0.02 }), pickupMaterials.paper);
      talisman.add(plaque);
      const paper = new THREE.Mesh(new THREE.PlaneGeometry(0.34, 0.42), pickupMaterials.ink);
      paper.position.z = 0.065;
      talisman.add(paper);
      const goldenRing = new THREE.Mesh(new THREE.TorusGeometry(0.31, 0.025, 7, 24), pickupMaterials.negative);
      goldenRing.position.z = 0.08;
      talisman.add(goldenRing);
      talisman.userData.ring = goldenRing;
      for (const side of [-1, 1]) {
        tube(talisman, [[side * 0.14, 0.2, 0.02], [side * 0.1, 0.05, 0.03], [side * 0.14, -0.2, 0.02]], 0.018, pickupMaterials.ink, 8);
      }
      tube(talisman, [[-0.1, 0.08, 0.025], [0, 0.15, 0.03], [0.09, 0.03, 0.03], [-0.04, -0.05, 0.03], [0.08, -0.15, 0.03]], 0.018, pickupMaterials.ink, 12);
      variants.talisman = talisman;

      const tape = new THREE.Group();
      const cassette = new THREE.Mesh(boxGeometry(0.48, 0.32, 0.11), pickupMaterials.tape);
      tape.add(cassette);
      for (const x of [-0.12, 0.12]) {
        const spool = new THREE.Mesh(new THREE.TorusGeometry(0.07, 0.018, 5, 10), pickupMaterials.tapeGlow);
        spool.position.set(x, 0.035, 0.065);
        tape.add(spool);
      }
      const windowPanel = new THREE.Mesh(boxGeometry(0.26, 0.1, 0.018), pickupMaterials.shell);
      windowPanel.position.set(0, 0.035, 0.066);
      tape.add(windowPanel);
      for (const x of [-0.205, 0.205]) {
        for (const y of [-0.13, 0.13]) {
          const rivet = new THREE.Mesh(new THREE.SphereGeometry(0.018, 7, 5), pickupMaterials.positive);
          rivet.position.set(x, y, 0.075);
          tape.add(rivet);
        }
      }
      variants.tape = tape;
      const pickupHalo = new THREE.Group();
      pickupHalo.position.y = -1.03;
      const haloColors = { battery: 0x4df58b, pill: 0x82dfff, talisman: 0xffd76c, tape: 0xb88cff };
      for (const [kind, color] of Object.entries(haloColors)) {
        const halo = new THREE.Mesh(
          new THREE.CircleGeometry(kind === "talisman" ? 0.48 : 0.38, 24),
          new THREE.MeshBasicMaterial({ color, transparent: true, opacity: 0.1, side: THREE.DoubleSide, depthWrite: false })
        );
        halo.rotation.x = -Math.PI / 2;
        halo.position.y = 0.012;
        halo.visible = kind === "battery";
        pickupHalo.add(halo);
        const ring = new THREE.Mesh(
          new THREE.TorusGeometry(kind === "talisman" ? 0.42 : 0.32, 0.018, 6, 24),
          new THREE.MeshBasicMaterial({ color, transparent: true, opacity: 0.76 })
        );
        ring.rotation.x = Math.PI / 2;
        ring.position.y = 0.028;
        ring.visible = kind === "battery";
        pickupHalo.add(ring);
        if (kind === "battery") pickupHalo.userData.activeHalo = [halo, ring];
      }
      mesh.add(pickupHalo);
      mesh.userData.halo = pickupHalo;
      for (const [kind, variant] of Object.entries(variants)) {
        variant.visible = kind === "battery";
        mesh.add(variant);
      }
      mesh.userData.noShadow = true;
      mesh.visible = false;
      this.scene.add(mesh);
      this.pickupPool.push({ mesh, variants, halo: pickupHalo, active: false, kind: "battery", lane: 1, z: 0, collected: false });
    }
    this.particleMat = new THREE.MeshBasicMaterial({ color: 0xa5eaff, transparent: true, opacity: 0.86 });
    for (let i = 0; i < 40; i += 1) {
      const mesh = new THREE.Mesh(new THREE.SphereGeometry(0.045, 5, 4), this.particleMat);
      mesh.userData.noShadow = true;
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

  createPostProcessing() {
    this.composer = new EffectComposer(this.renderer);
    this.composer.addPass(new RenderPass(this.scene, this.camera));
    this.bloomPass = new UnrealBloomPass(
      new THREE.Vector2(window.innerWidth, window.innerHeight),
      0.62,
      0.58,
      0.72
    );
    this.composer.addPass(this.bloomPass);
    this.filmPass = new ShaderPass(FilmLookShader);
    this.composer.addPass(this.filmPass);
  }

  refreshQuality(mode) {
    const high = mode === "cinematic";
    const size = high ? 1024 : 512;
    for (const textureSet of this.surfaceTextureSets || []) {
      for (const texture of Object.values(textureSet)) texture.dispose();
    }
    this.surfaceTextureSets = [];
    const mapSets = {
      floor: surfaceMaps(size, "floor", this.renderer),
      wall: surfaceMaps(size, "wall", this.renderer),
      ceiling: surfaceMaps(size, "ceiling", this.renderer),
      concrete: surfaceMaps(size, "concrete", this.renderer),
      metal: surfaceMaps(size, "metal", this.renderer),
      flesh: surfaceMaps(size, "flesh", this.renderer),
      cloth: surfaceMaps(size, "cloth", this.renderer),
      leather: surfaceMaps(size, "leather", this.renderer)
    };
    this.surfaceTextureSets.push(...Object.values(mapSets));
    for (const [kind, mat] of Object.entries(this.surfaceMaterials)) {
      const mapKind = kind === "cloth" || kind === "femaleCoat" ? "cloth" :
        kind === "leather" ? "leather" :
          kind === "flesh" || kind === "obstacleFlesh" || kind === "skin" ? "flesh" :
            kind === "rusty" || kind === "metal" ? "metal" :
              kind === "ceiling" ? "ceiling" :
                kind === "stone" ? "concrete" :
                  kind === "wall" ? "wall" : "floor";
      const maps = mapSets[mapKind];
      mat.map = maps.map;
      mat.bumpMap = maps.bumpMap;
      mat.roughnessMap = maps.roughnessMap;
      mat.needsUpdate = true;
    }
    this.renderer.shadowMap.enabled = high;
    this.flashlight.castShadow = high;
    this.flashlight.shadow.mapSize.set(high ? 1024 : 512, high ? 1024 : 512);
    this.flashlight.shadow.needsUpdate = true;
    this.scene.traverse(object => {
      if (!object.isMesh) return;
      object.castShadow = high && !object.userData.noShadow;
      object.receiveShadow = high;
    });
    this.rain.visible = high;
    if (this.composer) {
      this.bloomPass.enabled = high;
      this.filmPass.enabled = high;
    }
  }

  setCharacter(character) {
    this.character = character;
    const female = character === "female";
    this.playerCoat.color.setHex(female ? 0x704049 : 0x30475a);
    this.playerBaseTorso.visible = !female;
    this.femaleCoatMesh.visible = female;
    this.femaleBelt.visible = female;
    this.femaleBuckle.visible = female;
    this.femaleCoatDetails.visible = female;
    this.playerHair.visible = character !== "female";
    this.playerLongHair.visible = female;
    this.playerHairMaterial.color.setHex(female ? 0x624033 : 0x17171b);
    this.femaleHairShades[0].color.setHex(female ? 0x50342d : 0x21181b);
    this.femaleHairShades[1].color.setHex(female ? 0x704638 : 0x342126);
  }

  resize() {
    const width = window.innerWidth;
    const height = window.innerHeight;
    this.renderer.setPixelRatio(Math.min(window.devicePixelRatio || 1, this.quality === "power" ? 1 : CONFIG.dprMax));
    this.renderer.setSize(width, height, false);
    this.composer?.setPixelRatio(this.renderer.getPixelRatio());
    this.composer?.setSize(width, height);
    this.bloomPass?.setSize(width, height);
    this.camera.aspect = width / height;
    this.camera.updateProjectionMatrix();
  }

  setQuality(mode) {
    if (mode === this.quality) return;
    this.quality = mode;
    if (mode === "cinematic" && !this.composer) this.createPostProcessing();
    else if (mode === "power" && this.composer) {
      this.composer.dispose();
      this.composer = null;
      this.bloomPass = null;
      this.filmPass = null;
    }
    const cap = mode === "power" ? 1 : CONFIG.dprMax;
    this.renderer.setPixelRatio(Math.min(window.devicePixelRatio || 1, cap));
    this.renderer.setSize(window.innerWidth, window.innerHeight, false);
    this.composer?.setPixelRatio(this.renderer.getPixelRatio());
    this.composer?.setSize(window.innerWidth, window.innerHeight);
    this.bloomPass?.setSize(window.innerWidth, window.innerHeight);
    this.renderer.toneMappingExposure = mode === "cinematic" ? 1.9 : 1.7;
    this.renderer.setClearColor(mode === "cinematic" ? 0x08090d : 0x06070a);
    this.refreshQuality(mode);
  }

  setDifficulty(id) {
    this.difficulty = CONFIG.difficulties[id] || CONFIG.difficulties.normal;
    this.scene.fog.density = this.difficulty.fog;
    this.camera.fov = this.difficulty.fov;
    this.camera.updateProjectionMatrix();
    this.flashlight.angle = THREE.MathUtils.degToRad(id === "easy" ? 34 : id === "hard" ? 20 : 28);
    this.flashlight.distance = id === "easy" ? 54 : id === "hard" ? 27 : 42;
  }

  setPerspective(enabled) {
    const wasFirstPerson = this.firstPerson;
    this.firstPerson = enabled === true;
    if (wasFirstPerson && !this.firstPerson) {
      this.playerBody.children.forEach(child => { child.visible = true; });
      this.setCharacter(this.character);
    }
  }

  lookAtUpright(target) {
    this.camera.up.set(0, 1, 0);
    this.camera.rotation.set(0, 0, 0);
    this.camera.lookAt(target);
  }

  setBiome(index) {
    this.biomeIndex = ((index % CONFIG.biomes.length) + CONFIG.biomes.length) % CONFIG.biomes.length;
    const biome = CONFIG.biomes[this.biomeIndex];
    this.floorMat.color.setHex(biome.floor).multiplyScalar(1.48);
    this.wallMat.color.setHex(biome.wall).multiplyScalar(1.58);
    this.ceilingMat.color.setHex(0x736b67);
    const trimColors = [0x776b63, 0x796a55, 0x647078, 0x65756e, 0x7b625c, 0x627684];
    this.trimMat.color.setHex(trimColors[this.biomeIndex]);
    this.floorSeamMat.color.setHex(trimColors[this.biomeIndex]).multiplyScalar(0.78);
    this.laneMat.color.set(biome.accent);
    this.scene.fog.color.setHex(biome.fog);
    this.scene.background.setHex(biome.fog);
    this.ambient.color.setHex(0xc3d8e8);
    this.ambient.groundColor.setHex(0x403941);
    this.flashlight.color.set(this.biomeIndex === 3 ? 0xb9ffd7 : this.biomeIndex === 4 ? 0xffc19b : 0xdcecff);
    this.lamps.forEach((lamp, index) => {
      lamp.light.color.set(index === 1 ? 0xff394a : biome.lamp);
      lamp.bulb.material.color.set(index === 1 ? 0xff5d66 : biome.lamp);
    });
    this.biomeStructures.forEach(parts => {
      parts.forEach((realm, realmIndex) => { realm.visible = realmIndex === this.biomeIndex; });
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
    entry.fakeCue.visible = fake;
    entry.fakeAura.position.y = kind === "pit" ? 0.18 : 1.0;
    entry.fakeAura.scale.setScalar(kind === "pit" ? 1.1 : 0.84);
    return entry;
  }

  releaseObstacle(entry) {
    if (!entry || !entry.active) return;
    entry.active = false;
    entry.root.visible = false;
    entry.fakeAura.visible = false;
    entry.fakeCue.visible = false;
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
    for (const [variant, object] of Object.entries(entry.variants)) object.visible = variant === kind;
    for (let index = 0; index < entry.halo.children.length; index += 2) {
      const visible = entry.halo.children[index].material.color.getHex() === ({
        battery: 0x4df58b, pill: 0x82dfff, talisman: 0xffd76c, tape: 0xb88cff
      }[kind]);
      entry.halo.children[index].visible = visible;
      entry.halo.children[index + 1].visible = visible;
    }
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
    this.scene.fog.density = this.blackout ? this.difficulty.fog * 1.3 : this.difficulty.fog * (1 + (100 - state.san) / 100 * 0.16);
    const segmentOffset = state.distance % CONFIG.segmentLength;
    this.segments.forEach((segment, index) => {
      segment.group.position.z = state.distance - segmentOffset + (index - 2) * CONFIG.segmentLength;
      segment.group.visible = true;
    });
    this.player.position.set(this.playerX, this.playerY, state.distance);
    this.playerBody.rotation.z = state.sliding ? -0.28 : Math.sin(this.time * 9) * 0.022;
    this.playerBody.scale.y = (state.sliding ? 0.58 : 1) * 1.12;
    this.playerHead.rotation.x = Math.sin(this.time * 3.1) * (this.isTitle ? 0.035 : 0.03);
    this.playerHead.rotation.y = this.isTitle ? Math.sin(this.time * 1.7) * 0.28 + Math.sin(this.time * 3.4) * 0.08 : Math.sin(this.time * 1.2) * 0.035;
    this.playerHair.rotation.z = Math.sin(this.time * 1.6) * 0.025;
    this.playerLongHair.rotation.z = Math.sin(this.time * 1.5) * 0.045;
    this.hairStrands.forEach((strand, index) => {
      const delay = this.time * 8.5 - index * 0.17;
      strand.rotation.x = Math.sin(delay) * 0.035;
      strand.rotation.z = Math.sin(delay * 0.72) * 0.075;
    });
    this.playerArms.forEach((arm, index) => {
      const gaitRate = this.isTitle ? 2.2 : 13;
      const gaitAmount = this.isTitle ? 0.035 : state.sliding ? 0.06 : 0.22;
      arm.position.set(index === 0 ? -0.34 : 0.34, this.firstPerson && !this.isTitle ? 1.84 : 1.48, this.firstPerson && !this.isTitle ? 0.34 : 0.025);
      arm.rotation.x = this.firstPerson && !this.isTitle
        ? -0.62 + Math.sin(this.time * gaitRate + index * Math.PI) * 0.035
        : Math.sin(this.time * gaitRate + index * Math.PI) * gaitAmount;
      arm.rotation.z = (index === 0 ? 1 : -1) * (this.isTitle ? 0.045 + Math.sin(this.time * 1.8 + index) * 0.025 :
        this.firstPerson ? 0.04 + Math.sin(this.time * gaitRate + index * Math.PI) * 0.035 :
          0.12 + Math.sin(this.time * gaitRate + index * Math.PI) * 0.14);
    });
    this.playerLegs.forEach((leg, index) => {
      leg.rotation.x = this.isTitle ? Math.sin(this.time * 1.4 + index * Math.PI) * 0.012 :
        Math.sin(this.time * 13 + index * Math.PI) * (state.sliding ? 0.04 : 0.32);
    });
    this.monsterLimbs.forEach(({ limb, phase }) => {
      limb.rotation.x = Math.sin(this.time * (this.isTitle ? 1.7 : 6.5) + phase) * (this.isTitle ? 0.045 : 0.14);
      limb.rotation.z = Math.cos(this.time * (this.isTitle ? 1.2 : 4.2) + phase) * (this.isTitle ? 0.025 : 0.08);
    });
    this.player.visible = true;
    const firstPersonGameplay = this.firstPerson && !this.isTitle;
    if (firstPersonGameplay) {
      this.playerBody.children.forEach(child => {
        child.visible = this.playerArms.includes(child);
      });
    }
    const revealMonster = state.mode === "qte" || state.jumpscareTimer > 0;
    const showMonster = this.isTitle || revealMonster || state.mode === "playing" && !this.firstPerson;
    this.monster.visible = showMonster;
    this.monster.scale.setScalar(this.isTitle ? 0.76 : revealMonster ? 0.95 : 0.7);
    this.titleStage.visible = this.isTitle;
    if (this.isTitle) {
      this.player.position.set(-1.32 + Math.sin(this.time * 1.1) * 0.035, -0.04 + Math.sin(this.time * 1.25) * 0.015, 2.1);
      this.player.rotation.y = Math.PI;
      this.monster.position.set(1.12 + Math.sin(this.time * 0.9) * 0.04, 0.02, 5.65);
      this.titleGaze.visible = false;
      this.titleGaze.scale.y = 1 + Math.sin(this.time * 1.45) * 0.012;
      this.titleEyeLight.intensity = 0;
      this.camera.position.set(-0.05 + Math.sin(this.time * 0.65) * 0.045, 1.58 + Math.cos(this.time * 0.9) * 0.025, -1.52);
      this.lookAtUpright(new THREE.Vector3(0.12, 1.38, 2.65));
    } else {
      this.player.position.set(this.playerX, this.playerY, state.distance);
      this.player.rotation.y = 0;
      const revealZ = state.mode === "qte" || state.jumpscareTimer > 0;
      const monsterLane = this.playerX < -1.1 ? 1 : this.playerX > 1.1 ? 1 : 2;
      const monsterX = revealZ
        ? this.playerX + (this.playerX < 0.1 ? 1.35 : -1.35)
        : CONFIG.lanes[monsterLane];
      const monsterZ = revealZ
        ? state.distance + (this.firstPerson ? 1.8 : -2.3)
        : state.distance - (state.mode === "playing" ? state.monsterDistance : Math.max(8.8, state.monsterDistance + 3.4));
      this.monster.position.set(
        monsterX,
        Math.abs(Math.sin(this.time * 7)) * 0.08,
        monsterZ
      );
      if (this.firstPerson) {
        const eyeHeight = state.sliding ? 1.04 : 1.68;
        this.camera.position.set(
          this.playerX + Math.sin(this.time * 5.2) * state.shake,
          eyeHeight + this.playerY + (state.sliding ? 0 : Math.sin(this.time * 13) * 0.018),
          state.distance + 0.12
        );
        this.lookAtUpright(new THREE.Vector3(
          this.playerX + Math.sin(this.time * 4.5) * 0.08,
          (state.sliding ? 0.38 : 0.62) + this.playerY * 0.12,
          state.distance + 18
        ));
      } else {
        this.camera.position.set(this.playerX + 1.05 + Math.sin(this.time * 5.2) * state.shake, 3.3 + this.playerY * 0.22 + Math.sin(this.time * 8) * (0.04 + state.shake), state.distance - 9);
        this.lookAtUpright(new THREE.Vector3(this.playerX + 0.18, 1.38 + this.playerY * 0.12, state.distance + 11));
      }
    }
    this.monster.rotation.y = Math.PI + Math.sin(this.time * 1.4) * 0.16;
    this.monsterGlow.intensity = (this.isTitle ? 0.58 : showMonster ? 0.42 : 0.12) + (state.danger || 0) * 0.14;
    const lowSanity = Math.max(0, (40 - state.san) / 40);
    this.camera.fov = (this.isTitle ? 50 : this.difficulty.fov + (this.firstPerson ? 10 : 0) + lowSanity * Math.sin(this.time * 3.8) * 3.8) + this.strobe * 8;
    this.camera.updateProjectionMatrix();
    const torchSway = state.sliding ? 0.7 : 1;
    if (this.isTitle) {
      const lookAround = Math.sin(this.time * 1.7) * 0.52;
      this.flashlight.position.set(this.player.position.x - 0.63 + lookAround * 0.3, 0.68, this.player.position.z + 0.02);
      this.flashlightTarget.position.set(this.player.position.x + lookAround * 0.5, 0.22, this.player.position.z + 15);
      this.flashlightProp.rotation.x = 0;
    } else if (this.firstPerson) {
      const torchSwayX = Math.sin(this.time * 8) * 0.025;
      const torchX = this.playerX + 0.62 + torchSwayX;
      const torchY = (state.sliding ? 0.75 : 1.13) + this.playerY;
      this.flashlight.position.set(torchX, torchY, state.distance + 0.68);
      this.flashlightTarget.position.set(
        torchX + Math.sin(this.time * 4.5) * 0.22,
        torchY - 0.3 + Math.cos(this.time * 5.4) * 0.1,
        state.distance + 24
      );
      this.flashlightProp.rotation.x = 0.55;
    } else {
      this.flashlight.position.set(this.playerX + 0.32 + Math.sin(this.time * 8) * 0.04, 1.28 * torchSway + this.playerY, state.distance + 0.4);
      this.flashlightTarget.position.set(this.playerX + Math.sin(this.time * 4.5) * 0.28, 1 + Math.cos(this.time * 5.4) * 0.13, state.distance + 22);
      this.flashlightProp.rotation.x = 0;
    }
    const sanityFlicker = state.san < 38 && Math.sin(this.time * 21) > 0.84 ? 0.37 : 1;
    this.flashlight.intensity = (state.flashlightIntensity || 78) * sanityFlicker + this.strobe * 95;
    this.playerFill.position.set(
      this.isTitle ? this.player.position.x + 0.12 : this.playerX,
      this.isTitle ? 1.62 : 1.7 + this.playerY,
      this.isTitle ? 0.12 : state.distance + 0.9
    );
    this.playerFill.intensity = this.isTitle || !this.blackout ? 5.2 : 1.6;
    this.playerFill.visible = true;
    this.playerRim.position.set(
      this.isTitle ? this.player.position.x + 0.2 : this.playerX + 0.24,
      1.7 + this.playerY,
      this.isTitle ? this.player.position.z + 0.42 : state.distance + 0.32
    );
    this.playerRim.intensity = this.isTitle || !this.blackout ? 3.4 : 1.2;
    this.monsterFill.position.set(
      this.monster.position.x - 0.25,
      1.8 + this.monster.position.y,
      this.monster.position.z + (this.isTitle ? -0.42 : 0.36)
    );
    this.monsterFill.intensity = this.isTitle ? 1.5 : !this.blackout ? 2.1 : 0.85;
    this.monsterFill.visible = showMonster;
    this.monsterRim.position.set(
      this.monster.position.x + 0.42,
      2.5 + this.monster.position.y,
      this.monster.position.z + (this.isTitle ? 0.55 : -0.45)
    );
    this.monsterRim.intensity = this.isTitle ? 2.15 : (this.blackout ? 0.7 : 1.8);
    this.monsterRim.visible = showMonster;
    for (const mote of this.dustMotes) {
      mote.position.set(
        mote.userData.baseX + Math.sin(this.time * 0.7 + mote.userData.phase) * 0.3,
        mote.userData.baseY + Math.sin(this.time * 0.85 + mote.userData.phase) * 0.16,
        (this.isTitle ? 0 : state.distance) + mote.userData.baseZ
      );
      mote.visible = !this.blackout || this.time % 0.42 < 0.09;
    }
    if (this.quality === "cinematic") {
      const rainOrigin = this.isTitle ? 0 : state.distance;
      for (let i = 0; i < 48; i += 1) {
        const phase = (this.time * 8.5 + i * 0.73) % 25;
        const x = Math.sin(i * 19.17) * 4.8;
        const y = 5.2 - phase * 0.2;
        const z = rainOrigin + 1 + (i * 7.31) % 24;
        const offset = i * 6;
        this.rainPositions[offset] = x;
        this.rainPositions[offset + 1] = y;
        this.rainPositions[offset + 2] = z;
        this.rainPositions[offset + 3] = x - 0.055;
        this.rainPositions[offset + 4] = y - 0.28;
        this.rainPositions[offset + 5] = z + 0.09;
      }
      this.rainGeometry.attributes.position.needsUpdate = true;
    }
    this.ambientFlash.position.set(0, 1.4, state.distance + 3);
    this.ambientFlash.intensity = this.strobe * 8;
    this.lamps.forEach((lamp, index) => {
      lamp.light.position.z = state.distance - (state.distance % 18) + lamp.zOffset;
      lamp.fixture.position.z = lamp.light.position.z;
      const wave = Math.sin(this.time * 8.6 + lamp.phase) * Math.sin(this.time * 23.4 + lamp.phase * 2);
      let flicker = wave > 0.78 ? 0.16 : wave > 0.62 ? 1.36 : wave > 0.48 ? 0.61 : 1;
      if (this.biomeIndex === 5 && index === 1) flicker = 0.42 + Math.sin(this.time * 8.5) * 0.45;
      if (this.blackout) flicker = Math.sin(this.time * 39 + lamp.phase) > 0.96 ? 0.35 : 0.018;
      lamp.light.intensity = (4.4 * flicker + this.strobe * 2.4);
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
      entry.root.position.z = entry.z;
      const activeMesh = entry.meshes[entry.kind];
      if (activeMesh && entry.kind === "noose") activeMesh.rotation.z = Math.sin(this.time * 2.8 + entry.z) * 0.08;
      if (entry.fake) entry.fakeAura.rotation.y += dt * 1.5;
    }
    for (const entry of this.pickupPool) {
      if (!entry.active) continue;
      entry.mesh.rotation.y += dt * 1.8;
      entry.halo.rotation.y -= dt * 0.5;
      entry.halo.children.forEach(child => {
        child.material.opacity = child.geometry.type === "CircleGeometry"
          ? 0.08 + (Math.sin(this.time * 4 + entry.z) + 1) * 0.06
          : 0.62 + (Math.sin(this.time * 4 + entry.z) + 1) * 0.16;
      });
      if (entry.variants.talisman.visible) entry.variants.talisman.userData.ring.rotation.z += dt * 2.4;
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
    if (this.quality === "cinematic" && this.composer) {
      this.filmPass.uniforms.uTime.value = this.time;
      this.composer.render(dt);
    } else {
      this.renderer.render(this.scene, this.camera);
    }
  }

  showTitle() {
    this.isTitle = true;
    this.player.visible = true;
    this.playerBody.children.forEach(child => { child.visible = true; });
    this.setCharacter(this.character);
    this.monster.visible = false;
    this.monsterFill.visible = false;
    this.monsterRim.visible = false;
    this.titleStage.visible = true;
    this.segments.forEach(segment => { segment.group.visible = true; });
    this.camera.fov = 50;
    this.camera.position.set(-0.12, 1.58, -1.52);
    this.lookAtUpright(new THREE.Vector3(0.2, 1.46, 2.4));
  }

  startRun() {
    this.isTitle = false;
    this.titleStage.visible = false;
    this.segments.forEach(segment => { segment.group.visible = true; });
    for (const entry of this.obstaclePool) this.releaseObstacle(entry);
    for (const entry of this.pickupPool) this.releasePickup(entry);
    this.blackout = false;
  }

  dispose() {
    window.removeEventListener("resize", this.onResize);
    this.composer?.dispose();
    for (const textureSet of this.surfaceTextureSets) {
      for (const texture of Object.values(textureSet)) texture.dispose();
    }
    for (const texture of this.obstacleCueTextures) texture.dispose();
    this.renderer.dispose();
    this.scene.traverse(object => {
      if (object.geometry && !Object.values(shared).includes(object.geometry)) object.geometry.dispose();
    });
  }
}
