export class AudioEngine {
  constructor(settings) {
    this.context = null;
    this.master = null;
    this.musicBus = null;
    this.sfxBus = null;
    this.musicGain = null;
    this.titleOscillators = [];
    this.gameOscillators = [];
    this.unlocked = false;
    this.muted = false;
    this.settings = settings;
    this.heartbeatTimer = 0;
  }
  async unlock() {
    if (!this.context) {
      const AudioContext = window.AudioContext || window.webkitAudioContext;
      if (!AudioContext) return false;
      this.context = new AudioContext();
      this.master = this.context.createGain();
      this.musicBus = this.context.createGain();
      this.sfxBus = this.context.createGain();
      this.musicGain = { title: this.context.createGain(), game: this.context.createGain() };
      this.musicBus.connect(this.master);
      this.sfxBus.connect(this.master);
      this.musicGain.title.connect(this.musicBus);
      this.musicGain.game.connect(this.musicBus);
      this.master.connect(this.context.destination);
      this.createDrone("title");
      this.createDrone("game");
      this.setVolumes(this.settings.bgmVolume, this.settings.sfxVolume);
    }
    await this.context.resume();
    this.unlocked = this.context.state === "running";
    return this.unlocked;
  }
  createDrone(kind) {
    const ctx = this.context;
    const gain = this.musicGain[kind];
    gain.gain.value = kind === "title" ? 0.055 : 0;
    const frequencies = kind === "title" ? [47, 70.2, 94.1] : [41.2, 55, 82.4];
    const oscillators = frequencies.map((frequency, index) => {
      const osc = ctx.createOscillator();
      const voiceGain = ctx.createGain();
      const filter = ctx.createBiquadFilter();
      osc.type = index === 1 ? "triangle" : "sine";
      osc.frequency.value = frequency;
      voiceGain.gain.value = index === 0 ? 0.34 : 0.14;
      filter.type = "lowpass";
      filter.frequency.value = kind === "title" ? 170 : 128;
      osc.connect(filter).connect(voiceGain).connect(gain);
      osc.start();
      return osc;
    });
    if (kind === "title") this.titleOscillators = oscillators;
    else this.gameOscillators = oscillators;
  }
  setVolumes(bgm, sfx) {
    this.settings.bgmVolume = Math.max(0, Math.min(1, Number(bgm)));
    this.settings.sfxVolume = Math.max(0, Math.min(1, Number(sfx)));
    if (!this.context) return;
    this.musicBus.gain.value = this.settings.bgmVolume;
    this.sfxBus.gain.value = this.muted ? 0 : this.settings.sfxVolume;
  }
  setTrack(track, fadeSeconds = 1.2) {
    if (!this.context) return;
    const now = this.context.currentTime;
    this.musicGain.title.gain.cancelScheduledValues(now);
    this.musicGain.game.gain.cancelScheduledValues(now);
    this.musicGain.title.gain.setTargetAtTime(track === "title" ? 1 : 0, now, fadeSeconds / 4);
    this.musicGain.game.gain.setTargetAtTime(track === "game" ? 1 : 0, now, fadeSeconds / 4);
  }
  setPaused(paused) {
    if (!this.context) return;
    this.musicGain.game.gain.setTargetAtTime(paused ? 0.24 : 1, this.context.currentTime, 0.1);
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
    filter.type = "lowpass";
    filter.frequency.value = type === "sawtooth" ? 1800 : 5000;
    gain.gain.setValueAtTime(0.0001, now);
    gain.gain.exponentialRampToValueAtTime(Math.max(0.001, volume * this.settings.sfxVolume), now + 0.015);
    gain.gain.exponentialRampToValueAtTime(0.0001, now + duration);
    osc.connect(filter).connect(gain).connect(this.sfxBus);
    osc.start(now);
    osc.stop(now + duration + 0.025);
  }
  noise(duration = 0.24, volume = 0.16, lowpass = 1400) {
    if (!this.context || !this.unlocked || this.muted) return;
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
    gain.gain.value = volume * this.settings.sfxVolume;
    source.buffer = buffer;
    source.connect(filter).connect(gain).connect(this.sfxBus);
    source.start();
  }
  play(name, gain = 0.7, pitch = 1) {
    const p = Math.max(0.65, Math.min(1.5, pitch));
    switch (name) {
      case "heartbeat": this.tone(72 * p, 0.16, "sine", gain, -30); setTimeout(() => this.tone(54 * p, 0.14, "sine", gain * 0.78, -24), 130); break;
      case "jump": this.tone(160 * p, 0.18, "triangle", gain, 300); break;
      case "slide": this.noise(0.25, gain * 0.5, 850); break;
      case "pickup": this.tone(660 * p, 0.22, "sine", gain, 360); break;
      case "strobe": this.noise(0.42, gain, 2600); this.tone(95, 0.3, "sawtooth", gain * 0.7, -60); break;
      case "portal": this.tone(110, 0.7, "sawtooth", gain, 550); this.noise(0.5, gain * 0.45, 1700); break;
      case "whisper": this.noise(0.75, gain, 900); break;
      case "impact": this.tone(78, 0.32, "sawtooth", gain, -45); this.noise(0.2, gain * 0.55, 1200); break;
      case "qte": this.tone(190 * p, 0.11, "square", gain * 0.55, -65); break;
      case "ui": this.tone(420, 0.07, "sine", gain * 0.35, 120); break;
      default: this.tone(245 * p, 0.11, "triangle", gain * 0.55, 80); break;
    }
  }
  update(dt, stress) {
    if (!this.unlocked) return;
    this.heartbeatTimer -= dt;
    if (this.heartbeatTimer <= 0 && stress > 0.2) {
      this.heartbeatTimer = 0.92 - stress * 0.5;
      this.play("heartbeat", 0.18 + stress * 0.42, 0.9 + stress * 0.2);
    }
  }
  dispose() {
    for (const oscillator of [...this.titleOscillators, ...this.gameOscillators]) oscillator.stop();
    if (this.context) this.context.close();
  }
}
