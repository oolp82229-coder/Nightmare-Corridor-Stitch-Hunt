import { CONFIG, NPC_RECORDS } from "./config.js?v=7";

const KEY = `${CONFIG.storagePrefix}save`;
const VALID_LANGUAGES = new Set(["en", "zh-TW", "ja", "ko"]);
const DEFAULT_SAVE = {
  bestScore: 0,
  bestDistance: 0,
  totalRuns: 0,
  language: "en",
  difficulty: "normal",
  character: "male",
  settings: { bgmVolume: 0.72, sfxVolume: 0.82, touchSens: "medium", graphicsMode: "cinematic", firstPerson: false, vibration: true },
  unlockedLore: [],
  leaderboard: []
};

function clampNumber(value, min, max, fallback) {
  const parsed = Number(value);
  return Number.isFinite(parsed) ? Math.min(max, Math.max(min, parsed)) : fallback;
}

function validSave(candidate) {
  const data = structuredClone(DEFAULT_SAVE);
  if (!candidate || typeof candidate !== "object") return data;
  data.bestScore = Math.floor(clampNumber(candidate.bestScore, 0, 1e12, 0));
  data.bestDistance = Math.floor(clampNumber(candidate.bestDistance, 0, 1e9, 0));
  data.totalRuns = Math.floor(clampNumber(candidate.totalRuns, 0, 1e9, 0));
  if (VALID_LANGUAGES.has(candidate.language)) data.language = candidate.language;
  if (["easy", "normal", "hard"].includes(candidate.difficulty)) data.difficulty = candidate.difficulty;
  if (["male", "female"].includes(candidate.character)) data.character = candidate.character;
  const settings = candidate.settings && typeof candidate.settings === "object" ? candidate.settings : {};
  data.settings.bgmVolume = clampNumber(settings.bgmVolume, 0, 1, data.settings.bgmVolume);
  data.settings.sfxVolume = clampNumber(settings.sfxVolume, 0, 1, data.settings.sfxVolume);
  if (["low", "medium", "high"].includes(settings.touchSens)) data.settings.touchSens = settings.touchSens;
  if (["power", "cinematic"].includes(settings.graphicsMode)) data.settings.graphicsMode = settings.graphicsMode;
  if (typeof settings.firstPerson === "boolean") data.settings.firstPerson = settings.firstPerson;
  if (typeof settings.vibration === "boolean") data.settings.vibration = settings.vibration;
  if (Array.isArray(candidate.unlockedLore)) {
    data.unlockedLore = [...new Set(candidate.unlockedLore.filter(id => /^lore_0[1-6]$/.test(id)))];
  }
  if (Array.isArray(candidate.leaderboard)) {
    data.leaderboard = candidate.leaderboard.slice(0, CONFIG.maxLeaderboard).flatMap(entry => {
      if (!entry || !Number.isFinite(Number(entry.score)) || !Number.isFinite(Number(entry.distance))) return [];
      return [{
        name: String(entry.name || "SURVIVOR").slice(0, 32),
        difficulty: ["easy", "normal", "hard"].includes(entry.difficulty) ? entry.difficulty : "normal",
        score: Math.floor(clampNumber(entry.score, 0, 1e12, 0)),
        distance: Math.floor(clampNumber(entry.distance, 0, 1e9, 0)),
        npc: entry.npc === true
      }];
    });
  }
  return data;
}

export class Storage {
  constructor() {
    this.data = this.load();
  }
  load() {
    try {
      const raw = window.localStorage.getItem(KEY);
      return raw ? validSave(JSON.parse(raw)) : { ...structuredClone(DEFAULT_SAVE), leaderboard: NPC_RECORDS.map(record => ({ ...record })) };
    } catch (error) {
      console.warn("Local save could not be read; starting with a fresh local profile.", error);
      return { ...structuredClone(DEFAULT_SAVE), leaderboard: NPC_RECORDS.map(record => ({ ...record })) };
    }
  }
  save() {
    try {
      window.localStorage.setItem(KEY, JSON.stringify(this.data));
      return true;
    } catch (error) {
      console.warn("Local save could not be written. Check browser storage availability.", error);
      return false;
    }
  }
  updateSettings(patch) {
    this.data.settings = { ...this.data.settings, ...patch };
    this.data = validSave(this.data);
    this.save();
  }
  setLanguage(language) {
    if (VALID_LANGUAGES.has(language)) {
      this.data.language = language;
      this.save();
    }
  }
  setDifficulty(difficulty) {
    if (["easy", "normal", "hard"].includes(difficulty)) {
      this.data.difficulty = difficulty;
      this.save();
    }
  }
  setCharacter(character) {
    if (["male", "female"].includes(character)) {
      this.data.character = character;
      this.save();
    }
  }
  unlockNextLore() {
    const next = CONFIG.lore.find(item => !this.data.unlockedLore.includes(item.id));
    if (!next) return null;
    this.data.unlockedLore.push(next.id);
    this.save();
    return next.id;
  }
  recordRun(score, distance, character, difficulty) {
    this.data.totalRuns += 1;
    this.data.bestScore = Math.max(this.data.bestScore, Math.floor(score));
    this.data.bestDistance = Math.max(this.data.bestDistance, Math.floor(distance));
    this.data.leaderboard.push({
      name: character === "female" ? "SU WAN (YOU)" : "LIN MO (YOU)",
      difficulty,
      score: Math.floor(score),
      distance: Math.floor(distance),
      npc: false
    });
    this.data.leaderboard.sort((a, b) => b.score - a.score || b.distance - a.distance);
    this.data.leaderboard = this.data.leaderboard.slice(0, CONFIG.maxLeaderboard);
    this.save();
    return score >= this.data.bestScore;
  }
}
