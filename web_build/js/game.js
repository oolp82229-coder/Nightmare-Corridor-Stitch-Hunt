import { CONFIG } from "./config.js?v=6";

const rand = (min, max) => min + Math.random() * (max - min);
const clamp = (value, min, max) => Math.min(max, Math.max(min, value));

export class Game {
  constructor({ world, audio, ui, storage, locale }) {
    this.world = world;
    this.audio = audio;
    this.ui = ui;
    this.storage = storage;
    this.locale = locale;
    this.mode = "title";
    this.difficulty = CONFIG.difficulties[storage.data.difficulty] ? storage.data.difficulty : "normal";
    this.character = ["male", "female"].includes(storage.data.character) ? storage.data.character : "male";
    this.biomeIndex = 0;
    this.accumulator = 0;
    this.nextPortal = CONFIG.firstPortal;
    this.nextWave = 34;
    this.waveCount = 0;
    this.obstacles = [];
    this.pickups = [];
    this.eventCooldown = 26;
    this.eventTimer = 0;
    this.invertCooldown = 8;
    this.monsterDistance = 5.4;
    this.monsterStunTimer = 0;
    this.flashAlpha = 0;
    this.jumpscareCooldown = 14;
    this.shake = 0;
    this.qteTimer = 0;
    this.qteCount = 0;
    this.qteUses = 0;
    this.riftChoices = [];
    this.state = this.createState();
    this.world.showTitle();
    this.world.setCharacter(this.character);
    this.world.setDifficulty(this.difficulty);
    this.world.update(0, this.worldState());
  }
  createState() {
    return {
      mode: this.mode,
      difficulty: this.difficulty,
      character: this.character,
      hp: 2,
      maxHp: 2,
      score: 0,
      distance: 0,
      bestScore: this.storage.data.bestScore,
      bestDistance: this.storage.data.bestDistance,
      speed: CONFIG.difficulties[this.difficulty].baseSpeed,
      san: 100,
      battery: CONFIG.strobeStart,
      biomeIndex: 0,
      lane: 1,
      playerX: 0,
      playerY: 0,
      velocityY: 0,
      jumpBuffer: 0,
      sliding: false,
      slideTimer: 0,
      wardTimer: 0,
      wardMax: 5,
      invulnerable: 0,
      invertTimer: 0,
      invertWarnTimer: 0,
      event: null,
      eventLane: 0,
      portalTimer: 0,
      portals: 0,
      strobes: 0,
      monsterDistance: 5.4,
      danger: 0,
      strobeFlash: 0,
      flashlightIntensity: 74,
      shake: 0,
      adrenaline: 1,
      buffStrobeRange: 0,
      buffStrobeRefund: 0,
      buffMindAegis: 0,
      buffScoreMultiplier: 1,
      flashAlpha: 0,
      jumpscareTimer: 0,
      riftVisible: false,
      nextPortal: CONFIG.firstPortal,
      obstacleHint: null
    };
  }
  worldState() {
    return { ...this.state, mode: this.mode, nextPortal: this.nextPortal, riftVisible: this.nextPortal - this.state.distance < 88 };
  }
  selectCharacter(character) {
    if (!["male", "female"].includes(character)) return;
    this.character = character;
    this.state.character = character;
    this.storage.setCharacter(character);
    this.world.setCharacter(character);
    this.audio.play("ui");
  }
  selectDifficulty(difficulty) {
    if (!CONFIG.difficulties[difficulty]) return;
    this.difficulty = difficulty;
    this.state.difficulty = difficulty;
    this.storage.setDifficulty(difficulty);
    this.world.setDifficulty(difficulty);
    this.audio.play("ui");
  }
  async start() {
    this.ui.clearNotifications();
    await this.audio.unlock();
    this.audio.setTrack("game", 1.15);
    this.audio.play("impact", 0.36);
    this.newRun();
  }
  newRun() {
    this.state = this.createState();
    this.mode = "playing";
    this.state.mode = "playing";
    const config = CONFIG.difficulties[this.difficulty];
    this.state.maxHp = config.hp;
    this.state.hp = config.hp;
    this.state.speed = config.baseSpeed;
    this.state.flashlightIntensity = this.difficulty === "easy" ? 92 : this.difficulty === "hard" ? 84 : 88;
    this.qteUses = this.difficulty === "hard" ? 0 : 2;
    this.accumulator = 0;
    this.nextPortal = CONFIG.firstPortal;
    this.nextWave = 34;
    this.waveCount = 0;
    this.eventCooldown = rand(22, 30);
    this.jumpscareCooldown = this.difficulty === "hard" ? 9 : 14;
    this.state.jumpscareTimer = 0;
    this.eventTimer = 0;
    this.invertCooldown = config.invertCooldown || 12;
    this.monsterDistance = this.difficulty === "easy" ? 6.2 : 5.4;
    this.monsterStunTimer = 0;
    this.obstacles.length = 0;
    this.pickups.length = 0;
    this.world.startRun();
    this.world.setCharacter(this.character);
    this.world.setDifficulty(this.difficulty);
    this.world.setBiome(0);
    this.world.setBlackout(false);
    this.ui.setMode("playing");
    this.ui.updateLeaderboard();
    this.audio.setTrack("game", 0.8);
  }
  returnToTitle() {
    this.endEvent();
    this.mode = "title";
    this.state.mode = "title";
    this.state.score = 0;
    this.state.distance = 0;
    this.state.san = 100;
    this.state.battery = CONFIG.strobeStart;
    this.state.lane = 1;
    this.state.playerX = 0;
    this.state.playerY = 0;
    this.state.portalTimer = 0;
    this.state.event = null;
    this.accumulator = 0;
    this.world.startRun();
    this.world.showTitle();
    this.audio.setTrack("title", 1.1);
    this.ui.setMode("title");
  }
  setMode(mode) {
    this.mode = mode;
    this.state.mode = mode;
    this.ui.setMode(mode);
  }
  handle(action) {
    if (this.mode === "qte") {
      if (action === "qte_tap" || ["left", "right", "jump", "slide", "strobe", "confirm"].includes(action)) this.qteTap();
      return;
    }
    if (this.mode === "rift") {
      const index = Number(action.at(-1)) - 1;
      if (["choice1", "choice2", "choice3"].includes(action)) this.pickBuff(index);
      return;
    }
    if (this.mode === "title") {
      if (action === "confirm") this.start();
      return;
    }
    if (this.mode === "gameover") {
      if (action === "confirm") this.start();
      if (action === "escape") this.returnToTitle();
      return;
    }
    if (this.mode === "paused") {
      if (action === "escape" || action === "pause" || action === "confirm") this.resume();
      return;
    }
    if (this.mode !== "playing") return;
    if (action === "left" || action === "right") {
      const direction = action === "left" ? -1 : 1;
      this.state.lane = clamp(this.state.lane + direction * (this.state.invertTimer > 0 ? -1 : 1), 0, 2);
      this.audio.play("move", 0.58, 0.85);
      this.vibrate(8);
    } else if (action === "jump") {
      if (this.state.playerY <= 0.02) {
        this.state.velocityY = CONFIG.jumpVelocity;
        this.state.sliding = false;
        this.state.slideTimer = 0;
        this.audio.play("jump");
        this.vibrate(12);
      } else {
        this.state.jumpBuffer = CONFIG.inputBufferMs / 1000;
      }
    } else if (action === "slide") {
      if (this.state.playerY > 0.05) {
        this.state.velocityY = Math.min(this.state.velocityY, -26);
        this.state.sliding = true;
      } else {
        this.state.sliding = true;
        this.state.slideTimer = CONFIG.slideDuration;
      }
      this.audio.play("slide");
      this.vibrate(10);
    } else if (action === "strobe") {
      this.useStrobe();
    } else if (action === "escape" || action === "pause") {
      this.pause();
    }
  }
  pause() {
    if (this.mode !== "playing") return;
    this.setMode("paused");
    this.audio.setPaused(true);
  }
  resume() {
    if (this.mode !== "paused") return;
    this.setMode("playing");
    this.audio.setPaused(false);
  }
  beginQte() {
    this.qteTimer = CONFIG.qteDuration;
    this.qteCount = 0;
    if (this.qteUses > 0) this.qteUses -= 1;
    this.setMode("qte");
    this.ui.updateQte(this.qteTimer, 0);
    this.audio.play("impact", 0.9, 0.8);
  }
  qteTap() {
    if (this.mode !== "qte") return;
    this.qteCount += 1;
    this.audio.play("qte", 0.8, 0.92 + this.qteCount * 0.06);
    this.ui.updateQte(this.qteTimer, Math.min(1, this.qteCount / CONFIG.qteTaps));
    if (this.qteCount >= CONFIG.qteTaps) {
      if (this.state.hp <= 0) this.state.hp = 1;
      this.state.score += CONFIG.qteScore * CONFIG.difficulties[this.difficulty].scoreMultiplier * this.state.buffScoreMultiplier;
      this.state.san = clamp(this.state.san + 18, 0, CONFIG.sanMax);
      this.state.invulnerable = 1.6;
      this.monsterStunTimer = 4.6;
      this.state.monsterDistance = Math.max(this.state.monsterDistance, 5);
      this.world.clearAhead(this.state.distance, 15);
      this.ui.showToast(this.locale.t("qte_success"), "#ffe274");
      this.audio.play("strobe", 0.68);
      this.vibrate(75);
      this.setMode("playing");
    }
  }
  pickBuff(index) {
    if (this.mode !== "rift" || !this.riftChoices[index]) return;
    const buff = this.riftChoices[index];
    switch (buff.id) {
      case "overload":
        this.state.buffStrobeRange += 18;
        this.state.buffStrobeRefund += 6;
        break;
      case "adrenaline":
        this.state.adrenaline = Math.min(1.75, this.state.adrenaline + 0.25);
        this.state.san = clamp(this.state.san + 15, 0, 100);
        break;
      case "mindaegis":
        this.state.buffMindAegis += 1;
        this.state.san = clamp(this.state.san + 20, 0, 100);
        break;
      case "bloodpact":
        this.state.buffScoreMultiplier += 0.35;
        this.state.battery = Math.min(100, this.state.battery + 25);
        break;
      case "secondwind":
        if (this.state.hp < this.state.maxHp) this.state.hp += 1;
        else {
          this.state.wardMax = 6;
          this.state.wardTimer = 6;
        }
        break;
      default:
        return;
    }
    this.ui.showToast(`★ ${this.locale.t(buff.title)}`, buff.color);
    this.setMode("playing");
    this.audio.play("pickup");
  }
  useStrobe() {
    if (this.mode !== "playing" || this.state.battery < 99.9) return;
    this.state.battery = 0;
    this.state.strobes += 1;
    this.state.san = clamp(this.state.san + 10, 0, 100);
    this.state.invertTimer = 0;
    this.state.invertWarnTimer = 0;
    this.state.invulnerable = Math.max(this.state.invulnerable, CONFIG.strobeInvulnerability);
    this.state.strobeFlash = 1;
    this.monsterStunTimer = 4.2;
    this.monsterDistance = Math.max(this.monsterDistance, 7.2);
    this.state.flashAlpha = 0.9;
    this.world.burst({ x: this.state.playerX, y: 1.4, z: this.state.distance + 4 }, 35);
    let cleared = 0;
    for (const obstacle of this.obstacles) {
      if (obstacle.active && obstacle.z >= this.state.distance - 2 && obstacle.z <= this.state.distance + CONFIG.strobeRange + this.state.buffStrobeRange) {
        obstacle.active = false;
        this.world.releaseObstacle(obstacle);
        cleared += 1;
      }
    }
    if (cleared) {
      this.state.score += cleared * 150 * this.multiplier();
      this.state.battery = Math.min(100, this.state.battery + cleared * this.state.buffStrobeRefund);
    }
    this.ui.showToast(this.locale.t("strobe_toast"), "#8ceaff");
    this.audio.play("strobe", 0.95);
    this.vibrate(80);
  }
  vibrate(duration) {
    if (this.storage.data.settings.vibration && navigator.vibrate) navigator.vibrate(duration);
  }
  multiplier() {
    const difficulty = CONFIG.difficulties[this.difficulty];
    return difficulty.scoreMultiplier * this.state.buffScoreMultiplier * (this.state.event === "blackout" ? 2 : 1);
  }
  spawnWave(z) {
    this.waveCount += 1;
    const locked = this.state.event === "bloodhand" ? this.state.eventLane : -1;
    let safeLane = (this.waveCount + this.biomeIndex) % CONFIG.lanes.length;
    if (safeLane === locked) safeLane = (safeLane + 1) % CONFIG.lanes.length;
    const blockedCount = locked >= 0 || this.difficulty === "easy" ? 1 :
      this.difficulty === "hard" ? (this.waveCount % 3 === 0 ? 2 : 1) :
        (this.waveCount % 5 === 0 ? 2 : 1);
    const obstacleKinds = ["barricade", "guillotine", "noose", "pit", "zombie"];
    const kind = obstacleKinds[(this.waveCount - 1 + this.biomeIndex) % obstacleKinds.length];
    const available = CONFIG.lanes.map((_, lane) => lane)
      .filter(lane => lane !== safeLane && lane !== locked)
      .slice(0, blockedCount);
    for (const lane of available) {
      const entry = this.world.spawnObstacle(kind, lane, z);
      if (entry) this.obstacles.push(entry);
    }
    const fakeChance = Math.min(0.85, (0.28 + (1 - this.state.san / 60) * 0.42) *
      CONFIG.difficulties[this.difficulty].fakeObstacleMultiplier);
    if (this.state.san < 60 && Math.random() < fakeChance) {
      const fake = this.world.spawnObstacle(kind, safeLane, z, true);
      if (fake) this.obstacles.push(fake);
    }
    if (this.waveCount % 7 === 3) {
      const tape = this.world.spawnPickup("tape", safeLane, z + 4.5);
      if (tape) this.pickups.push(tape);
    } else if (Math.random() < 0.78) {
      const kind = this.state.san < 62 && Math.random() < 0.62 ? (Math.random() < 0.3 ? "talisman" : "pill") :
        this.state.battery < 85 && Math.random() < 0.65 ? "battery" :
          ["pill", "talisman", "battery"][Math.floor(Math.random() * 3)];
      const pickup = this.world.spawnPickup(kind, safeLane, z + (Math.random() < 0.5 ? 4 : -4));
      if (pickup) this.pickups.push(pickup);
    }
    return Math.max(12, this.state.speed * 0.84 * CONFIG.difficulties[this.difficulty].obstacleSpacing + rand(2.2, 5.8));
  }
  triggerEvent() {
    const events = ["blackout", "bloodhand", "whispers"];
    this.state.event = events[Math.floor(Math.random() * events.length)];
    this.eventTimer = this.state.event === "blackout" ? 5 : this.state.event === "bloodhand" ? 5.5 : 6;
    if (this.state.event === "bloodhand") {
      const options = [0, 1, 2].filter(lane => lane !== this.state.lane);
      this.state.eventLane = options[Math.floor(Math.random() * options.length)];
      const eventEnd = this.state.distance + this.state.speed * this.eventTimer + 8;
      let hazardZ = Math.floor((this.state.distance + 4.5) / 9) * 9 + 4.5;
      if (hazardZ < this.state.distance + 3) hazardZ += 9;
      while (hazardZ < eventEnd) {
        const hands = this.world.spawnObstacle("bloodhand", this.state.eventLane, hazardZ);
        if (hands) this.obstacles.push(hands);
        hazardZ += 24;
      }
    }
    this.world.setBlackout(this.state.event === "blackout");
    if (this.state.event === "whispers") this.audio.play("whisper", 0.75);
    else this.audio.play("impact", 0.7);
    this.eventCooldown = rand(24, 34);
  }
  endEvent() {
    this.state.event = null;
    this.state.eventLane = -1;
    this.world.setBlackout(false);
  }
  crossPortal() {
    this.state.portals += 1;
    this.biomeIndex = (this.biomeIndex + 1) % CONFIG.biomes.length;
    this.state.biomeIndex = this.biomeIndex;
    this.world.setBiome(this.biomeIndex);
    this.nextPortal += CONFIG.portalInterval;
    this.state.nextPortal = this.nextPortal;
    this.state.portalTimer = 3;
    this.state.invulnerable = Math.max(this.state.invulnerable, CONFIG.portalProtection);
    this.state.score += 250 * this.multiplier();
    this.world.clearAhead(this.state.distance, CONFIG.portalClearDistance);
    this.nextWave = Math.max(this.nextWave, this.state.distance + CONFIG.portalClearDistance + 4);
    this.obstacles = this.obstacles.filter(item => item.active);
    this.pickups = this.pickups.filter(item => item.active);
    this.world.burst({ x: 0, y: 2.4, z: this.state.distance + 3 }, 30, 0xb77bff);
    this.audio.play("portal", 0.86);
    this.riftChoices = [...CONFIG.buffs].sort(() => Math.random() - 0.5).slice(0, 3);
    this.ui.showToast(this.locale.t("portal", { biome: this.locale.biome(this.biomeIndex) }), "#9deaff");
    this.ui.showRift(this.riftChoices);
    this.setMode("rift");
  }
  hit(cause) {
    if (this.state.invulnerable > 0 || this.mode !== "playing") return;
    this.state.hp -= 1;
    this.state.san = clamp(this.state.san - 16, 0, 100);
    this.state.invulnerable = 1.45;
    this.state.shake = 0.75;
    this.audio.play("impact", 0.95);
    this.vibrate(65);
    this.world.burst({ x: this.state.playerX, y: 1.2, z: this.state.distance }, 18, 0xe94c56);
    this.ui.showToast(this.locale.t("hit"), "#ff777e");
    if (this.state.hp <= 0) {
      if (this.qteUses > 0 || this.state.wardTimer > 0) {
        this.state.wardTimer = 0;
        this.beginQte();
      } else {
        this.gameOver(cause);
      }
    }
  }
  gameOver(cause) {
    if (this.mode === "gameover") return;
    this.endEvent();
    const score = Math.floor(this.state.score);
    const distance = Math.floor(this.state.distance);
    const previousBest = this.storage.data.bestScore;
    this.storage.recordRun(score, distance, this.character, this.difficulty);
    this.state.bestScore = this.storage.data.bestScore;
    this.state.bestDistance = this.storage.data.bestDistance;
    const summary = { score, distance, bestScore: this.storage.data.bestScore, newRecord: score > previousBest, cause };
    this.ui.showGameOver(summary);
    this.ui.updateLeaderboard();
    this.audio.play("impact", 1);
    this.audio.setPaused(true);
    this.setMode("gameover");
  }
  collect(pickup) {
    if (!pickup.active) return;
    pickup.active = false;
    this.world.releasePickup(pickup);
    const whisperMult = this.state.event === "whispers" ? 2 : 1;
    if (pickup.kind === "pill") {
      const amount = Math.floor(24 * whisperMult);
      this.state.san = clamp(this.state.san + amount, 0, 100);
      this.state.score += 80 * this.multiplier();
      this.ui.showToast(this.locale.t("pill", { amount }), "#8af1bc");
    } else if (pickup.kind === "talisman") {
      this.state.san = clamp(this.state.san + 34 * whisperMult, 0, 100);
      this.state.wardMax = 5;
      this.state.wardTimer = 5;
      this.state.invertTimer = 0;
      this.state.invertWarnTimer = 0;
      this.state.score += 140 * this.multiplier();
      this.ui.showToast(this.locale.t("talisman"), "#ffe18a");
    } else if (pickup.kind === "battery") {
      this.state.battery = Math.min(100, this.state.battery + CONFIG.strobeGain);
      this.state.score += 100 * this.multiplier();
      this.ui.showToast(this.locale.t("battery_pickup"), "#a8ebff");
    } else {
      this.state.score += 220 * this.multiplier();
      const id = this.storage.unlockNextLore();
      this.ui.updateLore();
      const archive = CONFIG.lore.find(item => item.id === id);
      this.ui.showToast(archive ? this.locale.t("new_tape", { name: this.locale.t(archive.title) }) : this.locale.t("tape_duplicate"), "#e7a5ff");
    }
    this.audio.play(pickup.kind === "battery" ? "battery" : pickup.kind === "pill" ? "pill" : pickup.kind === "talisman" ? "talisman" : "pickup", 0.8);
  }
  step(dt) {
    if (this.mode !== "playing") return;
    const difficulty = CONFIG.difficulties[this.difficulty];
    const previousDistance = this.state.distance;
    this.state.distance += this.state.speed * dt;
    this.state.speed = Math.min(difficulty.maxSpeed, difficulty.baseSpeed + this.state.distance * difficulty.ramp);
    this.state.score += this.state.speed * dt * CONFIG.scorePerMeter * this.multiplier();
    this.state.playerX += (CONFIG.lanes[this.state.lane] - this.state.playerX) * Math.min(1, dt * difficulty.laneSpeed * this.state.adrenaline);
    this.state.jumpBuffer = Math.max(0, this.state.jumpBuffer - dt);
    if (this.state.playerY > 0 || this.state.velocityY > 0) {
      this.state.velocityY -= CONFIG.gravity * dt;
      this.state.playerY = Math.max(0, this.state.playerY + this.state.velocityY * dt);
      if (this.state.playerY === 0) {
        this.state.velocityY = 0;
        if (this.state.sliding) this.state.slideTimer = CONFIG.slideDuration;
        else if (this.state.jumpBuffer > 0) {
          this.state.velocityY = CONFIG.jumpVelocity;
          this.state.jumpBuffer = 0;
        }
      }
    }
    if (this.state.sliding && this.state.playerY === 0) {
      this.state.slideTimer = Math.max(0, this.state.slideTimer - dt);
      if (!this.state.slideTimer) this.state.sliding = false;
    }
    this.state.invulnerable = Math.max(0, this.state.invulnerable - dt);
    this.state.wardTimer = Math.max(0, this.state.wardTimer - dt);
    this.state.portalTimer = Math.max(0, this.state.portalTimer - dt);
    this.state.strobeFlash = Math.max(0, this.state.strobeFlash - dt * 2.1);
    this.state.flashAlpha = Math.max(0, this.state.flashAlpha - dt * 4.2);
    this.state.shake = Math.max(0, this.state.shake - dt * 1.9);
    this.state.jumpscareTimer = Math.max(0, this.state.jumpscareTimer - dt);
    if (this.nextWave < this.state.distance + 80) this.nextWave += this.spawnWave(this.nextWave);
    if (this.state.distance >= this.nextPortal) {
      this.crossPortal();
      return;
    }
    if (this.state.event) {
      this.eventTimer -= dt;
      if (this.eventTimer <= 0) this.endEvent();
    } else {
      this.eventCooldown -= dt;
      if (this.eventCooldown <= 0) this.triggerEvent();
    }
    if (this.state.san < 46 && this.state.wardTimer <= 0) {
      this.invertCooldown -= dt;
      if (this.state.invertWarnTimer > 0) {
        this.state.invertWarnTimer -= dt;
        if (this.state.invertWarnTimer <= 0) {
          if (this.state.buffMindAegis > 0) {
            this.state.buffMindAegis -= 1;
            this.invertCooldown = 14;
            this.ui.showToast(this.locale.t("buff_mindaegis"), "#84f3c1");
          } else this.state.invertTimer = 5.2;
        }
      } else if (this.state.invertTimer > 0) this.state.invertTimer = Math.max(0, this.state.invertTimer - dt);
      else if (this.invertCooldown <= 0) {
        this.state.invertWarnTimer = 1.05;
        this.invertCooldown = 22;
      }
    } else {
      this.state.invertWarnTimer = 0;
      this.state.invertTimer = Math.max(0, this.state.invertTimer - dt);
    }
    const speedRatio = clamp((this.state.speed - difficulty.baseSpeed) / Math.max(1, difficulty.maxSpeed - difficulty.baseSpeed), 0, 1);
    this.monsterStunTimer = Math.max(0, this.monsterStunTimer - dt);
    const targetMonsterDistance = this.monsterStunTimer > 0 ? 7.2 : (this.state.san < 28 ? 1.3 + this.state.san / 28 : 5.4 - (this.difficulty === "hard" ? 1.2 : 0));
    this.monsterDistance += (targetMonsterDistance - this.monsterDistance) * Math.min(1, dt * (targetMonsterDistance < this.monsterDistance ? 0.7 : 0.24));
    this.state.monsterDistance = this.monsterDistance;
    this.state.danger = clamp(1 - (this.monsterDistance - 1.35) / 5.85, 0, 1);
    this.state.san = clamp(this.state.san - (CONFIG.sanDrain + speedRatio * CONFIG.speedDrain + this.state.danger * CONFIG.dangerDrain) * difficulty.sanMultiplier * (this.state.wardTimer > 0 ? 0.25 : 1) * dt, 0, 100);
    if (this.state.battery < 100) this.state.battery = Math.min(100, this.state.battery + (0.25 + speedRatio * 0.12) * dt);

    for (const obstacle of this.obstacles) {
      if (!obstacle.active) continue;
      const dz = obstacle.z - this.state.distance;
      if (dz < -3) {
        obstacle.active = false;
        this.world.releaseObstacle(obstacle);
        continue;
      }
      if (Math.abs(dz) < Math.max(0.46, this.state.speed * dt * 0.55) && obstacle.lane === this.state.lane && Math.abs(this.state.playerX - CONFIG.lanes[obstacle.lane]) < 0.82) {
        if (obstacle.fake) {
          obstacle.active = false;
          this.world.releaseObstacle(obstacle);
          this.state.score += 60 * this.multiplier();
          this.ui.showToast(this.locale.t("near_miss"), "#d79aff");
        } else {
          const avoided = ["barricade", "pit"].includes(obstacle.kind) ? this.state.playerY > 0.55 :
            ["guillotine", "noose"].includes(obstacle.kind) ? this.state.sliding : false;
          obstacle.active = false;
          this.world.releaseObstacle(obstacle);
          if (!avoided && this.state.invulnerable <= 0) {
            this.hit(obstacle.kind);
            if (this.mode !== "playing") return;
          } else if (avoided) {
            this.state.score += 45 * this.multiplier();
            this.state.battery = Math.min(100, this.state.battery + CONFIG.strobeNearMiss);
          }
        }
      }
    }
    for (const pickup of this.pickups) {
      if (!pickup.active) continue;
      const dz = pickup.z - this.state.distance;
      if (dz < -2.5) {
        pickup.active = false;
        this.world.releasePickup(pickup);
      } else if (Math.abs(dz) < Math.max(0.42, this.state.speed * dt * 0.55) && pickup.lane === this.state.lane) this.collect(pickup);
    }
    if (this.monsterDistance < 1.4 && this.state.invulnerable <= 0) {
      if (this.qteUses > 0 || this.state.wardTimer > 0) {
        this.state.wardTimer = 0;
        this.beginQte();
      } else this.gameOver("monster");
      return;
    }
    this.jumpscareCooldown -= dt;
    if (this.jumpscareCooldown <= 0) {
      if (this.biomeIndex === 2 || this.state.san < 40) {
        this.state.jumpscareTimer = 0.42;
        this.audio.play("scare", 0.86);
        this.state.shake = Math.max(this.state.shake, 0.62);
        this.jumpscareCooldown = rand(this.difficulty === "hard" ? 8 : 12, 18);
      } else {
        this.jumpscareCooldown = 5;
      }
    }
    this.state.nextPortal = this.nextPortal;
  }
  updateObstacleHint() {
    let obstacle = null;
    for (const candidate of this.obstacles) {
      const distance = candidate.z - this.state.distance;
      if (!candidate.active || candidate.lane !== this.state.lane ||
          distance < -0.5 || distance > CONFIG.obstacleHintDistance) continue;
      if (!obstacle || candidate.z < obstacle.z) obstacle = candidate;
    }
    this.state.obstacleHint = obstacle ? {
      kind: obstacle.kind,
      fake: obstacle.fake,
      distance: Math.max(0, obstacle.z - this.state.distance)
    } : null;
  }
  update(dt, actions = []) {
    const frameDt = Math.min(CONFIG.maxFrame, Math.max(0, dt));
    for (const action of actions) this.handle(action);
    if (this.mode === "qte") {
      this.qteTimer -= frameDt;
      this.ui.updateQte(this.qteTimer, Math.min(1, this.qteCount / CONFIG.qteTaps));
      if (this.qteTimer <= 0) this.gameOver("monster");
    } else if (this.mode === "playing") {
      this.accumulator += frameDt;
      let steps = 0;
      while (this.accumulator >= CONFIG.fixedStep && steps < CONFIG.maxSteps && this.mode === "playing") {
        this.step(CONFIG.fixedStep);
        this.accumulator -= CONFIG.fixedStep;
        steps += 1;
      }
      if (this.accumulator > CONFIG.fixedStep * 2) this.accumulator = 0;
    }
    this.audio.update(frameDt, this.state);
    this.updateObstacleHint();
    this.state.mode = this.mode;
    this.state.flashAlpha = Math.max(this.state.flashAlpha, this.state.strobeFlash * 0.75);
    this.world.update(frameDt, this.worldState());
    this.ui.render(this.state, frameDt);
  }
}
