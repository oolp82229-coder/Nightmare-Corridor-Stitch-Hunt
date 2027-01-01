export class AudioManager {
  constructor(settings) {
    this.context = null;
    this.master = null;
    this.musicBus = null;
    this.sfxBus = null;
    this.musicGain = null;
    this.musicFilters = [];
    this.oscillators = [];
    this.unlocked = false;
    this.muted = false;
    this.settings = settings;
    this.heartbeatTimer = 0;
    this.metalTimer = 8;
    this.lastFootstep = 0;
    this.track = "title";
    this.originalBuffers = { title: null, game: null };
    this.originalSources = { title: null, game: null };
    this.originalGains = { title: null, game: null };
    this.originalLoadPromise = null;
  }

  async unlock() {
    if (!this.context) {
      const AudioContext = window.AudioContext || window.webkitAudioContext;
      if (!AudioContext) {
        console.warn("Web Audio API is unavailable in this browser.");
        return false;
      }
      this.context = new AudioContext();
      this.master = this.context.createGain();
      this.musicBus = this.context.createGain();
      this.sfxBus = this.context.createGain();
      this.musicGain = { title: this.context.createGain(), game: this.context.createGain() };
      this.originalGains.title = this.context.createGain();
      this.originalGains.game = this.context.createGain();
      this.musicBus.connect(this.master);
      this.sfxBus.connect(this.master);
      this.musicGain.title.connect(this.musicBus);
      this.musicGain.game.connect(this.musicBus);
      this.originalGains.title.connect(this.musicGain.title);
      this.originalGains.game.connect(this.musicGain.game);
      this.originalGains.title.gain.value = 0.72;
      this.originalGains.game.gain.value = 0.72;
      this.master.connect(this.context.destination);
      this.createDrone("title");
      this.createDrone("game");
      this.setTrack(this.track, 0.02);
      this.setVolumes(this.settings.bgmVolume, this.settings.sfxVolume);
    }

    try {
      const now = this.context.currentTime;
      const pulse = this.context.createOscillator();
      const pulseGain = this.context.createGain();
      pulse.frequency.setValueAtTime(220, now);
      pulseGain.gain.setValueAtTime(0.00001, now);
      pulse.connect(pulseGain).connect(this.context.destination);
      pulse.start(now);
      pulse.stop(now + 0.012);
      await this.context.resume();
      this.unlocked = this.context.state === "running";
      if (this.unlocked) {
        await this.loadOriginalBgm();
        this.setTrack(this.track, 0.16);
      }
      return this.unlocked;
    } catch (error) {
      console.warn("Browser audio could not be unlocked from this gesture.", error);
      return false;
    }
  }

  async loadOriginalBgm() {
    if (!this.context) return false;
    if (this.originalLoadPromise) return this.originalLoadPromise;
    this.originalLoadPromise = Promise.all([
      this.loadOriginalTrack("title", "./assets/audio/bgm_title_pcm.wav"),
      this.loadOriginalTrack("game", "./assets/audio/bgm_game_pcm.wav")
    ]).then(() => true).catch(error => {
      console.warn("Original BGM could not be decoded; procedural ambient remains active.", error);
      return false;
    });
    return this.originalLoadPromise;
  }

  async loadOriginalTrack(kind, url) {
    if (this.originalBuffers[kind]) return;
    const response = await fetch(url);
    if (!response.ok) throw new Error(`BGM asset returned ${response.status}: ${url}`);
    const encoded = await response.arrayBuffer();
    const buffer = await this.context.decodeAudioData(encoded);
    this.originalBuffers[kind] = buffer;
    const source = this.context.createBufferSource();
    source.buffer = buffer;
    source.loop = true;
    source.connect(this.originalGains[kind]);
    source.start();
    this.originalSources[kind] = source;
  }

  createDrone(kind) {
    const ctx = this.context;
    const trackGain = this.musicGain[kind];
    trackGain.gain.value = 0;
    const frequencies = kind === "title" ? [55, 70.2, 82.4] : [41.2, 55, 82.4];
    frequencies.forEach((frequency, index) => {
      const osc = ctx.createOscillator();
      const voiceGain = ctx.createGain();
      const filter = ctx.createBiquadFilter();
      const lfo = ctx.createOscillator();
      const lfoGain = ctx.createGain();
      osc.type = index === 1 ? "sawtooth" : "sine";
      osc.frequency.value = frequency;
      voiceGain.gain.value = index === 0 ? 0.23 : 0.11;
      filter.type = "lowpass";
      filter.frequency.value = 210;
      filter.Q.value = 0.7;
      lfo.type = "sine";
      lfo.frequency.value = kind === "title" ? 0.075 : 0.12;
      lfoGain.gain.value = 105 + index * 14;
      lfo.connect(lfoGain).connect(filter.frequency);
      osc.connect(filter).connect(voiceGain).connect(trackGain);
      lfo.start();
      osc.start();
      this.oscillators.push(osc, lfo);
      this.musicFilters.push(filter);
    });
  }

  setVolumes(bgm, sfx) {
    this.settings.bgmVolume = Math.max(0, Math.min(1, Number(bgm)));
    this.settings.sfxVolume = Math.max(0, Math.min(1, Number(sfx)));
    if (!this.context) return;
    const now = this.context.currentTime;
    this.musicBus.gain.setTargetAtTime(this.settings.bgmVolume, now, 0.025);
    this.sfxBus.gain.setTargetAtTime(this.muted ? 0 : this.settings.sfxVolume, now, 0.025);
  }

  setTrack(track, fadeSeconds = 1.2) {
    this.track = track === "game" ? "game" : "title";
    if (!this.context) return;
    const now = this.context.currentTime;
    for (const [name, node] of Object.entries(this.musicGain)) {
      node.gain.cancelScheduledValues(now);
      node.gain.setTargetAtTime(name === this.track ? 0.62 : 0, now, Math.max(0.015, fadeSeconds / 4));
    }
  }

  setPaused(paused) {
    if (!this.context || !this.musicGain) return;
    this.musicGain.game.gain.setTargetAtTime(paused ? 0.15 : 0.62, this.context.currentTime, 0.1);
  }

  toggleMute() {
    this.muted = !this.muted;
    if (this.context) this.sfxBus.gain.setTargetAtTime(this.muted ? 0 : this.settings.sfxVolume, this.context.currentTime, 0.02);
    return this.muted;
  }

  tone(frequency, duration, type = "sine", volume = 0.25, slide = 0) {
    if (!this.context || !this.unlocked || this.muted || this.settings.sfxVolume <= 0) return;
    const ctx = this.context;
    const now = ctx.currentTime;
    const osc = ctx.createOscillator();
    const gain = ctx.createGain();
    const filter = ctx.createBiquadFilter();
    osc.type = type;
    osc.frequency.setValueAtTime(Math.max(20, frequency), now);
    if (slide) osc.frequency.exponentialRampToValueAtTime(Math.max(20, frequency + slide), now + duration);
    filter.type = type === "sawtooth" ? "lowpass" : "bandpass";
    filter.frequency.value = type === "sawtooth" ? 1800 : 5000;
    gain.gain.setValueAtTime(0.0001, now);
    gain.gain.exponentialRampToValueAtTime(Math.max(0.001, volume), now + 0.015);
    gain.gain.exponentialRampToValueAtTime(0.0001, now + duration);
    osc.connect(filter).connect(gain).connect(this.sfxBus);
    osc.start(now);
    osc.stop(now + duration + 0.025);
  }

  noise(duration = 0.24, volume = 0.16, lowpass = 1400) {
    if (!this.context || !this.unlocked || this.muted || this.settings.sfxVolume <= 0) return;
    const ctx = this.context;
    const length = Math.max(1, Math.floor(ctx.sampleRate * duration));
    const buffer = ctx.createBuffer(1, length, ctx.sampleRate);
    const channel = buffer.getChannelData(0);
    for (let i = 0; i < length; i += 1) channel[i] = (Math.random() * 2 - 1) * (1 - i / length);
    const source = ctx.createBufferSource();
    const filter = ctx.createBiquadFilter();
    const gain = ctx.createGain();
    filter.type = "lowpass";
    filter.frequency.value = lowpass;
    gain.gain.setValueAtTime(volume, ctx.currentTime);
    gain.gain.exponentialRampToValueAtTime(0.0001, ctx.currentTime + duration);
    source.buffer = buffer;
    source.connect(filter).connect(gain).connect(this.sfxBus);
    source.start();
  }

  heartbeat(pitch, volume) {
    this.tone(65 * pitch, 0.17, "sine", volume, -22);
    setTimeout(() => this.tone(48 * pitch, 0.15, "sine", volume * 0.78, -16), 135);
  }

  play(name, gain = 0.7, pitch = 1) {
    const p = Math.max(0.65, Math.min(1.5, pitch));
    switch (name) {
      case "heartbeat": this.heartbeat(p, gain); break;
      case "footstep": this.tone(112 * p, 0.075, "triangle", gain * 0.4, -26); this.noise(0.055, gain * 0.18, 1100); break;
      case "splash": this.noise(0.2, gain * 0.8, 1700); this.tone(180, 0.12, "sine", gain * 0.35, -90); break;
      case "move": this.noise(0.15, gain * 0.34, 2400); this.tone(280, 0.11, "triangle", gain * 0.2, 240); break;
      case "jump": this.noise(0.12, gain * 0.28, 1800); this.tone(150 * p, 0.2, "triangle", gain * 0.42, 350); break;
      case "slide": this.noise(0.32, gain * 0.55, 850); break;
      case "battery": this.tone(360, 0.22, "sine", gain * 0.5, 720); this.tone(740, 0.28, "triangle", gain * 0.34, 400); break;
      case "pill": this.tone(740, 0.11, "sine", gain * 0.35, 280); this.tone(520, 0.22, "sine", gain * 0.38, -90); break;
      case "talisman": this.tone(840, 0.14, "sine", gain * 0.35, 180); this.tone(620, 0.32, "triangle", gain * 0.25, 100); break;
      case "pickup": this.tone(660 * p, 0.22, "sine", gain, 360); break;
      case "strobe":
        this.tone(1100, 0.42, "sine", gain * 0.4, 1500);
        this.noise(0.5, gain * 0.75, 5200);
        this.tone(64, 0.52, "sawtooth", gain * 0.9, -42);
        this.tone(3900, 0.75, "sine", gain * 0.14, -2600);
        break;
      case "portal":
        this.tone(110, 0.9, "sawtooth", gain * 0.8, 540);
        this.tone(164, 0.7, "sine", gain * 0.45, -78);
        this.noise(0.7, gain * 0.5, 2100);
        break;
      case "whisper": this.noise(0.85, gain * 0.7, 900); this.tone(720, 0.6, "sine", gain * 0.12, -430); break;
      case "clank":
        this.tone(612 * p, 0.42, "square", gain * 0.22, -470);
        this.tone(941 * p, 0.31, "sine", gain * 0.17, -510);
        this.noise(0.28, gain * 0.13, 4100);
        break;
      case "growl":
      case "impact":
      case "scare":
        this.tone(52, 0.7, "sawtooth", gain * 0.8, -27);
        this.tone(73.4, 0.62, "sawtooth", gain * 0.46, 22);
        this.tone(103.8, 0.55, "triangle", gain * 0.32, -40);
        this.noise(0.42, gain * 0.6, 780);
        break;
      case "qte": this.tone(190 * p, 0.11, "square", gain * 0.55, -65); break;
      case "ui": this.tone(420, 0.07, "sine", gain * 0.35, 120); break;
      default: this.tone(245 * p, 0.11, "triangle", gain * 0.55, 80); break;
    }
  }

  update(dt, state) {
    if (!this.unlocked) return;
    const danger = state.danger || 0;
    const sanityStress = Math.max(0, (40 - (state.san ?? 100)) / 40);
    const stress = Math.max(danger, sanityStress);
    this.heartbeatTimer -= dt;
    this.metalTimer -= dt;
    if (this.heartbeatTimer <= 0 && stress > 0.12) {
      this.heartbeatTimer = 1.02 - stress * 0.63;
      this.heartbeat(0.88 + stress * 0.42, 0.16 + stress * 0.38);
    }
    if (this.metalTimer <= 0 && state.mode !== "paused") {
      this.metalTimer = 9 + Math.random() * 15;
      this.play("clank", 0.38, 0.8 + Math.random() * 0.45);
    }
    if (state.mode !== "playing") return;
    const beatInterval = Math.max(0.26, 0.43 - danger * 0.15);
    this.lastFootstep -= dt;
    if (this.lastFootstep <= 0) {
      this.lastFootstep = beatInterval;
      this.play(state.event === "water" || state.biomeIndex === 2 ? "splash" : "footstep", 0.75, 0.92 + Math.random() * 0.18);
    }
  }

  dispose() {
    for (const source of Object.values(this.originalSources)) {
      try { source.stop(); } catch {}
    }
    for (const oscillator of this.oscillators) {
      try { oscillator.stop(); } catch {}
    }
    if (this.context) void this.context.close();
  }
}
