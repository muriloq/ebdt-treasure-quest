import {decodeTZX} from './tape.js?v=1aae02e13b8e5e1e';
const $ = id => document.getElementById(id);
const canvas = $('canvas');
// Scale the full SDL frame to the display canvas without smoothing.
const sdlCanvas = document.createElement('canvas');
const display = canvas.getContext('2d');
display.imageSmoothingEnabled = false;
function presentFrame() {
  display.drawImage(sdlCanvas, 0, 0, canvas.width, canvas.height);
  requestAnimationFrame(presentFrame);
}
const siteLabel = globalThis.siteText ?? (portuguese => portuguese);
const defaultProgram = 'ebdt2019-demo313.p';
let emulator, started = false, busy = false, paused = false, tape = null, loadedName = '', typing = false, shiftLatched = false;
let soundOn = true;
const held = new Set();
const settings = () => [Number($('ram').value), Number($('sound').value), Number($('m1').checked)];
const call = (name, ...args) => emulator.ccall(`web_${name}`, 'number', args.map(v => typeof v === 'string' ? 'string' : 'number'), args);
const wait = ms => new Promise(resolve => setTimeout(resolve, ms));
function status(text) {
  const indicator = $('status');
  indicator.textContent = text;
  indicator.parentElement.hidden = !text;
}
function fail(error) {
  $('error').textContent = error.message || String(error); $('error').hidden = false;
  console.error('[sz81]', error);
  $('error').scrollIntoView?.({block: 'nearest'});
}
function clearError() { $('error').hidden = true; }
try {
  const saved = JSON.parse(localStorage.getItem('sz81-settings'));
  if (saved && [1, 2, 4, 16, 32, 48, 56].includes(saved[0]) && [0, 1, 2, 3].includes(saved[1])) {
    $('ram').value = saved[0]; $('sound').value = saved[1]; $('m1').checked = !!saved[2];
  }
} catch { /* Settings are optional when local storage is unavailable. */ }

async function start() {
  if (started || busy) return;
  busy = true; clearError(); status(siteLabel('Iniciando o emulador…', 'Starting the emulator…'));
  try {
    emulator = await createSZ81({
      canvas: sdlCanvas, noInitialRun: true, keyboardListeningElement: canvas,
      locateFile: path => `${path}?v=${document.documentElement?.dataset?.build || 'dev'}`,
      wasmBinary: globalThis.SZ81_WASM_BASE64
        ? Uint8Array.from(atob(globalThis.SZ81_WASM_BASE64), char => char.charCodeAt(0)) : undefined,
      print: text => console.log('[sz81]', text),
      printErr: text => console.warn('[sz81]', text),
      onAbort: reason => { status(siteLabel('Emulador interrompido', 'Emulator stopped')); fail(new Error(siteLabel(`Erro no emulador: ${reason}`, `Emulator error: ${reason}`))); },
      preRun: [module => {
        module.FS.mkdirTree('/home/web_user');
        module.FS.mkdirTree('/programs');
      }],
    });
    globalThis.sz81 = emulator;
    // This program needs expanded RAM; keep larger selections and sound preferences.
    if (Number($('ram').value) < 32) $('ram').value = '32';
    call('configure', ...settings());
    call('tape_fast', Number($('tape-fast').checked));
    call('sound', Number(soundOn));
    let programBytes;
    if (globalThis.EBDT_PROGRAM_BASE64) {
      programBytes = Uint8Array.from(atob(globalThis.EBDT_PROGRAM_BASE64), char => char.charCodeAt(0));
    } else {
      const response = await fetch(defaultProgram, {cache: 'no-cache'});
      if (!response.ok) throw new Error(siteLabel('Não foi possível baixar o arquivo do jogo.', 'Could not download the game file.'));
      programBytes = new Uint8Array(await response.arrayBuffer());
    }
    const programPath = `/programs/atual/${defaultProgram}`;
    emulator.FS.mkdirTree('/programs/atual');
    emulator.FS.writeFile(programPath, programBytes);
    if (!call('load_p', programPath)) throw new Error(siteLabel('Não foi possível iniciar a carga do jogo.', 'Could not begin loading the game.'));
    emulator.callMain([]);
    started = true;
    requestAnimationFrame(presentFrame);
    status(siteLabel(`Carregando ${defaultProgram}…`, `Loading ${defaultProgram}…`));
    await until(() => call('get_state', 8) !== 1, 5000, siteLabel('O jogo demorou para carregar.', 'The game took too long to load.'));
    if (call('get_state', 8) !== 2) throw new Error(siteLabel('Não foi possível ler o arquivo do jogo.', 'Could not read the game file.'));
    loadedName = defaultProgram; $('file-name').textContent = loadedName;
    status(''); canvas.focus();
  } catch (error) {
    fail(error); status(started ? siteLabel('Não foi possível carregar o jogo', 'Could not load the game') : siteLabel('Não foi possível iniciar o emulador', 'Could not start the emulator'));
  } finally {
    busy = false;
    if (started) for (const id of ['upload', 'pause', 'sound-toggle', 'reset', 'fullscreen', 'apply']) $(id).disabled = false;
  }
}
const gamepadKeys = [48, 53, 56, 54, 55]; // 0 (pulo), 5, 8, 6 e 7
const releaseGamepad = watchGamepad((state, previous) => {
  gamepadKeys.forEach((code, index) => {
    const bit = 1 << index;
    if ((state ^ previous) & bit) call('key', code, Number(Boolean(state & bit)));
  });
}, () => started && !paused && !typing && !busy && document.activeElement === canvas);

function releaseKeys() {
  releaseGamepad();
  if (emulator) call('key', -1, 0);
  shiftLatched = false;
  held.clear(); document.querySelectorAll('.key.active').forEach(key => key.classList.remove('active'));
  document.querySelector('[data-code="1249"]')?.setAttribute('aria-pressed', 'false');
}
function key(code, down) {
  if (!started || paused) return;
  if (down) held.add(code); else held.delete(code);
  call('key', code, Number(down));
}
window.addEventListener('blur', releaseKeys);
document.addEventListener('visibilitychange', () => { if (document.hidden) releaseKeys(); });
canvas.addEventListener('blur', releaseKeys);
canvas.addEventListener('pointerdown', () => canvas.focus());
canvas.addEventListener('contextmenu', event => event.preventDefault());
$('pause').addEventListener('click', () => {
  releaseKeys(); paused = !paused; call('pause', Number(paused));
  $('pause').textContent = paused ? siteLabel('Continuar', 'Resume') : siteLabel('Pausar', 'Pause'); status(paused ? siteLabel('Em pausa', 'Paused') : siteLabel('Em execução', 'Running'));
  if (!paused) canvas.focus();
});
$('sound-toggle').addEventListener('click', () => {
  if (!started) return;
  releaseKeys(); soundOn = !soundOn;
  call('sound', Number(soundOn));
  $('sound-toggle').textContent = soundOn ? siteLabel('Som ligado', 'Sound on') : siteLabel('Som desligado', 'Sound off');
  $('sound-toggle').setAttribute('aria-pressed', String(soundOn));
  canvas.focus();
});
function resume() {
  if (paused) { paused = false; call('pause', 0); $('pause').textContent = siteLabel('Pausar', 'Pause'); }
}
$('reset').addEventListener('click', () => {
  resume(); releaseKeys(); call('tape_control', 0); call('reset'); status(siteLabel('Computador reiniciado', 'Computer reset')); canvas.focus();
});
$('settings').addEventListener('submit', event => {
  event.preventDefault(); if (!started || busy) return;
  resume(); releaseKeys(); call('tape_control', 0); call('configure', ...settings());
  try { localStorage.setItem('sz81-settings', JSON.stringify(settings())); } catch { /* Optional. */ }
  status('Settings applied · machine reset'); canvas.focus();
});
$('fullscreen').addEventListener('click', async () => {
  try {
    if (document.fullscreenElement) await document.exitFullscreen();
    else await $('drop-zone').requestFullscreen();
    canvas.focus();
  } catch (error) { fail(error); }
});
async function openFile(file) {
  if (!started || busy || typing || !file) return;
  busy = true; clearError(); releaseKeys(); resume();
  let startTape = false;
  status(`Reading ${file.name}…`);
  try {
    const extension = file.name.split('.').pop().toLowerCase();
    if (!['p', 'tzx'].includes(extension)) throw new Error('Choose a .p program or a .tzx tape.');
    if (!file.size || file.size > 32 * 1024 * 1024) throw new Error('Choose a nonempty file smaller than 32 MiB.');
    const data = new Uint8Array(await file.arrayBuffer());
    if (extension === 'p') {
      if (data.length < 116) throw new Error('This .p file is too short to contain ZX81 system variables.');
      const ram = call('get_state', 0);
      if (data.length > Math.min(ram, 48) * 1024 - 13) throw new Error('The .p file does not fit the machine RAM and stack. Increase RAM and apply settings first.');
      emulator.FS.writeFile('/programs/upload.p', data);
      call('tape_mount', 0, 0); tape = null;
      if (!call('load_p', '/programs/upload.p')) throw new Error('The emulator rejected the program.');
      status('Loading program…');
      await until(() => call('get_state', 8) !== 1, 5000, 'The emulator did not acknowledge the program load.');
      if (call('get_state', 8) !== 2) throw new Error('The emulator could not read the program.');
      $('tape-controls').hidden = true; status('Program loaded');
    } else {
      status('Decoding tape…');
      // Decode fully before replacing the current tape, so rejected files leave it intact.
      const decoded = await decodeTZX(data);
      const pointer = emulator._malloc(decoded.segments.byteLength);
      if (!pointer) throw new Error('Not enough memory for this tape.');
      emulator.HEAPU32.set(decoded.segments, pointer >>> 2);
      call('tape_mount', pointer, decoded.segments.length); tape = decoded;
      $('tape-controls').hidden = false; $('tape-progress').value = 0;
      const minutes = Math.floor(decoded.seconds / 60), seconds = Math.round(decoded.seconds % 60);
      $('tape-status').textContent = `${decoded.blocks} blocks · ${minutes}m ${seconds}s · stopped`;
      status('Tape mounted · preparing LOAD ""…'); startTape = true;
    }
    loadedName = file.name; $('file-name').textContent = loadedName; canvas.focus();
  } catch (error) { fail(error); status('File could not be loaded'); }
  finally { busy = false; $('upload').value = ''; }
  if (startTape) await loadTape();
}
$('upload').addEventListener('change', event => openFile(event.target.files[0]));
for (const type of ['dragenter', 'dragover']) $('drop-zone').addEventListener(type, event => {
  event.preventDefault(); if (started) $('drop-zone').classList.add('dragging');
});
for (const type of ['dragleave', 'drop']) $('drop-zone').addEventListener(type, event => {
  event.preventDefault(); $('drop-zone').classList.remove('dragging');
  if (type === 'drop') openFile(event.dataTransfer.files[0]);
});
async function tap(code, shift = false) {
  let frame = call('get_state', 6);
  try {
    if (shift) key(1249, true);
    key(code, true);
    await until(() => call('get_state', 6) >= frame + 10, 15000,
      'The emulator stopped while entering LOAD. Keep this tab active and retry Load tape.');
  } finally {
    key(code, false);
    if (shift) key(1249, false);
  }
  frame = call('get_state', 6);
  await until(() => call('get_state', 6) >= frame + 10, 15000,
    'The emulator stopped while releasing a key. Keep this tab active and retry Load tape.');
}
function editLine() {
  return call('peek', 0x4014) | (call('peek', 0x4015) << 8);
}
async function until(condition, timeout, message) {
  const deadline = performance.now() + timeout;
  while (!condition()) {
    if (performance.now() >= deadline) throw new Error(message);
    await wait(50);
  }
}
async function loadTape() {
  if (!tape || typing || busy) return;
  typing = true;
  const locked = ['tape-load', 'tape-play', 'tape-rewind', 'pause', 'reset', 'apply', 'upload'];
  locked.forEach(id => $(id).disabled = true);
  clearError(); resume(); releaseKeys();
  try {
    const epoch = call('get_state', 9);
    call('tape_control', 2); call('reset'); status('Entering LOAD ""…');
    await until(() => {
      if (call('get_state', 9) <= epoch || !call('get_state', 21)) return false;
      const line = editLine();
      return line >= 0x407d && line < 0xfffe && call('peek', line) === 0x7f && call('peek', line + 1) === 0x76;
    }, 15000, 'The ZX81 did not become ready for LOAD. Reset the machine and try again.');
    await tap(106); // J: LOAD keyword
    await tap(112, true); await tap(112, true); // two quote marks
    const command = [0xef, 0x0b, 0x0b, 0x7f, 0x76];
    const line = editLine();
    if (!command.every((value, index) => call('peek', line + index) === value)) {
      throw new Error('LOAD "" was not entered correctly. The tape is stopped. Keep this tab active and retry Load tape.');
    }
    await tap(13);
    await until(() => {
      const pc = call('get_state', 7);
      return pc >= 0x0347 && pc < 0x03cb;
    }, 5000, 'The ZX81 did not enter its tape loader. The tape is stopped; retry Load tape.');
    call('tape_control', 1);
    status($('tape-fast').checked ? 'Loading tape · up to 20×' : 'Loading tape at original speed'); canvas.focus();
  } catch (error) {
    releaseKeys(); call('tape_control', 0);
    status('Tape stopped · LOAD did not start'); fail(error);
  }
  finally { typing = false; locked.forEach(id => $(id).disabled = false); }
}
$('tape-load').addEventListener('click', loadTape);
$('tape-play').addEventListener('click', () => {
  resume(); const playing = call('get_state', 2); call('tape_control', playing ? 0 : 1);
  canvas.focus();
});
$('tape-rewind').addEventListener('click', () => { call('tape_control', 2); status('Tape rewound'); canvas.focus(); });
$('tape-fast').addEventListener('change', () => {
  if (emulator) {
    call('tape_fast', Number($('tape-fast').checked));
    if (call('get_state', 2)) status($('tape-fast').checked ? 'Loading tape · up to 20×' : 'Loading tape at original speed');
  }
});
setInterval(() => {
  if (!emulator || !tape) return;
  const playing = call('get_state', 2), position = call('get_state', 3), total = call('get_state', 4);
  $('tape-progress').value = total ? position / total : 0;
  $('tape-play').textContent = playing ? 'Stop' : 'Play';
  const turbo = call('get_state', 22);
  $('tape-status').textContent = `${tape.blocks} blocks · ${Math.round(100 * position / Math.max(total, 1))}% · ${position >= total ? 'finished' : playing ? 'playing' : 'stopped'} · ${turbo ? 'up to 20×' : 'normal speed'}`;
}, 250);

const rows = [
  [['1',''],['2',''],['3',''],['4',''],['5',''],['6',''],['7',''],['8',''],['9',''],['0','DELETE']],
  [['Q','PLOT'],['W','UNPLOT'],['E','REM'],['R','RUN'],['T','RAND'],['Y','RETURN'],['U','IF'],['I','INPUT'],['O','POKE'],['P','PRINT']],
  [['A','NEW'],['S','SAVE'],['D','DIM'],['F','FOR'],['G','GOTO'],['H','GOSUB'],['J','LOAD'],['K','LIST'],['L','LET'],['ENTER','']],
  [['SHIFT',''],['Z','COPY'],['X','CLEAR'],['C','CONT'],['V','CLS'],['B','SCROLL'],['N','NEXT'],['M','PAUSE'],['.',''],['SPACE','BREAK']],
];
for (const row of rows) {
  const div = document.createElement('div'); div.className = 'key-row';
  for (const [label, keyword] of row) {
    const code = label === 'SHIFT' ? 1249 : label === 'ENTER' ? 13 : label === 'SPACE' ? 32 : label.toLowerCase().charCodeAt(0);
    const button = document.createElement('button'); button.type = 'button'; button.className = 'key'; button.dataset.code = code;
    button.setAttribute('aria-label', `${label}${keyword ? `, ${keyword}` : ''}`);
    const small = document.createElement('small'); small.textContent = keyword || '\u00a0';
    const span = document.createElement('span'); span.textContent = label;
    button.append(small, span);
    let pressedAt = 0, pressId = 0;
    function press() {
      if (!started || typing) return;
      pressedAt = performance.now(); pressId++;
      if (label === 'SHIFT') {
        shiftLatched = !shiftLatched; button.classList.toggle('active', shiftLatched);
        key(code, shiftLatched); button.setAttribute('aria-pressed', String(shiftLatched));
      } else { if (shiftLatched) key(1249, true); key(code, true); button.classList.add('active'); }
    }
    async function release() {
      if (label === 'SHIFT') return;
      const expected = pressId;
      await wait(Math.max(0, 100 - (performance.now() - pressedAt)));
      if (pressId !== expected) return;
      key(code, false); button.classList.remove('active');
      if (shiftLatched) {
        shiftLatched = false; key(1249, false);
        const shift = document.querySelector('[data-code="1249"]'); shift.classList.remove('active'); shift.setAttribute('aria-pressed', 'false');
      }
    }
    button.addEventListener('pointerdown', event => { event.preventDefault(); button.setPointerCapture(event.pointerId); press(); });
    button.addEventListener('pointerup', release); button.addEventListener('pointercancel', release);
    // Native button keyboard activation supplies accessible click events (detail = 0).
    button.addEventListener('click', async event => { if (event.detail === 0) { press(); await wait(100); release(); } });
    if (label === 'SHIFT') button.setAttribute('aria-pressed', 'false');
    div.append(button);
  }
  $('keyboard').append(div);
}

void start();
