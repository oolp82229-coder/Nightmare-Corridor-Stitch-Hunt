# Nightmare Corridor: Stitch Hunt

This is the browser-based HTML5 port. It uses Three.js from jsDelivr and procedurally generated Web Audio; it does not depend on TapTap APIs, game-engine libraries, or downloaded game assets. Progress and settings are stored in browser `localStorage` under the `nc_stitch_hunt_` prefix.

Serve this directory over HTTP (ES modules are not available from `file://`):

```sh
python3 -m http.server 8000 --directory web_build
```

Open `http://localhost:8000`. An internet connection is required to load Three.js. Audio is unlocked by the first **START GAME** gesture.

**Controls:** A/D or ←/→ change lanes, W/↑ jumps, S/↓ slides, Space/F uses the strobe, Escape/P pauses. Touch supports buttons and continuous swipes. Number keys 1–3 choose a rift blessing.
