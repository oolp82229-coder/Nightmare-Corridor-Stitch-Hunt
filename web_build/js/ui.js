import { CONFIG, NPC_RECORDS } from "./config.js?v=7";

const $ = selector => document.querySelector(selector);

export class GameUI {
  constructor(locale, storage, callbacks) {
    this.locale = locale;
    this.storage = storage;
    this.callbacks = callbacks;
    this.toastQueue = [];
    this.toastTimer = 0;
    this.mode = "title";
    this.lastWarning = "";
    this.previousSfxVolume = storage.data.settings.sfxVolume || 0.82;
    this.bind();
    this.refresh();
  }
  bind() {
    document.querySelectorAll("button").forEach(button => {
      button.addEventListener("pointerdown", event => event.stopPropagation());
      button.addEventListener("click", event => event.stopPropagation());
    });
    $("#start-button").addEventListener("click", this.callbacks.start);
    $("#pause-button").addEventListener("click", this.callbacks.pause);
    $("#resume-button").addEventListener("click", this.callbacks.resume);
    $("#pause-title-button").addEventListener("click", this.callbacks.backToTitle);
    $("#retry-button").addEventListener("click", this.callbacks.restart);
    $("#gameover-title-button").addEventListener("click", this.callbacks.backToTitle);
    $("#qte-button").addEventListener("click", this.callbacks.qteTap);
    $("#language-select").addEventListener("change", event => this.callbacks.language(event.target.value));
    $("#sfx-toggle").addEventListener("click", () => {
      const current = this.storage.data.settings.sfxVolume;
      if (current > 0) this.previousSfxVolume = current;
      this.callbacks.setting({ sfxVolume: current > 0 ? 0 : this.previousSfxVolume });
      this.updateSfxToggle();
    });
    document.querySelectorAll("[data-character]").forEach(button => button.addEventListener("click", () => this.callbacks.character(button.dataset.character)));
    document.querySelectorAll("[data-difficulty]").forEach(button => button.addEventListener("click", () => this.callbacks.difficulty(button.dataset.difficulty)));
    document.querySelectorAll("[data-open]").forEach(button => button.addEventListener("click", () => this.openModal(button.dataset.open)));
    document.querySelectorAll("[data-close]").forEach(button => button.addEventListener("click", () => this.closeModals()));
    document.querySelectorAll(".modal-screen").forEach(modal => modal.addEventListener("pointerdown", event => {
      if (event.target === modal) this.closeModals();
    }));
    $("#bgm-volume").addEventListener("input", event => this.callbacks.setting({ bgmVolume: Number(event.target.value) / 100 }));
    $("#sfx-volume").addEventListener("input", event => this.callbacks.setting({ sfxVolume: Number(event.target.value) / 100 }));
    document.querySelectorAll("[data-sensitivity]").forEach(button => button.addEventListener("click", () => this.callbacks.setting({ touchSens: button.dataset.sensitivity })));
    document.querySelectorAll("[data-quality]").forEach(button => button.addEventListener("click", () => this.callbacks.setting({ graphicsMode: button.dataset.quality })));
    $("#perspective-button").addEventListener("click", () => this.callbacks.setting({ firstPerson: !this.storage.data.settings.firstPerson }));
    $("#vibration-button").addEventListener("click", () => this.callbacks.setting({ vibration: !this.storage.data.settings.vibration }));
    document.addEventListener("keydown", event => {
      if (event.key === "Escape" && this.anyModalOpen()) this.closeModals();
    });
  }
  t(key, vars) {
    return this.locale.t(key, vars);
  }
  refresh() {
    document.documentElement.lang = this.locale.language;
    document.querySelectorAll("[data-i18n]").forEach(element => {
      element.textContent = this.t(element.dataset.i18n);
    });
    $("#language-select").value = this.locale.language;
    $("#title-best").textContent = this.storage.data.bestDistance.toLocaleString();
    this.updateSettings(this.storage.data.settings);
    document.querySelectorAll("[data-character]").forEach(button => button.classList.toggle("active", button.dataset.character === this.storage.data.character));
    document.querySelectorAll("[data-difficulty]").forEach(button => button.classList.toggle("active", button.dataset.difficulty === this.storage.data.difficulty));
    this.updateLeaderboard();
    this.updateLore();
  }
  setMode(mode) {
    this.mode = mode;
    $("#title-screen").classList.toggle("hidden", mode !== "title");
    $("#hud").classList.toggle("hidden", !["playing", "paused", "rift", "qte"].includes(mode));
    $("#rift-screen").classList.toggle("hidden", mode !== "rift");
    $("#qte-screen").classList.toggle("hidden", mode !== "qte");
    $("#pause-screen").classList.toggle("hidden", mode !== "paused");
    $("#gameover-screen").classList.toggle("hidden", mode !== "gameover");
    $("#touch-controls").classList.toggle("hidden", mode !== "playing" || !("ontouchstart" in window || navigator.maxTouchPoints > 0));
    for (const id of ["settings-modal", "leaderboard-modal", "lore-modal"]) {
      if (mode !== "title") $(`#${id}`).classList.add("hidden");
    }
    if (mode === "title") {
      this.closeModals();
      this.clearNotifications();
    }
  }
  anyModalOpen() {
    return ["settings-modal", "leaderboard-modal", "lore-modal"].some(id => !$(`#${id}`).classList.contains("hidden"));
  }
  openModal(name) {
    if (this.mode !== "title") return;
    this.closeModals();
    const modal = $(`#${name}-modal`);
    if (!modal) return;
    if (name === "settings") this.updateSettings(this.storage.data.settings);
    if (name === "leaderboard") this.updateLeaderboard();
    if (name === "lore") this.updateLore();
    modal.classList.remove("hidden");
  }
  closeModals() {
    document.querySelectorAll("#settings-modal, #leaderboard-modal, #lore-modal").forEach(modal => modal.classList.add("hidden"));
  }
  clearNotifications() {
    this.toastQueue.length = 0;
    this.toastTimer = 0;
    this.lastWarning = "";
    $("#toast-slot").replaceChildren();
    const warning = $("#warning-slot");
    warning.replaceChildren();
    warning.classList.add("hidden");
    warning.removeAttribute("data-kind");
  }
  updateSettings(settings) {
    $("#bgm-volume").value = String(Math.round(settings.bgmVolume * 100));
    $("#sfx-volume").value = String(Math.round(settings.sfxVolume * 100));
    if (settings.sfxVolume > 0) this.previousSfxVolume = settings.sfxVolume;
    $("#bgm-value").textContent = `${Math.round(settings.bgmVolume * 100)}%`;
    $("#sfx-value").textContent = `${Math.round(settings.sfxVolume * 100)}%`;
    document.querySelectorAll("[data-sensitivity]").forEach(button => button.classList.toggle("active", button.dataset.sensitivity === settings.touchSens));
    document.querySelectorAll("[data-quality]").forEach(button => button.classList.toggle("active", button.dataset.quality === settings.graphicsMode));
    const perspectiveButton = $("#perspective-button");
    perspectiveButton.textContent = this.t(settings.firstPerson ? "first_person" : "third_person");
    perspectiveButton.setAttribute("aria-pressed", String(settings.firstPerson));
    perspectiveButton.classList.toggle("active", settings.firstPerson);
    $("#vibration-button").textContent = settings.vibration ? this.t("vibration") + " · ON" : this.t("vibration") + " · OFF";
    $("#vibration-button").classList.toggle("active", settings.vibration);
    this.updateSfxToggle();
  }
  updateSfxToggle() {
    const enabled = this.storage.data.settings.sfxVolume > 0;
    const button = $("#sfx-toggle");
    button.textContent = `${this.t("sfx_short")} · ${this.t(enabled ? "on_short" : "off_short")}`;
    button.setAttribute("aria-pressed", String(enabled));
  }
  updateLeaderboard(records = this.storage.data.leaderboard) {
    const list = records.length ? records : NPC_RECORDS;
    const body = $("#leaderboard-rows");
    body.replaceChildren();
    list.slice(0, CONFIG.maxLeaderboard).forEach((entry, index) => {
      const row = document.createElement("tr");
      if (!entry.npc) row.classList.add("player-row");
      const cells = [
        `#${index + 1}`,
        entry.npc ? entry.name : `${entry.name} · ${this.t("player")}`,
        this.t(entry.difficulty),
        `${Math.floor(entry.distance).toLocaleString()}m`,
        Math.floor(entry.score).toLocaleString()
      ];
      cells.forEach(value => {
        const cell = document.createElement("td");
        cell.textContent = value;
        row.append(cell);
      });
      body.append(row);
    });
    if (!list.length) {
      const row = document.createElement("tr");
      const cell = document.createElement("td");
      cell.colSpan = 5;
      cell.textContent = this.t("no_records");
      row.append(cell);
      body.append(row);
    }
  }
  updateLore() {
    const unlocked = new Set(this.storage.data.unlockedLore);
    $("#lore-progress").textContent = this.t("lore_progress", { found: unlocked.size, total: CONFIG.lore.length });
    const root = $("#lore-entries");
    root.replaceChildren();
    CONFIG.lore.forEach(entry => {
      const card = document.createElement("article");
      card.className = `lore-entry${unlocked.has(entry.id) ? "" : " locked"}`;
      const title = document.createElement("h3");
      title.textContent = `${unlocked.has(entry.id) ? "✓ " : "🔒 "}${this.t(entry.title)}`;
      const body = document.createElement("p");
      body.textContent = unlocked.has(entry.id) ? this.t(entry.body) : this.t("locked");
      card.append(title, body);
      root.append(card);
    });
  }
  showRift(choices) {
    const root = $("#rift-choices");
    root.replaceChildren();
    choices.forEach((choice, index) => {
      const card = document.createElement("button");
      card.className = "rift-choice";
      card.style.setProperty("--choice-color", choice.color);
      const title = document.createElement("h3");
      title.textContent = this.t(choice.title);
      const description = document.createElement("p");
      description.textContent = this.t(choice.description);
      const action = document.createElement("b");
      action.textContent = `[${index + 1}] ${this.t("choose")}`;
      card.append(title, description, action);
      card.addEventListener("click", () => this.callbacks.pickBuff(index));
      root.append(card);
    });
    this.setMode("rift");
  }
  updateQte(remaining, progress) {
    $("#qte-timer").textContent = Math.max(0, remaining).toFixed(2);
    $("#qte-fill").style.width = `${Math.max(0, Math.min(100, progress * 100))}%`;
  }
  showGameOver(summary) {
    $("#death-cause").textContent = this.t(`cause_${summary.cause || "monster"}`);
    $("#final-score").textContent = Math.floor(summary.score).toLocaleString();
    $("#final-distance").textContent = `${Math.floor(summary.distance).toLocaleString()}m`;
    $("#final-best").textContent = Math.floor(summary.bestScore).toLocaleString();
    $("#record-banner").classList.toggle("hidden", !summary.newRecord);
    this.setMode("gameover");
  }
  showToast(text, color = "#f3d9ac") {
    this.toastQueue.push({ text, color });
    if (this.toastQueue.length > 10) this.toastQueue.shift();
  }
  updateToasts(dt) {
    this.toastTimer -= dt;
    if (this.toastTimer <= 0) {
      const current = this.toastQueue.shift();
      const slot = $("#toast-slot");
      slot.replaceChildren();
      if (current) {
        const toast = document.createElement("div");
        toast.className = "toast";
        toast.style.color = current.color;
        toast.textContent = current.text;
        slot.append(toast);
        this.toastTimer = this.toastQueue.length ? 0.9 : 1.4;
      } else {
        this.toastTimer = 0;
      }
    }
  }
  warning(state) {
    if (state.event) return { text: this.t(`event_${state.event}`, { lane: state.eventLane + 1 }), kind: "event" };
    if (state.invertTimer > 0) return { text: `${this.t("invert_active")} · ${state.invertTimer.toFixed(1)}s`, kind: "inversion" };
    if (state.invertWarnTimer > 0) return { text: this.t("invert_warning"), kind: "inversion" };
    if (state.portalTimer > 0) return { text: this.t("portal", { biome: this.locale.biome(state.biomeIndex) }), kind: "portal" };
    if (state.san < 32) return { text: this.t("low_sanity"), kind: "sanity" };
    return null;
  }
  render(state, dt) {
    this.updateToasts(dt);
    if (this.mode !== state.mode) this.setMode(state.mode);
    const san = Math.max(0, Math.min(100, state.san));
    const battery = Math.max(0, Math.min(100, state.battery));
    $("#score-value").textContent = Math.floor(state.score).toLocaleString();
    $("#distance-value").textContent = Math.floor(state.distance).toLocaleString();
    $("#best-value").textContent = Math.max(state.bestScore, Math.floor(state.score)).toLocaleString();
    $("#title-best").textContent = state.bestDistance.toLocaleString();
    $("#sanity-value").textContent = `${Math.round(san)}%`;
    $("#sanity-fill").style.width = `${san}%`;
    $("#sanity-fill").style.backgroundColor = san < 40 ? "#e33242" : san < 60 ? "#e4a734" : "#50d69b";
    $("#battery-value").textContent = `${Math.round(battery)}%`;
    $("#battery-fill").style.width = `${battery}%`;
    $("#health-value").textContent = state.maxHp === 1 ? "1-HIT" : `${"♥ ".repeat(state.hp)}${"♡ ".repeat(Math.max(0, state.maxHp - state.hp))}`.trim();
    $("#biome-value").textContent = this.locale.biome(state.biomeIndex);
    $("#biome-value").style.color = CONFIG.biomes[state.biomeIndex].accent;
    $("#speed-value-label").textContent = `${state.speed.toFixed(0)} m/s`;
    $("#ward-slot").classList.toggle("hidden", state.wardTimer <= 0);
    if (state.wardTimer > 0) {
      $("#ward-label").textContent = `${this.t("ward")} · ${state.wardTimer.toFixed(1)}s`;
      $("#ward-fill").style.width = `${Math.max(0, Math.min(100, state.wardTimer / state.wardMax * 100))}%`;
    }
    const warning = this.warning(state);
    const slot = $("#warning-slot");
    slot.classList.toggle("hidden", !warning);
    if (warning) {
      slot.dataset.kind = warning.kind;
      if (warning.text !== this.lastWarning) {
        slot.textContent = warning.text;
        this.lastWarning = warning.text;
      }
    } else {
      this.lastWarning = "";
    }
    const obstacleHint = state.mode === "playing" ? state.obstacleHint : null;
    const obstacleHintSlot = $("#obstacle-hint");
    obstacleHintSlot.classList.toggle("hidden", !obstacleHint);
    if (obstacleHint) {
      const cue = obstacleHint.fake ? "obstacle_fake" : ({
        barricade: "obstacle_jump",
        guillotine: "obstacle_slide",
        noose: "obstacle_slide",
        pit: "obstacle_jump",
        zombie: "obstacle_dodge",
        bloodhand: "obstacle_dodge"
      }[obstacleHint.kind] || "obstacle_dodge");
      obstacleHintSlot.dataset.kind = obstacleHint.fake ? "fake" : obstacleHint.kind;
      obstacleHintSlot.textContent = `${this.t(cue)} · ${Math.ceil(obstacleHint.distance)}m`;
    } else obstacleHintSlot.removeAttribute("data-kind");
    const danger = Math.max(0, Math.min(1, state.danger || 0));
    const sanityVignette = state.san < 40 ? Math.min(0.82, (40 - state.san) / 42) : 0;
    $("#veins").style.opacity = String(Math.max(sanityVignette, danger * 0.46));
    $("#grain").style.opacity = state.mode === "playing" ? String(0.13 + Math.max(0, 40 - state.san) / 160) : "0.12";
    $("#flash").style.opacity = String(Math.max(state.flashAlpha || 0, state.strobeFlash * 0.88));
    $("#scare-overlay").classList.toggle("hidden", state.jumpscareTimer <= 0);
    $("#vignette").style.opacity = state.event === "blackout" ? "0.68" :
      String(state.mode === "title" ? 0.22 : 0.24 + (100 - san) / 400);
    $("#difficulty-description").textContent = this.t(`difficulty_${state.difficulty}`);
    document.querySelectorAll("[data-character]").forEach(button => button.classList.toggle("active", button.dataset.character === state.character));
    document.querySelectorAll("[data-difficulty]").forEach(button => button.classList.toggle("active", button.dataset.difficulty === state.difficulty));
  }
}
