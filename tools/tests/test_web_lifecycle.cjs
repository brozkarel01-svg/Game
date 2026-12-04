'use strict';
const assert = require('node:assert/strict');
const fs = require('node:fs');
const path = require('node:path');
const vm = require('node:vm');

// Execute the actual embedded bridge instead of maintaining a second copy.
const source = fs.readFileSync(path.resolve(__dirname, '../../scripts/main.gd'), 'utf8');
function scriptStartingWith(prefix) {
  const line = source.split('\n').find(value => value.includes('JavaScriptBridge.eval("' + prefix));
  assert(line, 'Missing lifecycle bridge script: ' + prefix);
  const literal = line.match(/JavaScriptBridge\.eval\((".*")\)/);
  assert(literal, 'Lifecycle bridge must remain a fixed source literal');
  return JSON.parse(literal[1]);
}
const install = scriptStartingWith('window.utrHiddenHandler');
const dispose = scriptStartingWith("document.removeEventListener('visibilitychange'");
class Events {
  constructor() { this.listeners = new Map(); }
  addEventListener(name, handler) {
    if (!this.listeners.has(name)) this.listeners.set(name, new Set());
    this.listeners.get(name).add(handler);
  }
  removeEventListener(name, handler) { this.listeners.get(name)?.delete(handler); }
  emit(name, properties = {}) {
    for (const handler of [...(this.listeners.get(name) || [])]) handler({ type: name, ...properties });
  }
  count(name) { return this.listeners.get(name)?.size || 0; }
}
const window = new Events();
const document = new Events();
document.hidden = false;
const calls = [], playing = [];
window.utrVisibility = hidden => calls.push(hidden);
window.utrGraphicsLost = () => {};
window.utrSetPlaying = active => playing.push(active);
const context = vm.createContext({ window, document });
vm.runInContext(install, context);
assert.equal(document.count('visibilitychange'), 1);
assert.equal(window.count('pagehide'), 1);
assert.equal(window.count('pageshow'), 1);

// A bfcache return may have no accompanying visibilitychange event.
window.emit('pagehide', { persisted: true });
window.emit('pageshow', { persisted: true });
assert.deepEqual(calls, [true, false]);

// Restoring a background tab must not resume the simulation prematurely.
calls.length = 0;
document.hidden = true;
window.emit('pageshow', { persisted: true });
assert.deepEqual(calls, [true]);
document.hidden = false;
document.emit('visibilitychange');
assert.deepEqual(calls, [true, false]);

// Duplicate signals reach the existing idempotent Godot lifecycle handlers;
// tests/test_lifecycle.gd checks that their offline claim happens only once.
calls.length = 0;
document.hidden = true;
document.emit('visibilitychange');
window.emit('pagehide');
document.hidden = false;
document.emit('visibilitychange');
window.emit('pageshow');
assert.deepEqual(calls, [true, true, false, false]);

vm.runInContext(dispose, context);
assert.equal(document.count('visibilitychange'), 0);
assert.equal(window.count('pagehide'), 0);
assert.equal(window.count('pageshow'), 0);
assert.equal(window.utrVisibility, null);
assert.equal(window.utrGraphicsLost, null);
assert.deepEqual(playing, [false]);
const afterExit = calls.length;
document.emit('visibilitychange');
window.emit('pagehide');
window.emit('pageshow');
assert.equal(calls.length, afterExit, 'No callback may reach a freed scene');

window.utrVisibility = hidden => calls.push(hidden);
vm.runInContext(install, context);
assert.equal(window.count('pageshow'), 1, 'Scene replacement must not retain old hooks');
window.emit('pagehide');
window.emit('pageshow');
assert.deepEqual(calls.slice(-2), [true, false]);
console.log('PASS: actual lifecycle bridge bfcache return, hidden restoration, duplicate events and listener cleanup/reinstall');
