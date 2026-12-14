(function (root) {
  "use strict";
  function isMobile(win) {
    const nav = win.navigator || {};
    return /iPhone|iPad|iPod|Android|Mobile/i.test(nav.userAgent || "") ||
      (nav.platform === "MacIntel" && nav.maxTouchPoints > 1) ||
      (nav.maxTouchPoints > 0 && Math.min(win.innerWidth,win.innerHeight) <= 600 &&
        Math.max(win.innerWidth,win.innerHeight) < 1100);
  }
  // iOS Safari WebAudio unlocker: tracks every AudioContext created by Godot,
  // switches iOS audioSession to playback (ignores hardware silent switch on iOS 17+),
  // plays a 1-sample silent media clip for iOS 15-16 media channel unlock, and resumes
  // suspended/interrupted contexts on touchend/pointerup/click/visibilitychange.
  const SILENT_WAV_DATA_URI = "data:audio/wav;base64,UklGRigAAABXQVZFZm10IBIAAAABAAEARKwAAIhYAQACABAAAABkYXRhAgAAAAEA";
  function installAudioUnlock(doc, win) {
    if (win.__cvWebAudioInstalled) return;
    win.__cvWebAudioInstalled = true;
    const contexts = [];
    let runningEpoch = 0;
    const OrigAC = win.AudioContext || win.webkitAudioContext;
    if (typeof OrigAC === "function") {
      const TrackedAC = function (...args) {
        const ctx = new OrigAC(...args);
        contexts.push(ctx);
        if (typeof ctx.addEventListener === "function") {
          ctx.addEventListener("statechange", () => {
            if (ctx.state === "running") runningEpoch += 1;
          });
        }
        return ctx;
      };
      TrackedAC.prototype = OrigAC.prototype;
      try {
        if (win.AudioContext) win.AudioContext = TrackedAC;
        if (win.webkitAudioContext) win.webkitAudioContext = TrackedAC;
      } catch (_e) {}
    }
    let mediaUnlocked = false;
    function primeSilentMedia() {
      if (mediaUnlocked) return;
      try {
        if (win.navigator && win.navigator.audioSession) {
          win.navigator.audioSession.type = "playback";
        }
      } catch (_e) {}
      if (!doc || typeof doc.createElement !== "function") return;
      try {
        const audio = doc.createElement("audio");
        if (audio) {
          audio.setAttribute("playsinline", "");
          audio.playsInline = true;
          audio.src = SILENT_WAV_DATA_URI;
          audio.volume = 0.01;
          const p = audio.play();
          if (p && typeof p.then === "function") {
            p.then(() => { mediaUnlocked = true; }).catch(() => {});
          } else {
            mediaUnlocked = true;
          }
        }
      } catch (_e) {}
    }
    function unlock(force) {
      primeSilentMedia();
      for (let i = 0; i < contexts.length; i++) {
        const ctx = contexts[i];
        if (!ctx || ctx.state === "closed") continue;
        if (force || ctx.state !== "running") {
          const wasSuspended = ctx.state !== "running";
          try {
            const p = ctx.resume();
            if (p && typeof p.then === "function") {
              p.then(() => {
                if (wasSuspended && ctx.state === "running") runningEpoch += 1;
              }).catch(() => {});
            } else if (wasSuspended && ctx.state === "running") {
              runningEpoch += 1;
            }
          } catch (_e) {}
          try {
            if (typeof ctx.createBuffer === "function" && typeof ctx.createBufferSource === "function") {
              const buf = ctx.createBuffer(1, 1, ctx.sampleRate || 22050);
              const src = ctx.createBufferSource();
              src.buffer = buf;
              src.connect(ctx.destination);
              if (typeof src.start === "function") src.start(0);
            }
          } catch (_e) {}
        }
      }
    }
    win.__cvUnlockWebAudio = () => unlock(true);
    win.__cvResumeWebAudioIfSuspended = () => unlock(false);
    win.__cvWebAudioEpoch = () => runningEpoch;
    if (typeof win.addEventListener === "function") {
      const onGesture = () => unlock(false);
      win.addEventListener("touchend", onGesture, { capture: true, passive: true });
      win.addEventListener("pointerup", onGesture, { capture: true, passive: true });
      win.addEventListener("click", onGesture, { capture: true, passive: true });
      win.addEventListener("keydown", onGesture, { capture: true, passive: true });
    }
    if (doc && typeof doc.addEventListener === "function") {
      doc.addEventListener("visibilitychange", () => {
        if (!doc.hidden) unlock(false);
      });
    }
  }
  function prepare(doc, win, config) {
    installAudioUnlock(doc, win);
    const mobile = isMobile(win);
    const state = { mobile, phase: "loading_engine", startedAt: win.performance.now(), transitions: [], canvasPixels: 0 };
    win.__cvR41Startup = state;
    const transition = phase => {
      if (state.fatal && phase !== "failed") return;
      state.phase = phase;
      state.transitions.push({ phase, at: win.performance.now() });
      doc.dispatchEvent(new win.CustomEvent("crackveil-startup", { detail: { phase } }));
    };
    state.transition = transition;
    state.fail = error => {
      state.fatal = true;
      state.error = String(error && error.message || error);
      transition("failed");
    };
    config.unloadAfterInit = true;
    const canvas = doc.getElementById("canvas");
    if (mobile && canvas) {
      config.canvasResizePolicy = 0;
      function resize() {
        const width = Math.max(1, Math.floor(win.innerWidth));
        const height = Math.max(1, Math.floor(win.innerHeight));
        const scale = Math.min(1, Math.sqrt(921600 / (width * height)));
        const targetWidth = Math.max(1, Math.floor(width * scale));
        const targetHeight = Math.max(1, Math.floor(height * scale));
        if (canvas.width !== targetWidth) canvas.width = targetWidth;
        if (canvas.height !== targetHeight) canvas.height = targetHeight;
        state.canvasPixels = targetWidth * targetHeight;
        state.renderScale = scale;
      }
      resize();
      let resizePending = false;
      const queueResize = () => {
        if (resizePending) return;
        resizePending = true;
        win.requestAnimationFrame(() => { resizePending = false; resize(); });
      };
      win.addEventListener("resize", queueResize);
      win.addEventListener("orientationchange", queueResize);
      if (win.visualViewport) win.visualViewport.addEventListener("resize", queueResize);
    }
    return state;
  }
  async function start(engine, config, progress, state) {
    const ensureAlive = () => { if (state.fatal) throw new Error(state.error || "startup failed"); };
    try {
      if (!state.mobile) {
        await engine.startGame({ onProgress: progress });
      } else {
        // Supported Engine API: compile first, then allocate the package.
        state.transition("loading_engine");
        await engine.init(config.executable);
        ensureAlive();
        state.transition("loading_pack");
        await engine.preloadFile(config.mainPack, config.mainPack);
        ensureAlive();
        state.transition("initializing");
        const args = ["--main-pack", config.mainPack].concat(config.args || []);
        await engine.start({ args, onProgress: progress });
      }
      ensureAlive();
      state.transition("ready");
    } catch (error) {
      state.fail(error);
      throw error;
    }
  }
  const api = { isMobile, prepare, start };
  root.CrackveilMobileStartup = api;
  if (typeof module === "object" && module.exports) module.exports = api;
})(typeof window === "object" ? window : globalThis);
