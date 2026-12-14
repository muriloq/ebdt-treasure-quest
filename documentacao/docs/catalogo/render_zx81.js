/* Compõe o primeiro quadro de uma sala a partir de um snapshot .p do EBDT. */
function renderZX81Snapshot(snapshot, config, roomNumber) {
  const {base, addresses} = config;
  const addr = address => addresses[address] ?? address;
  const read = (address, count) => {
    const start = address - base;
    if (start < 0 || start + count > snapshot.length) throw new Error('Snapshot ZX81 incompleto.');
    return snapshot.subarray(start, start + count);
  };
  const data = (address, count) => read(addr(address), count);
  const width = 32, height = 22, stride = 33;
  const grid = new Uint8Array(width * height);
  const position = offset => [(offset - 1) % stride, Math.floor((offset - 1) / stride)];
  const put = (x, y, value) => { grid[y * width + x] = value; };
  const getCell = (x, y) => grid[y * width + x];

  function row(offset, cells) {
    const [x, y] = position(offset);
    if (y < 0 || y >= height || x >= width) return;
    cells.forEach((value, i) => put((x + i) % width, y, value));
  }

  function sprite(offset, address) {
    const [w, h] = read(address, 2);
    const cells = read(address + 2, w * h);
    for (let y = 0; y < h; y++) row(offset - y * stride, cells.subarray(y * w, (y + 1) * w));
  }

  function unpack(bytes, palette) {
    return Array.from(bytes).flatMap(byte => [6, 4, 2, 0].map(shift => palette[(byte >> shift) & 3]));
  }

  const record = read(addr(0x6d88) + 10 * roomNumber, 10);
  const [,, , lakeTreasure, overhead, platforms, floor, obstacles] = record;
  const special = overhead & 0xc0 ? 0 : overhead & 31;
  if (overhead & 0xc0) {
    const cloud = read(addr(0x668b) + (overhead & 31) * 40, 40);
    const cells = unpack(cloud, overhead & 32 ? [0, 0x80, 3, 0x83] : [0, 8, 10, 9]);
    for (let y = 0; y < 5; y++) row(1 + y * stride, cells.slice(y * width, (y + 1) * width));
  }
  const color = floor & 128 ? 0x80 : 0x88;
  const mask = floor & 127;
  const maskBytes = mask ? read(addr(0x6b8b) + (mask - 1) * 4, 4) : [255, 255, 255, 255];
  const floorCells = Array.from(maskBytes).flatMap(byte =>
    Array.from({length: 8}, (_, bit) => byte & (128 >> bit) ? color : 0));
  for (const offset of [0x1ae, 0x1ae + stride]) row(offset, floorCells);

  if (lakeTreasure & 128) {
    const lower = lakeTreasure & 32, dark = lakeTreasure & 64;
    const solid = dark ? 0x80 : 8;
    const [, first] = position(lower ? 0x253 : 0x1f0);
    for (let y = first; y < height; y++) row(1 + y * stride, Array(width).fill(solid));
    const [, top] = position(lower ? 0x211 : 0x1ae);
    const medium = dark ? 0x83 : 9;
    const waves = unpack(data(0x5562, 4), [0, solid, medium, medium]);
    for (let y = 0; y < 2; y++) for (let x = 0; x < width; x++) {
      const existing = getCell(x, top + y);
      if (existing !== 0x88 && (!dark || existing !== 0x80)) put(x, top + y, waves[y * 8 + x % 8]);
    }
  }
  if (obstacles & 8) sprite(lakeTreasure & 32 ? 0x2cd : 0x28b, addr(lakeTreasure & 64 ? 0x59ea : 0x59c4));
  if (obstacles & 128) row(0x1b3, Array(22).fill(floor & 128 ? 0x88 : 0x80));

  if (platforms & 32) {
    const lower = platforms & 16;
    const offset = 0x1bc + (lower ? 0x129 : 0);
    const [x, y] = position(offset);
    if (!lower) {
      for (const [dest, source] of [[3, 4], [-1, -2]]) {
        const value = getCell(x + source, y);
        if (value === 0x80 || value === 0x88) put(x + dest, y, value);
      }
    }
    row(offset, [0x94, 0x96, 0x94]);
    for (let next = y + 1; next < height; next++) put(x + 1, next, 0x83);
  }

  const spiders = overhead & 0xc0 ? 0 : (overhead >> 3) & 3;
  if (spiders) {
    const [origin, spacing] = [[0, 0], [0x10, 0], [0x0a, 0x0d], [7, 0x0a]][spiders];
    for (let i = 0; i < spiders; i++) {
      const offset = origin + i * spacing;
      const length = data(0x5f4e, 1)[0] + (overhead & (4 >> i) ? 9 : 0);
      for (let y = 0; y < length; y++) row(offset + y * stride, [0x85]);
      const body = offset + length * stride + 0x81;
      sprite(body, addr(0x5f22));
      sprite(body + 2 * stride, addr(0x5f02));
    }
  }
  if (obstacles & 4) {
    const moves = [0, 1, stride + 1, stride, stride - 1, -1];
    let offset = 0x0b;
    for (let ptr = addr(0x517a); ; ptr++) {
      const code = read(ptr, 1)[0];
      if (code & 128) break;
      offset += moves[code >> 4];
      row(offset, [(code & 7) | ((code & 8) << 4)]);
    }
  }

  const crocodiles = obstacles & 3;
  const [start, step] = [[0, 0], [0x1fe, 0], [0x1f9, 9], [0x1f6, 8]][crocodiles];
  for (let i = 0; i < crocodiles; i++) sprite(start + i * step, addr(0x581e));
  [0x18e, 0x1a8, 0x2b7, 0x2d1].forEach((offset, i) => {
    if (platforms & (8 >> i)) sprite(offset, addr(0x56d0));
  });
  if (obstacles & 64) {
    const count = obstacles & 16 ? 3 : 2;
    const start = (count === 3 ? 0x193 : 0x197) + (obstacles & 32 ? 0x129 : 0);
    for (let i = 0; i < count; i++) for (let j = 0; j < 3; j++) {
      sprite(start + i * 8 - j * 2 * stride, addr(0x5b1f));
    }
  }

  if (special === 4 || special === 5) {
    const solid = overhead & 32 ? 0x80 : 8;
    const ceiling = special === 5 ? 11 : 2;
    const origin = special === 5 ? 0x172 : 0x49;
    for (let y = 0; y < ceiling; y++) row(1 + y * stride, Array(width).fill(solid));
    for (let column = 0; column < 5; column++) {
      const extended = column % 2 === 0;
      const tip = origin + column * 4 + (extended ? 11 * stride : 0);
      const [x, y] = position(tip);
      if (y < height) row(tip, Array(4).fill(extended ? getCell(x, y) : 0));
      for (let next = Math.min(y, height) - 1; next >= ceiling; next--) {
        if (getCell(x, next) === solid) break;
        row(1 + x + next * stride, Array(4).fill(solid));
      }
    }
  }
  const treasure = lakeTreasure & 7;
  if (treasure) sprite(lakeTreasure & 8 ? 0x2d0 : 0x1a7, addr(0x64aa) + 12 * (treasure - 1));
  [0, 1, 8, 9].forEach((slot, i) => {
    const kind = record[slot] & 15;
    if (kind) {
      const offset = 0x18d + 2 * (record[slot] >> 4) + (i >= 2 ? 0x129 : 0);
      sprite(offset, config.creatures[kind - 1]);
    }
  });
  if (special === 7) {
    sprite(0x109, addr(0x5ce4));
    row(0x13e, [3, 1]);
    sprite(0x154, addr(0x5dbe));
    row(0x19e, [0x87]);
    sprite(0x1c0, addr(0x5dc6));
    sprite(0x1db, addr(0x5dd2));
  }
  return grid;
}
