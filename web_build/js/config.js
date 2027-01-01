export const CONFIG = Object.freeze({
  lanes: [-2.2, 0, 2.2],
  corridorWidth: 9.2,
  segmentLength: 12,
  segmentCount: 9,
  fixedStep: 1 / 60,
  maxFrame: 0.05,
  maxSteps: 3,
  inputBufferMs: 150,
  firstPortal: 165,
  portalInterval: 210,
  portalClearDistance: 18,
  portalProtection: 1.2,
  jumpVelocity: 12.6,
  gravity: 34,
  slideDuration: 0.64,
  slideHeight: 0.72,
  standHeight: 1.75,
  sanMax: 100,
  sanDrain: 3.2,
  speedDrain: 1.8,
  dangerDrain: 2.2,
  qteDuration: 2.2,
  qteTaps: 5,
  qteScore: 500,
  strobeStart: 34,
  strobeMax: 100,
  strobeGain: 34,
  strobeNearMiss: 6,
  strobeRange: 32,
  strobeInvulnerability: 1.05,
  scorePerMeter: 10,
  maxLeaderboard: 10,
  storagePrefix: "nc_stitch_hunt_",
  dprMax: 1.5,
  obstacleHintDistance: 34,
  difficulties: {
    easy: { hp: 3, baseSpeed: 16.8, maxSpeed: 30.5, ramp: 0.0095, laneSpeed: 27, sanMultiplier: 0.7, fakeObstacleMultiplier: 0.1, scoreMultiplier: 1, obstacleSpacing: 2.8, fog: 0.006, fov: 66 },
    normal: { hp: 2, baseSpeed: 15.5, maxSpeed: 34.5, ramp: 0.0135, laneSpeed: 24, sanMultiplier: 1, fakeObstacleMultiplier: 0.16, scoreMultiplier: 1.25, obstacleSpacing: 2.2, fog: 0.009, fov: 62 },
    hard: { hp: 1, baseSpeed: 18, maxSpeed: 39, ramp: 0.0185, laneSpeed: 25, sanMultiplier: 1.42, fakeObstacleMultiplier: 0.22, scoreMultiplier: 1.75, obstacleSpacing: 1.8, fog: 0.012, fov: 58 }
  },
  biomes: [
    { id: "slaughter", hue: "#5b1d25", fog: 0x170b11, floor: 0x292126, wall: 0x33262b, lamp: 0xff7c72, accent: "#d83e44" },
    { id: "puppet", hue: "#80613c", fog: 0x18131a, floor: 0x29232a, wall: 0x302a31, lamp: 0xe7bd7b, accent: "#c49866" },
    { id: "mirror", hue: "#3d8bb4", fog: 0x07121d, floor: 0x16232e, wall: 0x1b2b39, lamp: 0x70d9ff, accent: "#66c2f5" },
    { id: "morgue", hue: "#4b9d7a", fog: 0x0b1915, floor: 0x1d302a, wall: 0x263833, lamp: 0x73edb4, accent: "#52eaac" },
    { id: "chapel", hue: "#bc613d", fog: 0x1b0d0e, floor: 0x302326, wall: 0x2d1f22, lamp: 0xff9a5c, accent: "#f68042" },
    { id: "lab", hue: "#3275ad", fog: 0x07121d, floor: 0x172b3b, wall: 0x1d3042, lamp: 0x55bbff, accent: "#4ca8ff" }
  ],
  buffs: [
    { id: "overload", title: "buff_overload", description: "buff_overload_desc", color: "#59d9ff" },
    { id: "adrenaline", title: "buff_adrenaline", description: "buff_adrenaline_desc", color: "#ffc64e" },
    { id: "mindaegis", title: "buff_mindaegis", description: "buff_mindaegis_desc", color: "#80f2ba" },
    { id: "bloodpact", title: "buff_bloodpact", description: "buff_bloodpact_desc", color: "#f64e5c" },
    { id: "secondwind", title: "buff_secondwind", description: "buff_secondwind_desc", color: "#d48aff" }
  ],
  lore: [
    { id: "lore_01", title: "lore_01_title", body: "lore_01_body" },
    { id: "lore_02", title: "lore_02_title", body: "lore_02_body" },
    { id: "lore_03", title: "lore_03_title", body: "lore_03_body" },
    { id: "lore_04", title: "lore_04_title", body: "lore_04_body" },
    { id: "lore_05", title: "lore_05_title", body: "lore_05_body" },
    { id: "lore_06", title: "lore_06_title", body: "lore_06_body" }
  ]
});

export const NPC_RECORDS = [
  { name: "HEADLESS CORONER", difficulty: "hard", distance: 920, score: 18600, npc: true },
  { name: "SUBJECT-09", difficulty: "hard", distance: 685, score: 13200, npc: true },
  { name: "ABYSS DIVER", difficulty: "normal", distance: 510, score: 8450, npc: true },
  { name: "DOLLMAKER", difficulty: "normal", distance: 340, score: 5120, npc: true },
  { name: "LOST WATCHMAN", difficulty: "easy", distance: 195, score: 2480, npc: true }
];
