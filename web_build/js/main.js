import { AudioManager } from "./audioManager.js?v=4";
import { CONFIG } from "./config.js?v=4";
import { Game } from "./game.js?v=4";
import { InputManager } from "./input.js?v=4";
import { Locale } from "./locale.js?v=4";
import { Storage } from "./storage.js?v=4";
import { GameUI } from "./ui.js?v=4";
import { World } from "./world.js?v=4";

const storage = new Storage();
const locale = new Locale(storage.data.language || "en");
const world = new World(document.querySelector("#world"), storage.data.settings.graphicsMode);
const audio = new AudioManager(storage.data.settings);
let game;
const ui = new GameUI(locale, storage, {
  start: () => game.start(),
  pause: () => game.pause(),
  resume: () => game.resume(),
  backToTitle: () => game.returnToTitle(),
  qteTap: () => game.handle("qte_tap"),
  restart: () => game.start(),
  action: action => game.handle(action),
  character: character => {
    game.selectCharacter(character);
    ui.render(game.state, 0);
  },
  difficulty: difficulty => {
    game.selectDifficulty(difficulty);
    ui.render(game.state, 0);
  },
  language: language => {
    locale.set(language);
    storage.setLanguage(language);
    ui.refresh();
    ui.render(game.state, 0);
  },
  setting: patch => {
    storage.updateSettings(patch);
    ui.updateSettings(storage.data.settings);
    audio.setVolumes(storage.data.settings.bgmVolume, storage.data.settings.sfxVolume);
    world.setQuality(storage.data.settings.graphicsMode);
    if (patch.touchSens) input.settings = storage.data.settings;
    if (patch.vibration && navigator.vibrate) navigator.vibrate(12);
  },
  pickBuff: index => game.pickBuff(index)
});
game = new Game({ world, audio, ui, storage, locale });
const input = new InputManager(storage.data.settings);

document.addEventListener("pointerdown", () => {
  if (!audio.unlocked) void audio.unlock();
}, { passive: true });
document.addEventListener("keydown", () => {
  if (!audio.unlocked) void audio.unlock();
}, { passive: true });
document.querySelector("#world").addEventListener("webglcontextlost", event => {
  event.preventDefault();
  ui.showToast("Graphics context lost. Reload the page to restore the corridor.", "#ff8b8b");
});

let previousTime = performance.now();
function frame(now) {
  const dt = Math.min(CONFIG.maxFrame, (now - previousTime) / 1000);
  previousTime = now;
  input.setEnabled(game.mode === "playing");
  input.setQte(game.mode === "qte");
  game.update(dt, input.drain(dt));
  requestAnimationFrame(frame);
}
requestAnimationFrame(frame);

if (import.meta.hot) import.meta.hot.dispose(() => {
  input.dispose();
  audio.dispose();
  world.dispose();
});
