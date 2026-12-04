'use strict';
const assert = require('node:assert/strict');
const fs = require('node:fs');
const path = require('node:path');
const vm = require('node:vm');
const source = fs.readFileSync(path.resolve(__dirname, '../../web/screen_awake.js'), 'utf8');

class Events {
  listeners = new Map();
  addEventListener(name, callback, options) {
    const list = this.listeners.get(name) || [];
    list.push({ callback, once: Boolean(options && options.once), capture: options === true || Boolean(options && options.capture) });
    this.listeners.set(name, list);
  }
  removeEventListener(name, callback) {
    this.listeners.set(name, (this.listeners.get(name) || []).filter(item => item.callback !== callback));
  }
  emit(name) {
    const event = {
      type: name, defaultPrevented: false, stopped: false,
      preventDefault() { this.defaultPrevented = true; },
      stopImmediatePropagation() { this.stopped = true; },
    };
    const listeners = [...(this.listeners.get(name) || [])].sort((a, b) => Number(b.capture) - Number(a.capture));
    for (const item of listeners) {
      if (item.once) this.removeEventListener(name, item.callback);
      item.callback(event);
      if (event.stopped) break;
    }
    return event;
  }
}
class Element extends Events {
  style = {};
  children = [];
  attributes = {};
  textContent = '';
  disabled = false;
  constructor(tag) { super(); this.tagName = tag; }
  setAttribute(key, value) { this.attributes[key] = value; }
  append(...nodes) { for (const node of nodes) this.appendChild(node); }
  appendChild(node) { this.children.push(node); node.parent = this; }
  remove() { if (this.parent) this.parent.children = this.parent.children.filter(child => child !== this); }
  focus() { this.focused = true; }
}
function find(node, predicate) {
  if (predicate(node)) return node;
  for (const child of node.children) { const value = find(child, predicate); if (value) return value; }
  return null;
}
class Sentinel extends Events {
  released = false;
  releases = 0;
  constructor(releaseHook) { super(); this.releaseHook = releaseHook; }
  async release() {
    this.releases++;
    if (this.releaseHook) await this.releaseHook();
    this.released = true;
    this.emit('release');
  }
}
function deferred() {
  let resolve, reject;
  const promise = new Promise((yes, no) => { resolve = yes; reject = no; });
  return { promise, resolve, reject };
}
async function flush() {
  for (let i = 0; i < 25; i++) await Promise.resolve();
}
function setup(request, supported = true) {
  const window = new Events();
  const document = new Events();
  document.hidden = false;
  document.body = new Element('body');
  const canvas = new Element('canvas');
  canvas.id = 'canvas';
  document.body.appendChild(canvas);
  document.getElementById = (id) => find(document.body, item => item.id === id);
  document.createElement = (tag) => new Element(tag);
  let reloads = 0;
  window.location = { reload() { reloads++; } };
  window.utrRecoveryText = { title: 'Graphics interrupted', body: 'Continue from your latest saved colony.', action: 'Resume game' };
  const calls = [];
  const navigator = supported ? { wakeLock: { request: (kind) => { calls.push(kind); return request(); } } } : {};
  vm.runInNewContext(source, { window, document, navigator, Promise, Boolean, String, Object });
  return { window, document, canvas, calls, reloads: () => reloads };
}

async function run() {
  // No lock until Godot is running; duplicate gestures/frames share one request.
  let acquired = new Sentinel();
  let delayed = deferred();
  let env = setup(() => delayed.promise);
  await flush();
  assert.equal(env.calls.length, 0);
  env.window.utrSetPlaying(true);
  env.document.emit('pointerdown');
  env.document.emit('keydown');
  env.window.utrSetPlaying(true);
  await flush();
  assert.deepEqual(env.calls, ['screen']);
  delayed.resolve(acquired);
  await flush();
  env.document.emit('pointerdown');
  await flush();
  assert.equal(env.calls.length, 1);
  env.window.utrSetPlaying(false);
  await flush();
  assert.equal(acquired.releases, 1);
  assert(acquired.released);

  // Visibility releases, a visible return reacquires, even with no new touch.
  const sentinels = [];
  env = setup(() => { const value = new Sentinel(); sentinels.push(value); return Promise.resolve(value); });
  env.window.utrSetPlaying(true);
  await flush();
  env.document.hidden = true;
  env.document.emit('visibilitychange');
  env.document.emit('pointerdown');
  await flush();
  assert.equal(env.calls.length, 1);
  assert(sentinels[0].released);
  env.document.hidden = false;
  env.document.emit('visibilitychange');
  await flush();
  assert.equal(env.calls.length, 2);
  env.window.emit('pagehide'); // bfcache event may arrive before document.hidden.
  await flush();
  assert(sentinels[1].released);
  env.document.emit('pointerdown');
  await flush();
  assert.equal(env.calls.length, 2);
  env.window.emit('pageshow');
  await flush();
  assert.equal(env.calls.length, 3);

  // A pending request resolving after a pause is released, never leaked.
  delayed = deferred();
  acquired = new Sentinel();
  env = setup(() => delayed.promise);
  env.window.utrSetPlaying(true);
  await flush();
  env.window.utrSetPlaying(false);
  delayed.resolve(acquired);
  await flush();
  assert.equal(acquired.releases, 1);
  assert.equal(env.calls.length, 1);

  // Quick resume while the old sentinel is releasing serialises acquisition.
  const releaseGate = deferred();
  const old = new Sentinel(() => releaseGate.promise);
  let next = new Sentinel();
  let requests = 0;
  env = setup(() => Promise.resolve(++requests === 1 ? old : next));
  env.window.utrSetPlaying(true);
  await flush();
  env.window.utrSetPlaying(false);
  await flush();
  env.window.utrSetPlaying(true);
  await flush();
  assert.equal(env.calls.length, 1);
  releaseGate.resolve();
  await flush();
  assert.equal(env.calls.length, 2);

  // In-flight acquisition, pause, then resume during its release also recovers.
  const requestGate = deferred();
  const secondReleaseGate = deferred();
  acquired = new Sentinel(() => secondReleaseGate.promise);
  requests = 0;
  env = setup(() => ++requests === 1 ? requestGate.promise : Promise.resolve(new Sentinel()));
  env.window.utrSetPlaying(true);
  await flush();
  env.window.utrSetPlaying(false);
  requestGate.resolve(acquired);
  await flush();
  env.window.utrSetPlaying(true);
  await flush();
  assert.equal(env.calls.length, 1);
  secondReleaseGate.resolve();
  await flush();
  assert.equal(env.calls.length, 2);
  assert.equal(acquired.releases, 1);

  // Denied or revoked locks wait for an external event instead of retrying forever.
  env = setup(() => Promise.reject(new Error('Denied by low power policy')));
  env.window.utrSetPlaying(true);
  await flush();
  assert.equal(env.calls.length, 1);
  env.window.utrSetPlaying(true);
  await flush();
  assert.equal(env.calls.length, 1);
  env.document.emit('pointerdown');
  await flush();
  assert.equal(env.calls.length, 2);
  acquired = new Sentinel();
  env = setup(() => Promise.resolve(acquired));
  env.window.utrSetPlaying(true);
  await flush();
  acquired.released = true;
  acquired.emit('release');
  await flush();
  assert.equal(env.calls.length, 1);

  // A synchronous API failure is also contained. Failed release retains its
  // sentinel, so Resume cannot accidentally acquire a second lock.
  env = setup(() => { throw new Error('Synchronous browser policy failure'); });
  env.window.utrSetPlaying(true);
  await flush();
  assert.equal(env.calls.length, 1);
  acquired = new Sentinel(() => Promise.reject(new Error('Release temporarily failed')));
  env = setup(() => Promise.resolve(acquired));
  env.window.utrSetPlaying(true);
  await flush();
  env.window.utrSetPlaying(false);
  await flush();
  env.window.utrSetPlaying(true);
  await flush();
  assert.equal(env.calls.length, 1);

  // Unsupported browsers stay playable, and disposing removes event retries.
  env = setup(() => { throw new Error('Must not request'); }, false);
  env.window.utrSetPlaying(true);
  env.document.emit('pointerdown');
  await flush();
  assert.equal(env.calls.length, 0);
  delayed = deferred();
  acquired = new Sentinel();
  env = setup(() => delayed.promise);
  env.window.utrSetPlaying(true);
  await flush();
  env.window.utrDisposeScreenAwake();
  delayed.resolve(acquired);
  await flush();
  assert(acquired.released);
  env.document.emit('pointerdown');
  env.window.emit('pageshow');
  env.window.utrSetPlaying(true);
  await flush();
  assert.equal(env.calls.length, 1);

  // A graphics loss saves/pauses first, suppresses Godot's blocking alert and
  // presents a usable DOM recovery interface independently of the dead canvas.
  acquired = new Sentinel();
  env = setup(() => Promise.resolve(acquired));
  env.window.utrSetPlaying(true);
  await flush();
  const order = [];
  env.window.utrGraphicsLost = () => {
    order.push('checkpoint');
    assert.equal(env.document.getElementById('utr-graphics-recovery'), null);
  };
  env.canvas.addEventListener('webglcontextlost', () => order.push('engine-alert'));
  const loss = env.canvas.emit('webglcontextlost');
  assert(loss.defaultPrevented && loss.stopped);
  assert.deepEqual(order, ['checkpoint']);
  const overlay = env.document.getElementById('utr-graphics-recovery');
  assert(overlay);
  assert.equal(overlay.attributes.role, 'alertdialog');
  assert.equal(overlay.attributes['aria-modal'], 'true');
  const button = find(overlay, item => item.tagName === 'button');
  assert(button.focused);
  assert.equal(button.textContent, 'Resume game');
  assert.equal(button.style.minHeight, '48px');
  await flush();
  assert(acquired.released);
  env.canvas.emit('webglcontextlost');
  assert.deepEqual(order, ['checkpoint']);
  assert.equal(env.document.body.children.filter(item => item.id === overlay.id).length, 1);
  env.canvas.emit('webglcontextrestored');
  env.window.emit('pageshow');
  env.document.emit('pointerdown');
  await flush();
  assert.equal(env.calls.length, 1); // No wake lock while graphics are lost.
  assert.equal(env.document.getElementById('utr-graphics-recovery'), overlay);
  assert.equal(env.reloads(), 0); // Never silently reload before the player asks.
  env.window.utrSetRecoveryText('Restored language', 'Translated instructions', 'Continue');
  assert.equal(button.textContent, 'Continue');
  assert.equal(env.document.getElementById('utr-recovery-title').textContent, 'Restored language');
  button.emit('click');
  button.emit('click');
  assert.equal(env.reloads(), 1);
  assert(button.disabled);
  env.window.utrDisposeScreenAwake();
  assert.equal(env.document.getElementById('utr-graphics-recovery'), null);

  // The recovery interface is still available if Godot could not checkpoint.
  env = setup(() => Promise.resolve(new Sentinel()));
  env.window.utrGraphicsLost = () => { throw new Error('Engine interrupted'); };
  env.canvas.emit('webglcontextlost');
  assert(env.document.getElementById('utr-graphics-recovery'));

  console.log('PASS: wake lifecycle/races and graphics-loss checkpoint order, alert suppression, persistent accessible recovery and explicit reload');
}
run().catch(error => { console.error(error); process.exitCode = 1; });
