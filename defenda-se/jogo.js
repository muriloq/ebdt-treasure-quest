const canvas = document.querySelector('#canvas');
const video = document.createElement('canvas');
const display = canvas.getContext('2d');
display.imageSmoothingEnabled = false;
const viewport = document.querySelector('#drop-zone');
const pause = document.querySelector('#pause');
const reset = document.querySelector('#reset');
const fullscreen = document.querySelector('#fullscreen');
const status = document.querySelector('#status');
const error = document.querySelector('#error');
const program = '/programs/defenda-se.p';
let machine;

function call(name, ...args) {
  return machine.ccall('web_' + name, 'number',
    args.map(arg => typeof arg === 'string' ? 'string' : 'number'), args);
}

function showError(problem) {
  status.hidden = true;
  error.textContent = problem.message;
  error.hidden = false;
}

function render() {
  display.drawImage(video, 0, 0, canvas.width, canvas.height);
  requestAnimationFrame(render);
}

function releaseKeys() {
  if (machine) call('key', -1, 0);
}

function setPaused(paused) {
  releaseKeys();
  call('pause', Number(paused));
  pause.setAttribute('aria-pressed', String(paused));
  pause.textContent = paused ? siteText('Continuar', 'Resume') : siteText('Pausar', 'Pause');
  status.textContent = paused ? siteText('Em pausa', 'Paused') : '';
  status.hidden = !paused;
  if (!paused) canvas.focus();
}

async function waitForLoad() {
  const deadline = performance.now() + 8000;
  while (call('get_state', 8) === 1 && performance.now() < deadline) {
    await new Promise(resolve => setTimeout(resolve, 40));
  }
  if (call('get_state', 8) !== 2) throw new Error(siteText('O ZX81 não conseguiu carregar Defenda-se.', 'The ZX81 could not load Defenda-se.'));
}

async function load(restart = false) {
  for (const button of [pause, reset, fullscreen]) button.disabled = true;
  error.hidden = true;
  try {
    if (restart) setPaused(false);
    status.textContent = siteText('Carregando o jogo…', 'Loading the game…');
    status.hidden = false;
    if (!call('load_p', program)) {
      throw new Error(siteText('O ZX81 recusou o arquivo do jogo.', 'The ZX81 could not load the game file.'));
    }
    if (!restart) {
      machine.callMain([]);
      requestAnimationFrame(render);
    }
    await waitForLoad();
    for (const button of [pause, reset, fullscreen]) button.disabled = false;
    status.hidden = true;
    canvas.focus();
  } catch (problem) {
    if (restart) reset.disabled = false;
    showError(problem);
  }
}

async function start() {
  try {
    const response = await fetch('defenda-se.p');
    if (!response.ok) throw new Error(siteText('O arquivo de Defenda-se está indisponível.', 'The Defenda-se game file is unavailable.'));
    const data = new Uint8Array(await response.arrayBuffer());
    machine = await createSZ81({
      canvas: video,
      noInitialRun: true,
      keyboardListeningElement: canvas,
      locateFile: file => new URL('../zx81/' + file, document.baseURI).href,
      preRun: [module => {
        module.FS.mkdirTree('/home/web_user');
        module.FS.mkdirTree('/programs');
        module.FS.writeFile(program, data);
      }],
    });
    call('configure', 16, 0, 0);
    await load();
  } catch (problem) {
    showError(problem);
  }
}

pause.addEventListener('click', () => setPaused(pause.getAttribute('aria-pressed') !== 'true'));
reset.addEventListener('click', () => load(true));
fullscreen.addEventListener('click', async () => {
  try {
    if (document.fullscreenElement) await document.exitFullscreen();
    else await viewport.requestFullscreen();
    canvas.focus();
  } catch (problem) {
    showError(problem);
  }
});
canvas.addEventListener('pointerdown', () => canvas.focus());
canvas.addEventListener('blur', releaseKeys);
window.addEventListener('blur', releaseKeys);
start();
