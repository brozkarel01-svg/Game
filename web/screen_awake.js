/* Keep an actively played, visible colony awake on browsers that support it.
 * The Godot scene owns play/pause state and calls window.utrSetPlaying(bool).
 * Browsers can deny or revoke a lock; retry on a gesture or a visible return,
 * never in an animation loop and never while the page is in the background.
 */
(() => {
  'use strict';

  if (typeof window.utrDisposeScreenAwake === 'function') {
    window.utrDisposeScreenAwake();
  }

  let playing = false;
  let pageHidden = false;
  let disposed = false;
  let graphicsLost = false;
  let recoveryOverlay = null;
  let recoveryTitle = null;
  let recoveryBody = null;
  let recoveryButton = null;
  let reloadRequested = false;
  const recoveryText = { ...(window.utrRecoveryText || {}) };
  const canvas = document.getElementById('canvas');
  let held = null;
  let pending = null;
  let releasing = null;

  const wanted = () => playing && !document.hidden && !pageHidden && !graphicsLost && !disposed;
  const supported = () => navigator.wakeLock && typeof navigator.wakeLock.request === 'function';

  function release(lock) {
    // Serialise release and acquisition, including a pause/resume while the
    // browser is still resolving a request. Rejected releases are harmless.
    if (lock.released) return Promise.resolve();
    releasing = Promise.resolve().then(() => lock.release()).catch(() => {
      // Retain a failed-to-release sentinel instead of acquiring a second one.
      if (!lock.released) held = lock;
    });
    const current = releasing;
    return current.finally(() => {
      if (releasing === current) releasing = null;
      if (!pending && wanted()) reconcile();
    });
  }

  function reconcile() {
    if (held && held.released) held = null;
    if (!wanted()) {
      if (held) {
        const lock = held;
        held = null;
        release(lock);
      }
      return;
    }
    if (!supported() || held || pending || releasing) return;

    let returnedForRelease = false;
    // Promise.resolve catches synchronous failures as well as rejected requests.
    pending = Promise.resolve().then(() => wanted() ? navigator.wakeLock.request('screen') : null)
      .then((lock) => {
        if (!lock) return;
        if (!wanted()) {
          returnedForRelease = true;
          return release(lock);
        }
        // A browser may resolve a sentinel which was already released.
        if (lock.released) return;
        held = lock;
        lock.addEventListener('release', () => {
          if (held === lock) held = null;
          // No immediate retry: low power mode and system policies may revoke
          // the lock repeatedly. The next gesture/visibility event can retry.
        }, { once: true });
      })
      .catch(() => {})
      .finally(() => {
        pending = null;
        // If a request resolved during a pause and Resume happened while that
        // sentinel was releasing, honour Resume after cleanup has completed.
        if (returnedForRelease && wanted()) reconcile();
      });
  }

  function setPlaying(value) {
    const next = Boolean(value);
    if (playing === next) return;
    playing = next;
    reconcile();
  }
  function setRecoveryText(title, body, action) {
    recoveryText.title = String(title);
    recoveryText.body = String(body);
    recoveryText.action = String(action);
    if (recoveryTitle) recoveryTitle.textContent = recoveryText.title;
    if (recoveryBody) recoveryBody.textContent = recoveryText.body;
    if (recoveryButton) recoveryButton.textContent = recoveryText.action;
  }

  function showRecovery() {
    if (recoveryOverlay) return;
    recoveryOverlay = document.createElement('div');
    recoveryOverlay.id = 'utr-graphics-recovery';
    recoveryOverlay.setAttribute('role', 'alertdialog');
    recoveryOverlay.setAttribute('aria-modal', 'true');
    recoveryOverlay.setAttribute('aria-labelledby', 'utr-recovery-title');
    Object.assign(recoveryOverlay.style, {
      position: 'fixed', inset: '0', zIndex: '2147483647', display: 'flex',
      alignItems: 'center', justifyContent: 'center', boxSizing: 'border-box',
      background: 'rgba(25, 28, 21, 0.98)', padding: '24px',
      fontFamily: 'system-ui, sans-serif', color: '#e9dfbe', touchAction: 'auto',
    });
    const panel = document.createElement('div');
    Object.assign(panel.style, {
      maxWidth: '380px', width: '100%', padding: '24px', boxSizing: 'border-box',
      border: '1px solid #65704c', borderRadius: '18px', background: '#252d21',
    });
    recoveryTitle = document.createElement('h1');
    recoveryTitle.id = 'utr-recovery-title';
    Object.assign(recoveryTitle.style, { margin: '0 0 16px', fontSize: '24px' });
    recoveryBody = document.createElement('p');
    Object.assign(recoveryBody.style, { margin: '0', fontSize: '17px', lineHeight: '1.5' });
    recoveryButton = document.createElement('button');
    recoveryButton.type = 'button';
    Object.assign(recoveryButton.style, {
      marginTop: '24px', width: '100%', minHeight: '48px', fontSize: '18px',
      background: '#596746', color: '#f1e9d0', border: '1px solid #879362',
      borderRadius: '12px', padding: '10px 16px', cursor: 'pointer',
    });
    recoveryButton.addEventListener('click', () => {
      if (reloadRequested) return;
      reloadRequested = true;
      recoveryButton.disabled = true;
      // Godot cannot rebuild its GPU resources after context loss. The save
      // callback has already run; only an explicit player action reloads it.
      window.location.reload();
    });
    setRecoveryText(recoveryText.title, recoveryText.body, recoveryText.action);
    panel.append(recoveryTitle, recoveryBody, recoveryButton);
    recoveryOverlay.appendChild(panel);
    document.body.appendChild(recoveryOverlay);
    recoveryButton.focus();
  }

  function onGraphicsLost(event) {
    // Run before Godot's own blocking alert. Restoring the browser context
    // alone cannot restore Godot's textures, so keep this overlay until reload.
    event.preventDefault();
    event.stopImmediatePropagation();
    if (graphicsLost || disposed) return;
    graphicsLost = true;
    reconcile();
    try {
      if (typeof window.utrGraphicsLost === 'function') window.utrGraphicsLost();
    } catch (_) {
      // A GPU/process failure may also interrupt checkpointing. Recovery copy
      // promises only the latest saved colony, never an unconfirmed new save.
    }
    showRecovery();
  }

  function onVisibility() { reconcile(); }
  function onPageHide() { pageHidden = true; reconcile(); }
  function onPageShow() { pageHidden = false; reconcile(); }
  function onInteraction() { reconcile(); }

  if (canvas) canvas.addEventListener('webglcontextlost', onGraphicsLost, { capture: true, passive: false });
  document.addEventListener('visibilitychange', onVisibility);
  document.addEventListener('pointerdown', onInteraction, { capture: true, passive: true });
  document.addEventListener('keydown', onInteraction, true);
  window.addEventListener('pagehide', onPageHide);
  window.addEventListener('pageshow', onPageShow);
  window.addEventListener('focus', onInteraction);
  window.utrSetPlaying = setPlaying;
  window.utrSetRecoveryText = setRecoveryText;
  window.utrDisposeScreenAwake = () => {
    disposed = true;
    playing = false;
    if (canvas) canvas.removeEventListener('webglcontextlost', onGraphicsLost, true);
    if (recoveryOverlay) recoveryOverlay.remove();
    document.removeEventListener('visibilitychange', onVisibility);
    document.removeEventListener('pointerdown', onInteraction, true);
    document.removeEventListener('keydown', onInteraction, true);
    window.removeEventListener('pagehide', onPageHide);
    window.removeEventListener('pageshow', onPageShow);
    window.removeEventListener('focus', onInteraction);
    reconcile();
  };
})();
