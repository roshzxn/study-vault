# 🎬 Study Vault — Motion Graphic Promo

This motion graphic was built using the **[Bang Motion](https://github.com/bangtutorial/bang-motion)** system for browser-based programmatic video production.

---

## ⚡ Quick Start — View in Browser

Because the deliverable is 100% self-contained web tech, **you don't need any build steps to watch it**:

### Option 1: Direct File
Simply double-click `index.html` or open it directly in Google Chrome / any modern browser:
```bash
google-chrome promo-motion/index.html
```

### Option 2: Local Dev Server (No-Cache)
Run the bundled Python dev server:
```bash
cd promo-motion
python3 serve.py
```
Then visit:
- **Normal View (Autoplays & Loops):** [http://127.0.0.1:5178/index.html](http://127.0.0.1:5178/index.html)
- **Scrubber / Debug Bar Mode:** [http://127.0.0.1:5178/index.html?debug=1](http://127.0.0.1:5178/index.html?debug=1)

---

## 🎮 Interactive Hotkeys

- **`Space`**: Pause / Resume animation.
- **`R`**: Restart animation from 0.00s.
- **`?debug=1` (URL param)**: Reveals timeline scrubber bar, exact timecode clock, and manual play/pause buttons.

---

## 🎥 Export to High-Definition MP4 (60 FPS)

The motion timeline is completely deterministic (frame-accurate). You can render out a pristine 1080p 60fps MP4 video without any dropped frames:

1. **Install Puppeteer Core** (uses your existing Chrome browser):
   ```bash
   cd promo-motion
   npm install
   ```

2. **Start Dev Server (in one terminal)**:
   ```bash
   python3 serve.py
   ```

3. **Render & Encode Video (in another terminal)**:
   ```bash
   npm run build:video
   ```

This will:
- Step through the animation frame-by-frame via headless Chrome into `./frames/`
- Compile the frames with `ffmpeg` into `study-vault-promo.mp4`

---

## 🛠️ Stack & Architecture

- **Canvas 3D Scene**: Three.js (r161) with UnrealBloomPass post-processing, infinite custom GLSL grid floor, 1500 procedural cosmic dust particles, and orbital holographic vault geometry.
- **Motion Engine**: GSAP 3.12 Master Timeline with directional SVG motion blurs and split-character kinetic typography.
- **Resolution**: Fixed 1920×1080 stage dynamically scaled via CSS variables to fit any display without breaking layout composition.
