/* Portable colony files. Save data is never evaluated or sent over the network. */
(function () {
  'use strict';
  const MAX_BYTES = 2 * 1024 * 1024;
  if (window.utrBackupBridge) window.utrBackupBridge.dispose();
  let callback = null;
  let input = null;
  let reader = null;
  let generation = 0;
  let removeInputListeners = null;

  function removeInput() {
    if (removeInputListeners) removeInputListeners();
    removeInputListeners = null;
    if (input) input.remove();
    input = null;
  }

  function cancelPending() {
    generation++;
    removeInput();
    const oldReader = reader;
    reader = null;
    if (oldReader && oldReader.readyState === 1) {
      try { oldReader.abort(); } catch (_) { /* Already finished. */ }
    }
  }

  function finish(token, kind, value) {
    if (token !== generation || !callback) return;
    // Retire this request before notifying Godot. Its callback may open another.
    generation++;
    reader = null;
    removeInput();
    callback(kind, value || '');
  }

  window.utrBackupBridge = {
    attach(nextCallback) {
      cancelPending();
      callback = nextCallback;
    },

    dispose() {
      callback = null;
      cancelPending();
    },

    pick() {
      if (!callback) return;
      cancelPending();
      const token = generation;
      try {
        const picker = document.createElement('input');
        input = picker;
        picker.type = 'file';
        picker.accept = '.json,application/json';
        picker.style.display = 'none';
        // A fresh input also permits choosing the same file on a later attempt.
        const change = function () {
          if (token !== generation || !callback) return;
          const file = picker.files && picker.files[0];
          if (!file) { finish(token, 'canceled'); return; }
          if (file.size > MAX_BYTES) {
            finish(token, 'failed', 'BACKUP_TOO_LARGE');
            return;
          }
          removeInput();
          try {
            const pending = new FileReader();
            reader = pending;
            pending.onload = function () {
              if (typeof pending.result !== 'string') {
                finish(token, 'failed', 'BACKUP_IO_ERROR');
              } else {
                finish(token, 'selected', pending.result);
              }
            };
            pending.onerror = function () { finish(token, 'failed', 'BACKUP_IO_ERROR'); };
            pending.onabort = function () { finish(token, 'canceled'); };
            pending.readAsText(file, 'UTF-8');
          } catch (_) {
            finish(token, 'failed', 'BACKUP_IO_ERROR');
          }
        };
        const cancel = function () { finish(token, 'canceled'); };
        picker.addEventListener('change', change);
        picker.addEventListener('cancel', cancel);
        removeInputListeners = function () {
          picker.removeEventListener('change', change);
          picker.removeEventListener('cancel', cancel);
        };
        document.body.appendChild(picker);
        picker.click();
      } catch (_) {
        finish(token, 'failed', 'BACKUP_IO_ERROR');
      }
    },

    download(payload, filename) {
      if (!callback || typeof payload !== 'string') return false;
      let url = null;
      let anchor = null;
      try {
        const blob = new Blob([payload], { type: 'application/json;charset=utf-8' });
        if (blob.size > MAX_BYTES) return false;
        url = URL.createObjectURL(blob);
        anchor = document.createElement('a');
        anchor.href = url;
        anchor.download = filename || 'under-the-roots-backup.json';
        anchor.style.display = 'none';
        document.body.appendChild(anchor);
        anchor.click();
        // Safari can consume the URL after the click task. Keep it alive long
        // enough for its download handoff even if the game scene is disposed.
        setTimeout(function () { anchor.remove(); }, 1000);
        setTimeout(function () { URL.revokeObjectURL(url); }, 60000);
        return true; // The browser accepted the handoff, not a disk-write receipt.
      } catch (_) {
        if (anchor) anchor.remove();
        if (url) URL.revokeObjectURL(url);
        return false;
      }
    }
  };
})();
