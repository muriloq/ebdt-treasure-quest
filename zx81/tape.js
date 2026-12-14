/* TZX 1.20 waveform decoder. Original code, GPL-2.0-or-later.
 * Timings: https://worldofspectrum.net/TZXformat.html
 * Output: bit 31 = EAR level, bits 0..30 = duration at 3.25 MHz.
 * A zero word means stop the tape until the user presses Play again.
 */
export async function decodeTZX(input) {
  const bytes = input instanceof Uint8Array ? input : new Uint8Array(input);
  if (bytes.length > 32 * 1024 * 1024) throw new Error('Tape exceeds the 32 MiB file limit.');
  let pos = 0;
  function need(n) {
    if (!Number.isSafeInteger(n) || n < 0 || pos + n > bytes.length) throw new Error(`Truncated TZX at byte ${pos}.`);
  }
  function u8() { need(1); return bytes[pos++]; }
  function uint(n) { need(n); let v = 0; for (let i = 0; i < n; i++) v += bytes[pos++] * 2 ** (8 * i); return v; }
  const u16 = () => uint(2), u24 = () => uint(3), u32 = () => uint(4);
  function take(n) { need(n); const v = bytes.subarray(pos, pos + n); pos += n; return v; }
  const signature = [90, 88, 84, 97, 112, 101, 33, 26];
  if (bytes.length < 10 || !signature.every((v, i) => bytes[i] === v)) throw new Error('Invalid TZX signature.');
  pos = 8;
  if (u8() !== 1) throw new Error('Only TZX major version 1 is supported.');
  const minor = u8(), blocks = [];
  while (pos < bytes.length) {
    const offset = pos, id = u8(); let data;
    switch (id) {
      case 0x10: { const pause = u16(), length = u16(); data = {pause, bytes: take(length)}; break; }
      case 0x11: { const pilot = u16(), sync1 = u16(), sync2 = u16(), zero = u16(), one = u16(), count = u16();
        const bits = u8(), pause = u16(), length = u24(); data = {pilot, sync1, sync2, zero, one, count, bits, pause, bytes: take(length)}; break; }
      case 0x12: data = {duration: u16(), count: u16()}; break;
      case 0x13: { const n = u8(); data = {pulses: Array.from({length: n}, u16)}; break; }
      case 0x14: { const zero = u16(), one = u16(), bits = u8(), pause = u16(), length = u24();
        data = {zero, one, bits, pause, bytes: take(length)}; break; }
      case 0x15: { const sample = u16(), pause = u16(), bits = u8(), length = u24(); data = {sample, pause, bits, bytes: take(length)}; break; }
      case 0x18: case 0x19: case 0x2a: case 0x2b: data = {bytes: take(u32())}; break;
      case 0x20: data = {pause: u16()}; break;
      case 0x21: case 0x30: data = {text: new TextDecoder().decode(take(u8()))}; break;
      case 0x22: case 0x25: case 0x27: data = {}; break;
      case 0x23: { let jump = u16(); if (jump >= 32768) jump -= 65536; data = {jump}; break; }
      case 0x24: data = {count: u16()}; break;
      case 0x26: { const n = u16(); data = {calls: Array.from({length: n}, () => { const x = u16(); return x >= 32768 ? x - 65536 : x; })}; break; }
      case 0x28: throw new Error(`TZX selection menu (0x28) at byte ${offset} is not supported.`);
      case 0x31: u8(); data = {text: new TextDecoder().decode(take(u8()))}; break;
      case 0x32: take(u16()); data = {}; break;
      case 0x33: take(u8() * 3); data = {}; break;
      case 0x35: take(16); take(u32()); data = {}; break;
      case 0x5a: take(9); data = {}; break;
      default: throw new Error(`Unsupported TZX block 0x${id.toString(16).padStart(2, '0')} at byte ${offset}.`);
    }
    blocks.push({id, offset, ...data});
  }
  const chunks = [], chunkSize = 65536, limit = 8_000_000;
  let chunk = new Uint32Array(chunkSize), used = 0, total = 0, level = 0, ticks = 0, symbols = 0;
  function segment(duration, value = level) {
    if (!duration) return;
    if (!Number.isFinite(duration) || duration < 0) throw new Error('Invalid tape pulse length.');
    let cycles = Math.max(1, Math.round(duration * 13 / 14)); // 3.5 MHz TZX -> 3.25 MHz ZX81
    ticks += cycles;
    while (cycles > 0) {
      if (total >= limit) throw new Error('Tape waveform exceeds the 8 million segment limit.');
      const n = Math.min(cycles, 0x7fffffff);
      chunk[used++] = (n | (value ? 0x80000000 : 0)) >>> 0; total++;
      cycles -= n;
      if (used === chunkSize) { chunks.push(chunk); chunk = new Uint32Array(chunkSize); used = 0; }
    }
  }
  function stop() {
    if (total >= limit) throw new Error('Tape waveform is too large.');
    chunk[used++] = 0; total++;
    if (used === chunkSize) { chunks.push(chunk); chunk = new Uint32Array(chunkSize); used = 0; }
    level = 0;
  }
  function pulse(n) { if (n <= 0) throw new Error('Zero-length tape pulse.'); segment(n); level ^= 1; }
  function pause(ms) {
    if (!ms) return;
    segment(3500); level = 0;
    if (ms > 1) segment((ms - 1) * 3500);
  }
  function dataBits(data, bits, callback) {
    if (bits < 1 || bits > 8) throw new Error('Invalid number of used bits in TZX.');
    for (let i = 0; i < data.length; i++) for (let b = 7; b >= (i === data.length - 1 ? 8 - bits : 0); b--) callback((data[i] >> b) & 1);
  }
  function encodedData(b) { dataBits(b.bytes, b.bits, bit => { const n = bit ? b.one : b.zero; pulse(n); pulse(n); }); pause(b.pause); }
  function generalized(b) {
    // A separate, bounded reader prevents malformed block lengths crossing into another block.
    const a = b.bytes; let p = 0;
    function read(n) { if (p + n > a.length) throw new Error('Truncated generalized data block.');
      let v = 0; for (let j = 0; j < n; j++) v += a[p++] * 2 ** (8 * j); return v; }
    const ms = read(2), pilotCount = read(4), pilotPulses = read(1), pilotAlphabet = read(1) || 256;
    const count = read(4), pulses = read(1), alphabet = read(1) || 256;
    if (pilotCount > limit || count > limit) throw new Error('Generalized data symbol count is too large.');
    function table(n, max) {
      return Array.from({length: n}, () => ({flags: read(1), pulses: Array.from({length: max}, () => read(2))}));
    }
    function symbol(def) {
      if (++symbols > limit) throw new Error('Tape symbol expansion exceeds the playback limit.');
      if (!def) throw new Error('Invalid generalized data symbol.');
      switch (def.flags & 3) { case 1: level ^= 1; break; case 2: level = 0; break; case 3: level = 1; break; }
      for (const n of def.pulses) { if (!n) break; pulse(n); }
    }
    if (pilotCount) {
      const t = table(pilotAlphabet, pilotPulses);
      for (let i = 0; i < pilotCount; i++) { const index = read(1), repeat = read(2); for (let j = 0; j < repeat; j++) symbol(t[index]); }
    }
    if (count) {
      const t = table(alphabet, pulses), width = Math.ceil(Math.log2(alphabet));
      const n = Math.ceil(count * width / 8);
      if (p + n > a.length) throw new Error('Truncated generalized data stream.');
      const start = p; let bit = 0;
      for (let i = 0; i < count; i++) {
        let index = 0;
        for (let j = 0; j < width; j++, bit++) index = index * 2 + ((a[start + (bit >> 3)] >> (7 - (bit & 7))) & 1);
        symbol(t[index]);
      }
      p += n;
    }
    if (p !== a.length) throw new Error('Invalid generalized data block length.');
    pause(ms);
  }
  async function csw(b) {
    if (b.bytes.length < 10) throw new Error('Truncated CSW block.');
    const v = new DataView(b.bytes.buffer, b.bytes.byteOffset, b.bytes.length);
    const ms = v.getUint16(0, true), rate = b.bytes[2] + b.bytes[3] * 256 + b.bytes[4] * 65536;
    const compression = b.bytes[5], count = v.getUint32(6, true);
    if (!rate || count > limit) throw new Error('Invalid CSW sample rate or pulse count.');
    let a = b.bytes.subarray(10);
    if (compression === 2) {
      if (typeof DecompressionStream === 'undefined') throw new Error('This browser cannot decompress CSW tapes.');
      const reader = new Blob([a]).stream().pipeThrough(new DecompressionStream('deflate')).getReader();
      const parts = []; let size = 0;
      for (;;) { const {value, done} = await reader.read(); if (done) break; size += value.length;
        if (size > 40_000_000) { await reader.cancel(); throw new Error('Decompressed CSW is too large.'); } parts.push(value); }
      a = new Uint8Array(size); let p = 0; for (const part of parts) { a.set(part, p); p += part.length; }
    } else if (compression !== 1) throw new Error('Unsupported CSW compression.');
    let p = 0, n = 0;
    while (p < a.length) {
      let samples = a[p++];
      if (!samples) {
        if (p + 4 > a.length) throw new Error('Truncated CSW pulse.');
        samples = new DataView(a.buffer, a.byteOffset + p, 4).getUint32(0, true); p += 4;
      }
      pulse(samples * 3_500_000 / rate); n++;
    }
    if (n !== count) throw new Error('CSW pulse count does not match its header.');
    pause(ms);
  }
  const loops = [], calls = []; let steps = 0;
  function target(index) {
    if (index < 0 || index >= blocks.length) throw new Error('TZX call is outside the tape.');
    return index - 1;
  }
  for (let i = 0; i < blocks.length; i++) {
    if (++steps > 100_000) throw new Error('TZX control flow exceeds the playback limit.');
    const b = blocks[i];
    switch (b.id) {
      case 0x10: {
        const count = b.bytes[0] < 128 ? 8063 : 3223;
        for (let j = 0; j < count; j++) pulse(2168);
        pulse(667); pulse(735); encodedData({...b, zero: 855, one: 1710, bits: 8}); break;
      }
      case 0x11:
        for (let j = 0; j < b.count; j++) pulse(b.pilot);
        pulse(b.sync1); pulse(b.sync2); encodedData(b); break;
      case 0x12: for (let j = 0; j < b.count; j++) pulse(b.duration); break;
      case 0x13: b.pulses.forEach(pulse); break;
      case 0x14: encodedData(b); break;
      case 0x15:
        if (!b.sample) throw new Error('Invalid direct recording sample duration.');
        dataBits(b.bytes, b.bits, bit => { level = bit; segment(b.sample); }); pause(b.pause); break;
      case 0x18: await csw(b); break;
      case 0x19: generalized(b); break;
      case 0x20: if (b.pause) pause(b.pause); else stop(); break;
      case 0x23: {
        const next = i + b.jump;
        if (next < 0 || next >= blocks.length) throw new Error('TZX jump is outside the tape.');
        i = next - 1; break;
      }
      case 0x24: if (!b.count || loops.length >= 32) throw new Error('Invalid TZX loop.'); loops.push({start: i, remaining: b.count}); break;
      case 0x25: {
        const loop = loops.at(-1); if (!loop) throw new Error('TZX loop end without start.');
        if (--loop.remaining) i = loop.start; else loops.pop(); break;
      }
      case 0x26:
        if (calls.length >= 32) throw new Error('TZX call stack is too deep.');
        if (b.calls.length) { calls.push({origin: i, offsets: b.calls, next: 1}); i = target(i + b.calls[0]); }
        break;
      case 0x27: {
        const call = calls.at(-1); if (!call) throw new Error('TZX return without call.');
        if (call.next < call.offsets.length) i = target(call.origin + call.offsets[call.next++]);
        else { i = call.origin; calls.pop(); } break;
      }
      case 0x2b: if (b.bytes.length !== 1 || b.bytes[0] > 1) throw new Error('Invalid signal level block.'); level = b.bytes[0]; break;
    }
    if (i < -1 || i >= blocks.length) throw new Error('TZX call is outside the tape.');
    if (steps % 250 === 0) await new Promise(resolve => setTimeout(resolve, 0));
  }
  if (loops.length || calls.length) throw new Error('Unterminated TZX loop or call.');
  if (!total) throw new Error('This TZX contains no playable signal.');
  chunks.push(chunk.subarray(0, used));
  const segments = new Uint32Array(total); let p = 0;
  for (const part of chunks) { segments.set(part, p); p += part.length; }
  return {segments, seconds: ticks / 3_250_000, blocks: blocks.length, version: `1.${minor}`};
}
