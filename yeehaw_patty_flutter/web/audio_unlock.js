// Sound on iPhone and iPad (Safari, and every iOS browser, which all run
// WebKit).
//
// The audio plugin plays each sound through an <audio> element routed into
// a Web Audio context. It makes both of these only after an `await` (the
// file loading), so never inside the tap that asked for the sound. iOS
// only lets a page start sound from inside a tap: a context created later
// stays suspended (silent, no error), and an <audio> element that was never
// touched during a tap refuses to play. That is why the menu theme and the
// voices were silent on iPhone while desktop Chrome, which is more
// forgiving, played them.
//
// The fix, done here in plain script so it runs inside the tap itself:
//   1. Every Web Audio context the page asks for is one shared context,
//      which is resumed (and nudged with a silent sample) on every tap.
//   2. Every tap tops up a small pool of <audio> elements created and
//      loaded inside the tap, so iOS treats them as allowed to play; the
//      plugin's next <audio> elements come from that pool.
//   3. Elements made before the first tap (the menu theme is loaded while
//      the title screen appears) are loaded again inside the tap, which
//      gives them the same permission.
//   4. A play() that iOS refused is tried again inside the next tap, unless
//      the game paused or dropped that sound since.
// Elsewhere (Chrome, Firefox, Android) this changes nothing you can hear:
// one context instead of many, and some elements made a little early.
(function () {
  'use strict';
  var Native = window.AudioContext || window.webkitAudioContext;
  if (!Native) return;

  var shared = null;
  function context() {
    if (shared) return shared;
    shared = new Native();
    // The plugin closes a player's context when it is disposed: the shared
    // one stays open for everyone else.
    shared.close = function () {
      return Promise.resolve();
    };
    return shared;
  }
  function SharedAudioContext() {
    return context();
  }
  SharedAudioContext.prototype = Native.prototype;
  window.AudioContext = SharedAudioContext;
  if (window.webkitAudioContext) window.webkitAudioContext = SharedAudioContext;

  var POOL = 32;
  var pool = [];
  // Elements made outside a tap that have not played yet.
  var unblessed = [];
  // Elements whose play() was refused and that the game still wants playing.
  var refused = new Set();
  var create = document.createElement.bind(document);
  document.createElement = function (tag, options) {
    if (String(tag).toLowerCase() === 'audio') {
      if (pool.length) return pool.pop();
      var made = create(tag);
      unblessed.push(made);
      return made;
    }
    return options === undefined ? create(tag) : create(tag, options);
  };

  var Media = window.HTMLMediaElement && HTMLMediaElement.prototype;
  var play = Media && Media.play;
  var pause = Media && Media.pause;
  if (play && pause) {
    Media.play = function () {
      var el = this;
      el.__ypPlayed = true;
      el.__ypPaused = false;
      var result = play.apply(el, arguments);
      if (result && result.then) {
        result.then(null, function (e) {
          if (e && e.name === 'NotAllowedError' && !el.__ypPaused) refused.add(el);
        });
      }
      return result;
    };
    Media.pause = function () {
      this.__ypPaused = true;
      refused.delete(this);
      return pause.apply(this, arguments);
    };
  }

  // Only events that count as a tap for sound (the HTML "activation"
  // events): a finger going down does not, only lifting it does. Work done
  // in a finger-down event is wasted on iOS, and elements made there would
  // fill the pool without the permission to play.
  var touch = 'ontouchend' in window;
  function activates(e) {
    if (e.type === 'pointerdown') return e.pointerType === 'mouse';
    // On touch screens, wait for touchend (which follows pointerup): it is
    // the one iOS honours.
    if (e.type === 'pointerup') return e.pointerType !== 'mouse' && !touch;
    if (e.type === 'keydown') return e.key !== 'Escape';
    return true; // touchend, mousedown, click
  }

  function unlock(e) {
    if (!activates(e)) return;
    var activation = navigator.userActivation;
    if (activation && !activation.isActive) return;
    var ctx = context();
    if (ctx.state !== 'running') {
      try {
        var resumed = ctx.resume();
        if (resumed && resumed.catch) resumed.catch(function () {});
      } catch (e) {}
    }
    try {
      // The classic iOS unlock: a one-sample silent buffer, started in the tap.
      var source = ctx.createBufferSource();
      source.buffer = ctx.createBuffer(1, 1, 22050);
      source.connect(ctx.destination);
      source.start(0);
    } catch (e) {}
    // Elements made before this tap that never played: loading one again
    // inside the tap is what lets it play later.
    var waiting = unblessed;
    unblessed = [];
    waiting.forEach(function (el) {
      if (el.__ypPlayed || !el.paused) return;
      try {
        el.load();
      } catch (e) {}
    });
    // Sounds the game asked for that iOS refused: start them now.
    if (play) {
      var retry = Array.from(refused);
      refused.clear();
      retry.forEach(function (el) {
        if (!el.paused || el.__ypPaused || !el.src) return;
        try {
          var again = play.call(el);
          if (again && again.catch) again.catch(function () {});
        } catch (e) {}
      });
    }
    while (pool.length < POOL) {
      var el = create('audio');
      try {
        el.load();
      } catch (e) {}
      pool.push(el);
    }
  }

  // Taps, clicks and keys (capture, so nothing the game does first can stop
  // them). touchend is the event iOS counts as a tap.
  ['touchend', 'pointerup', 'pointerdown', 'mousedown', 'click', 'keydown'].forEach(
    function (type) {
      window.addEventListener(type, unlock, { capture: true, passive: true });
    }
  );
})();
