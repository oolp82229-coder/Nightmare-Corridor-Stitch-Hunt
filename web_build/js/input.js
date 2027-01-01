import { CONFIG } from "./config.js";

const THRESHOLD = { low: 44, medium: 30, high: 19 };

export class InputManager {
  constructor(settings) {
    this.settings = settings;
    this.queue = [];
    this.enabled = false;
    this.qte = false;
    this.pointer = null;
    this.lastTouchAt = 0;
    this.lastFired = null;
    this.clock = 0;
    this.bound = [];
    this.install();
  }
  install() {
    const keydown = event => {
      if (event.repeat) return;
      const action = {
        ArrowLeft: "left", KeyA: "left", ArrowRight: "right", KeyD: "right",
        ArrowUp: "jump", KeyW: "jump", ArrowDown: "slide", KeyS: "slide",
        Space: "strobe", KeyF: "strobe", Escape: "escape", KeyP: "pause",
        Enter: "confirm", Digit1: "choice1", Digit2: "choice2", Digit3: "choice3"
      }[event.code];
      if (!action) return;
      event.preventDefault();
      this.push(this.qte ? "qte_tap" : action);
    };
    const down = event => {
      if (event.pointerType === "touch") this.lastTouchAt = performance.now();
      if (event.pointerType === "mouse" && performance.now() - this.lastTouchAt < 600) return;
      if (event.pointerType === "mouse" && event.button !== 0) return;
      if (event.target.closest("button, input, select, [data-ui]")) return;
      if (this.qte) {
        this.push("qte_tap");
        this.pointer = { id: event.pointerId, x: event.clientX, y: event.clientY, anchorX: event.clientX, anchorY: event.clientY, fired: false };
        return;
      }
      if (!this.enabled || this.pointer) return;
      this.pointer = { id: event.pointerId, x: event.clientX, y: event.clientY, anchorX: event.clientX, anchorY: event.clientY, fired: false };
      try { event.target.setPointerCapture(event.pointerId); } catch { /* The browser may already own the pointer. */ }
    };
    const move = event => {
      const p = this.pointer;
      if (!p || p.id !== event.pointerId) return;
      p.x = event.clientX;
      p.y = event.clientY;
      if (this.qte) {
        const distance = Math.hypot(p.x - p.anchorX, p.y - p.anchorY);
        if (distance > 22) {
          this.push("qte_tap");
          p.anchorX = p.x;
          p.anchorY = p.y;
        }
        return;
      }
      if (!this.enabled) return;
      const dx = p.x - p.anchorX;
      const dy = p.y - p.anchorY;
      const threshold = THRESHOLD[this.settings.touchSens] || THRESHOLD.medium;
      if (Math.max(Math.abs(dx), Math.abs(dy)) < threshold) return;
      const action = Math.abs(dx) > Math.abs(dy) ? (dx < 0 ? "left" : "right") : (dy < 0 ? "jump" : "slide");
      this.push(action);
      this.lastFired = action;
      // Re-anchor after every swipe so a continuous finger drag can issue immediate lane/action chains.
      p.anchorX = p.x;
      p.anchorY = p.y;
    };
    const up = event => {
      if (!this.pointer || this.pointer.id !== event.pointerId) return;
      if (!this.qte && this.enabled && !this.lastFired) {
        const dx = event.clientX - this.pointer.anchorX;
        const dy = event.clientY - this.pointer.anchorY;
        const threshold = (THRESHOLD[this.settings.touchSens] || THRESHOLD.medium) * 0.68;
        if (Math.max(Math.abs(dx), Math.abs(dy)) >= threshold) {
          this.push(Math.abs(dx) > Math.abs(dy) ? (dx < 0 ? "left" : "right") : (dy < 0 ? "jump" : "slide"));
        }
      }
      this.pointer = null;
      this.lastFired = null;
    };
    const cancel = () => { this.pointer = null; this.lastFired = null; };
    window.addEventListener("keydown", keydown, { passive: false });
    window.addEventListener("pointerdown", down, { passive: true });
    window.addEventListener("pointermove", move, { passive: true });
    window.addEventListener("pointerup", up, { passive: true });
    window.addEventListener("pointercancel", cancel, { passive: true });
    document.querySelectorAll("[data-action]").forEach(button => {
      button.addEventListener("pointerdown", event => {
        event.preventDefault();
        if (button.dataset.action === "qte_tap") this.push("qte_tap");
        else this.push(button.dataset.action);
      });
    });
    this.bound.push(["keydown", keydown], ["pointerdown", down], ["pointermove", move], ["pointerup", up], ["pointercancel", cancel]);
  }
  push(action) {
    this.queue.push({ action, expires: this.clock + CONFIG.inputBufferMs / 1000 });
    if (this.queue.length > 32) this.queue.shift();
  }
  setEnabled(enabled) {
    this.enabled = enabled;
    if (!enabled && !this.qte) this.pointer = null;
  }
  setQte(enabled) {
    this.qte = enabled;
    if (!enabled) this.pointer = null;
  }
  drain(dt) {
    this.clock += dt;
    const now = this.clock;
    this.queue = this.queue.filter(entry => entry.expires >= now);
    const actions = this.queue.map(entry => entry.action);
    this.queue.length = 0;
    return actions;
  }
  reset() {
    this.queue.length = 0;
    this.pointer = null;
    this.lastFired = null;
    this.clock = 0;
  }
  dispose() {
    for (const [type, handler] of this.bound) window.removeEventListener(type, handler);
  }
}
