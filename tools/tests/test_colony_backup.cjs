'use strict';
const assert = require('node:assert/strict');
const fs = require('node:fs');
const path = require('node:path');
const vm = require('node:vm');
const source = fs.readFileSync(path.resolve(__dirname, '../../web/colony_backup.js'), 'utf8');
const MAX_BYTES = 2 * 1024 * 1024;

function setup() {
  const elements = [], readers = [], urls = [], revoked = [], timers = [], events = [];
  const body = { children: [], appendChild(node) { this.children.push(node); node.parent = this; } };
  class Element {
    constructor(tag) { this.tag = tag; this.style = {}; this.listeners = new Map(); elements.push(this); }
    addEventListener(type, listener) { this.listeners.set(type, listener); }
    removeEventListener(type, listener) { if (this.listeners.get(type) === listener) this.listeners.delete(type); }
    emit(type) { this.listeners.get(type)?.(); }
    click() { this.clicked = true; }
    remove() { if (this.parent) this.parent.children = this.parent.children.filter(node => node !== this); }
  }
  class Reader {
    constructor() { readers.push(this); this.readyState = 0; }
    readAsText(file, encoding) { this.file = file; this.encoding = encoding; this.readyState = 1; }
    abort() { this.aborted = true; this.readyState = 2; this.onabort?.(); }
    resolve(text) { this.result = text; this.readyState = 2; this.onload(); }
    fail() { this.readyState = 2; this.onerror(); }
  }
  const document = { body, createElement: tag => new Element(tag) };
  const window = {};
  const context = vm.createContext({
    window, document, FileReader: Reader, Blob,
    URL: {
      createObjectURL(blob) { const url = 'blob:backup-' + urls.length; urls.push({ url, blob }); return url; },
      revokeObjectURL(url) { revoked.push(url); }
    },
    setTimeout(callback, delay) { timers.push({ callback, delay }); }
  });
  vm.runInContext(source, context);
  window.utrBackupBridge.attach((...args) => events.push(args));
  return { window, document, elements, readers, urls, revoked, timers, events, context,
    get bridge() { return window.utrBackupBridge; },
    pick(file) {
      this.bridge.pick();
      const input = elements.at(-1);
      input.files = file ? [file] : [];
      input.emit('change');
      return input;
    }
  };
}

(async function () {
  const s = setup();
  const payload = '{"colony":"žluťoučký 🌿","text":"</script>\\\""}\n';
  assert.equal(s.bridge.download(payload, 'colony.json'), true);
  assert.equal(s.elements[0].download, 'colony.json');
  assert.equal(s.elements[0].clicked, true);
  assert.equal(await s.urls[0].blob.text(), payload, 'Download must preserve exact data');
  assert.deepEqual(s.revoked, [], 'Download URL must survive its click task');
  s.bridge.dispose();
  assert.deepEqual(s.revoked, [], 'Disposal must not truncate a pending download');
  for (const timer of s.timers.sort((a, b) => a.delay - b.delay)) timer.callback();
  assert.deepEqual(s.revoked, [s.urls[0].url]);
  assert.equal(s.document.body.children.length, 0);
  assert.equal(s.bridge.download(payload, 'colony.json'), false);

  const r = setup(), file = { size: 42, name: 'colony.json' };
  const first = r.pick(file);
  assert.equal(first.accept, '.json,application/json');
  assert.equal(r.readers[0].encoding, 'UTF-8');
  assert.equal(r.document.body.children.length, 0, 'Selected input must be removed');
  r.readers[0].resolve(payload);
  assert.deepEqual(r.events, [['selected', payload]]);
  r.pick(file);
  assert.notEqual(first, r.elements.at(-1), 'Same file must be selectable again');
  r.readers[1].resolve(payload);
  assert.equal(r.events.length, 2);
  r.pick({ size: MAX_BYTES + 1 });
  assert.equal(r.readers.length, 2, 'Oversize must be rejected before FileReader');
  assert.deepEqual(r.events.at(-1), ['failed', 'BACKUP_TOO_LARGE']);
  r.pick({ size: MAX_BYTES });
  r.readers.at(-1).resolve('{}');
  assert.deepEqual(r.events.at(-1), ['selected', '{}'], 'The exact size limit must be accepted');
  r.pick(file);
  r.readers.at(-1).fail();
  assert.deepEqual(r.events.at(-1), ['failed', 'BACKUP_IO_ERROR']);
  r.pick(null);
  assert.deepEqual(r.events.at(-1), ['canceled', '']);
  r.bridge.pick();
  const canceledInput = r.elements.at(-1);
  canceledInput.emit('cancel');
  assert.equal(canceledInput.listeners.size, 0);
  assert.equal(r.document.body.children.length, 0);

  const stale = setup();
  stale.pick(file);
  const old = stale.readers[0];
  stale.pick(file);
  assert.equal(old.aborted, true);
  old.resolve('stale');
  assert.equal(stale.events.length, 0, 'Superseded reader must not report results/cancellation');
  stale.readers[1].resolve('current');
  assert.deepEqual(stale.events, [['selected', 'current']]);
  stale.pick(file);
  const disposed = stale.readers[2];
  stale.bridge.dispose();
  disposed.resolve('too late');
  assert.deepEqual(stale.events, [['selected', 'current']], 'Disposed reader reached a freed callback');
  stale.bridge.pick();
  assert.equal(stale.document.body.children.length, 0);

  const reload = setup();
  reload.bridge.pick();
  const pendingInput = reload.elements[0];
  vm.runInContext(source, reload.context);
  assert.equal(pendingInput.listeners.size, 0, 'Reinitialization must clean old listeners');
  assert.equal(reload.document.body.children.length, 0);

  const failures = setup();
  failures.document.createElement = () => { throw new Error('DOM unavailable'); };
  failures.bridge.pick();
  assert.deepEqual(failures.events, [['failed', 'BACKUP_IO_ERROR']]);
  assert.equal(failures.bridge.download(payload, 'colony.json'), false);
  assert.equal(failures.revoked.length, 1, 'Failed download must release its Blob URL');
  const before = failures.urls.length;
  assert.equal(failures.bridge.download('🌿'.repeat(MAX_BYTES / 4 + 1), 'large.json'), false);
  assert.equal(failures.urls.length, before, 'Download limit must count bytes, not characters');
  console.log('PASS: backup data/download cleanup; read/size/cancel errors; same-file reselection; superseded/disposed callbacks; bridge replacement');
})().catch(error => { console.error(error); process.exitCode = 1; });
