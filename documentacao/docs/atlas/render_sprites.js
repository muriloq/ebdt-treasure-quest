(async () => {
  const status = document.getElementById('sprite-status');
  try {
    const {base, frames, glyphs} = JSON.parse(document.getElementById('sprite-data').textContent);
    const source = await fetch(document.getElementById('source-snapshot').href);
    if (!source.ok) throw new Error(`HTTP ${source.status}`);
    const bytes = new Uint8Array(await source.arrayBuffer());
    const read = (address, count) => {
      const start = address - base;
      if (start < 0 || start + count > bytes.length) throw new Error('Snapshot incompleto.');
      return Array.from(bytes.subarray(start, start + count));
    };
    const rows = (cells, width) => Array.from({length: cells.length / width},
      (_, row) => cells.slice(row * width, (row + 1) * width));
    const readFrame = address => {
      const [width, height] = read(address, 2);
      return rows(read(address + 2, width * height), width).reverse();
    };
    const blank = width => Array(width).fill(0);

    function decode(recipe) {
      if (recipe.sky !== undefined) {
        const pairs = read(recipe.sky, 40).flatMap(value => [6, 4, 2, 0].map(shift => (value >> shift) & 3));
        const layer = palette => rows(pairs.map(code => palette[code]), 32);
        return [[...layer([0, 8, 10, 9]), blank(32), ...layer([0, 128, 3, 131])]];
      }
      if (recipe.walk !== undefined) {
        const head = read(recipe.walk, 6);
        const frames = recipe.frames.map(address => rows(head.concat(read(address, 6)), 3));
        if (recipe.rope !== undefined) frames.push(rows(read(recipe.rope, 12), 3));
        return frames;
      }
      let frames = recipe.frames.map(readFrame);
      if (recipe.spider !== undefined) {
        const body = readFrame(recipe.spider);
        frames = frames.map(mouth => body.concat(mouth));
        if (recipe.wire !== undefined) {
          const lengths = [];
          for (let ptr = recipe.wire, length; (length = read(ptr, 1)[0]) !== 0xc9; ptr++) lengths.push(length);
          const width = body[0].length;
          const wire = blank(width);
          wire[width >> 1] = 0x85;
          const longest = Math.max(...lengths);
          return lengths.map((length, index) => Array(length - 1).fill(wire)
            .concat(frames[index % frames.length], Array(longest - length).fill(blank(width))));
        }
      }
      if (recipe.swim) {
        const lanes = frames.map((frame, index) => frame.map(row =>
          Array(32 - row.length).fill(index ? 128 : 8).concat(row)));
        const water = lanes[0].concat([blank(32)], lanes[1]);
        return Array.from({length: 32}, (_, step) =>
          water.map(row => row.slice(step).concat(row.slice(0, step))));
      }
      return frames;
    }

    function paint(canvas, frames, dimensions = frames) {
      const cell = 8, scale = 2;
      const tileWidth = Math.max(...dimensions.flatMap(frame => frame.map(row => row.length))) * cell + 4;
      const tileHeight = Math.max(...dimensions.map(frame => frame.length)) * cell + 4;
      if (canvas.width !== tileWidth * frames.length || canvas.height !== tileHeight) {
        canvas.width = tileWidth * frames.length;
        canvas.height = tileHeight;
        canvas.style.width = `${canvas.width * scale}px`;
      }
      const ctx = canvas.getContext('2d');
      ctx.fillStyle = '#eee';
      ctx.fillRect(0, 0, canvas.width, canvas.height);
      for (const [index, frame] of frames.entries()) {
        for (const [y, row] of frame.entries()) for (const [x, code] of row.entries()) {
          const left = index * tileWidth + Math.floor((tileWidth - row.length * cell) / 2) + x * cell;
          const top = tileHeight - frame.length * cell - 2 + y * cell;
          const glyph = glyphs[code & 127];
          for (let line = 0; line < cell; line++) for (let bit = 0; bit < cell; bit++) {
            const dots = glyph[line] ^ (code & 128 ? 255 : 0);
            ctx.fillStyle = dots & (128 >> bit) ? '#111' : '#fff';
            ctx.fillRect(left + bit, top + line, 1, 1);
          }
        }
      }
    }

    const animations = [];
    for (const canvas of document.querySelectorAll('canvas[data-sprite]')) {
      const name = canvas.dataset.sprite;
      const framesForSprite = decode(frames[name]);
      if (name.endsWith('.gif')) {
        paint(canvas, framesForSprite.slice(0, 1), framesForSprite);
        if (framesForSprite.length > 1) animations.push([canvas, framesForSprite]);
      } else {
        paint(canvas, framesForSprite);
      }
    }
    if (animations.length) {
      const galleryElement = document.getElementById('gallery');
      const visible = new Set();
      const observer = new IntersectionObserver(entries => {
        for (const {target, isIntersecting} of entries) {
          if (isIntersecting) visible.add(target);
          else visible.delete(target);
        }
      });
      for (const [canvas] of animations) observer.observe(canvas);
      setInterval(() => {
        if (document.hidden || galleryElement.classList.contains('still')) return;
        const step = Math.floor(performance.now() / 120);
        for (const [canvas, cycle] of animations) {
          if (visible.has(canvas)) paint(canvas, [cycle[step % cycle.length]], cycle);
        }
      }, 120);
    }
  } catch (error) {
    status.hidden = false;
    status.textContent = `Falha ao carregar os sprites do ZX81: ${error.message}`;
    console.error(error);
  }
})();
