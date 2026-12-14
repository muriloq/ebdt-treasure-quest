// O direcional e o analógico esquerdo compartilham os cinco comandos do jogo.
function watchGamepad(update, active) {
  let previous = 0;
  function send(state) {
    if (state === previous) return;
    update(state, previous);
    previous = state;
  }
  function release() {
    send(0);
  }
  function poll() {
    if (active() && !document.hidden && document.hasFocus()) {
      const pads = navigator.getGamepads();
      const pad = Array.from(pads).find(device => device?.connected);
      if (pad) {
        const pressed = index => pad.buttons[index]?.pressed;
        const [x, y] = pad.axes;
        const standard = pad.mapping === 'standard';
        const left = x < -0.4 || (standard && pressed(14));
        const right = x > 0.4 || (standard && pressed(15));
        const up = y < -0.4 || (standard && pressed(12));
        const down = y > 0.4 || (standard && pressed(13));
        const fire = pressed(0) || (standard && (pressed(1) || pressed(2) || pressed(3)));
        send((fire ? 1 : 0) | (left ? 2 : 0) | (right ? 4 : 0) |
          (down ? 8 : 0) | (up ? 16 : 0));
      } else {
        release();
      }
    } else {
      release();
    }
    requestAnimationFrame(poll);
  }
  if (typeof navigator.getGamepads === 'function') {
    window.addEventListener('blur', release);
    document.addEventListener('visibilitychange', release);
    requestAnimationFrame(poll);
  }
  return release;
}
