# Nightmare Corridor: Stitch Hunt

This is the browser-based HTML5 port. It uses Three.js and its post-processing addons from jsDelivr, plus procedurally generated Web Audio; it does not depend on TapTap APIs, game-engine libraries, or downloaded game assets. Progress and settings are stored in browser `localStorage` under the `nc_stitch_hunt_` prefix.

**Play the deployed game:** https://oolp82229-coder.github.io/Nightmare-Corridor-Stitch-Hunt/web_build/

Serve this directory over HTTP (ES modules are not available from `file://`):

```sh
python3 -m http.server 8000 --directory web_build
```

Open `http://localhost:8000`. An internet connection is required to load Three.js and its post-processing addons. Audio is unlocked on the first player gesture (including **START GAME**), then both volume controls update the Web Audio gain buses live.

**Controls:** A/D or ←/→ change lanes, W/↑ jumps, S/↓ slides, Space/F uses the strobe, Escape/P pauses. Touch supports buttons and continuous swipes. Number keys 1–3 choose a rift blessing.

The **Cinematic Ultra** preset enables ACES filmic tone mapping, bloom, film grain/vignette, soft dynamic shadows, volumetric flashlight haze, and 1024px procedural PBR maps. **Power Save** disables post-processing and shadows, caps device pixel ratio at 1, and uses 512px maps. Actual frame rate depends on device/GPU and browser thermal or power limits.
