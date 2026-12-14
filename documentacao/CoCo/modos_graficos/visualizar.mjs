import { M6809 } from './cpu6809.mjs';
import { CoCo } from './port6809.mjs';

const palette = ['#54d400', '#ffea00', '#2655ff', '#ec3322', '#fff2d4', '#40ddd4', '#e44ccf', '#ff8b10'];
const artifactColors = ['#000000', '#238aff', '#ff8c00', '#f7f6ed'];
const stop = 0x1fff;

async function resource(id) {
  const response = await fetch(document.getElementById(id).href);
  if (!response.ok) throw Error(`HTTP ${response.status}`);
  return response;
}

function execute(program, spec, mode) {
  const cpu = new M6809();
  cpu.memory.set(program, spec.origin);
  let sam = 0, offset = 0;
  const write = cpu.write.bind(cpu);
  cpu.write = (address, value) => {
    write(address, value);
    // SAM usa um endereço para limpar e outro para setar cada bit.
    if (address >= 0xffc0 && address <= 0xffd3) {
      const bit = (address - 0xffc0) >> 1;
      const mask = 1 << bit;
      offset = address & 1 ? offset | mask : offset & ~mask;
    }
  };
  cpu.s = 0x3ffc;
  cpu.putWord(cpu.s, stop);
  cpu.run(mode.address, stop);
  sam = offset & 7;
  const base = ((offset >> 3) & 127) * 512;
  if (sam !== mode.sam || cpu.read(0xff22) !== mode.vdg || base !== spec.video) {
    throw Error(`Registradores de vídeo inesperados em ${mode.label}.`);
  }
  return cpu.memory.subarray(base, base + mode.stride * mode.rows);
}

function renderCoCo(canvas, memory, mode, signal = 'composto', textFont) {
  canvas.width = 256;
  canvas.height = 192;
  const ctx = canvas.getContext('2d');
  const scaleX = canvas.width / mode.width;
  const scaleY = canvas.height / mode.height;
  for (let y = 0; y < mode.height; y++) for (let x = 0; x < mode.width; x++) {
    let color;
    if (mode.format === 'text') {
      const code = memory[y * mode.stride + x];
      if (code & 128) {
        const ink = palette[(code >> 4) & 7];
        for (let quadrant = 0; quadrant < 4; quadrant++) {
          ctx.fillStyle = code & (8 >> quadrant) ? ink : '#0c1010';
          ctx.fillRect(x * 8 + (quadrant & 1) * 4, y * 12 + (quadrant >> 1) * 6, 4, 6);
        }
      } else {
        const glyph = textFont[code & 63];
        const inverse = code & 64 ? 255 : 0;
        for (let line = 0; line < 12; line++) for (let bit = 0; bit < 8; bit++) {
          ctx.fillStyle = (glyph[line] ^ inverse) & (128 >> bit) ? palette[0] : '#102509';
          ctx.fillRect(x * 8 + bit, y * 12 + line, 1, 1);
        }
      }
      continue;
    } else if (mode.format === 'sg' || mode.format === 'sg6') {
      const sg6 = mode.format === 'sg6';
      const rows = sg6 ? 3 : mode.sam === 0 ? 2 : 1;
      const byte = memory[Math.floor(y / rows) * mode.stride + (x >> 1)];
      const half = rows === 1 ? (y * scaleY) % 12 < 6 ? 2 : 0 : (rows - 1 - y % rows) * 2;
      const bit = half + (1 - (x & 1));
      const ink = sg6 ? byte >> 6 : (byte >> 4) & 7;
      color = byte & (1 << bit) ? palette[ink] : '#0c1010';
    } else if (mode.format === 'cg') {
      const value = memory[y * mode.stride + (x >> 2)];
      color = palette[4 + ((value >> (6 - (x & 3) * 2)) & 3)];
    } else {
      const value = memory[y * mode.stride + (x >> 3)];
      if (mode.format === 'artifact' && signal !== 'bits') {
        let index = (value >> (6 - (x & 6))) & 3;
        if (signal === 'fase-inversa' && (index === 1 || index === 2)) index ^= 3;
        color = artifactColors[index];
      } else {
        color = value & (128 >> (x & 7)) ? artifactColors[3] : mode.width === 256 ? '#000000' : '#101315';
      }
    }
    ctx.fillStyle = color;
    ctx.fillRect(x * scaleX, y * scaleY, scaleX, scaleY);
  }
}

function renderZX81(canvas, snapshot, zx81) {
  const pointer = zx81.address - zx81.base;
  const [width, height] = snapshot.subarray(pointer, pointer + 2);
  canvas.width = 256;
  canvas.height = 192;
  const ctx = canvas.getContext('2d');
  ctx.fillStyle = '#f3f1e6';
  ctx.fillRect(0, 0, canvas.width, canvas.height);
  const left = (canvas.width - width * 8) / 2;
  const top = (canvas.height - height * 8) / 2;
  for (let row = 0; row < height; row++) for (let col = 0; col < width; col++) {
    const code = snapshot[pointer + 2 + (height - 1 - row) * width + col];
    const glyph = zx81.glyphs[code & 127];
    for (let y = 0; y < 8; y++) for (let x = 0; x < 8; x++) {
      const dots = glyph[y] ^ (code & 128 ? 255 : 0);
      ctx.fillStyle = dots & (128 >> x) ? '#16191b' : '#f3f1e6';
      ctx.fillRect(left + 8 * col + x, top + 8 * row + y, 1, 1);
    }
  }
}

async function main() {
  const [config, code, original, port] = await Promise.all([
    resource('modos-config').then(r => r.json()),
    resource('modos-bin').then(r => r.arrayBuffer()),
    resource('modos-zx81').then(r => r.arrayBuffer()),
    resource('modos-port').then(r => r.arrayBuffer()),
  ]);
  const program = new Uint8Array(code);
  // A mesma chamada a INIMIGOS_DESENHAR que a galeria de criaturas usa.
  const game = new CoCo(new Uint8Array(port));
  const pose = game.enemy(game.enemyRange(5)[0]);
  if (pose.width !== 4 || pose.height !== 32) throw Error('Dimensões inesperadas no sprite do port.');
  program.set(pose.cells, config.portPose - config.origin);
  renderZX81(document.getElementById('escorpiao-zx81'), new Uint8Array(original), config.zx81);
  for (const mode of config.modes) {
    const canvas = document.getElementById(mode.key);
    if (!canvas) throw Error(`Visor ausente em ${mode.label}.`);
    const screen = execute(program, config, mode);
    renderCoCo(canvas, screen, mode, 'composto', config.textFont);
    canvas.dataset.rendered = '6809';
    if (mode.format === 'artifact') {
      const signal = document.getElementById('sinal');
      signal.addEventListener('change', () => renderCoCo(canvas, screen, mode, signal.value));
    }
  }
}

main().catch(error => {
  const status = document.getElementById('status-escorpiao');
  status.hidden = false;
  status.textContent = `Falha ao abrir os binários do Escorpião: ${error.message}`;
  console.error(error);
});
