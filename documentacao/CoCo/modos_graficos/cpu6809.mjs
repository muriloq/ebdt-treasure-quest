/** MC6809 interpreter for calling the game's drawing routines.
 * Instruction semantics: Motorola M6809PM (1981), appendix A.
 * No ROM, audio, interrupt scheduling or cycle-accurate hardware is required here.
 * Unsupported instructions fail explicitly; execution always has a step budget.
 */
export class M6809 {
  memory = new Uint8Array(65536);
  a = 0; b = 0; x = 0; y = 0; u = 0; s = 0; pc = 0; dp = 0; cc = 0;
  get d()         { return this.a * 256 + this.b; }
  set d(v        ) { this.a = (v >> 8) & 255; this.b = v & 255; }
  read(p        )         { return this.memory[p & 65535]; }
  word(p        )         { return this.read(p) * 256 + this.read(p + 1); }
  write(p        , v        ) { this.memory[p & 65535] = v; }
  putWord(p        , v        ) { this.write(p, v >> 8); this.write(p + 1, v); }
  byte()         { const v = this.read(this.pc); this.pc = (this.pc + 1) & 65535; return v; }
  nextWord()         { return this.byte() * 256 + this.byte(); }
  signed(v        , bits = 8)         { return v & (1 << (bits - 1)) ? v - 2 ** bits : v; }
  flag(mask        , yes                  ) { this.cc = yes ? this.cc | mask : this.cc & ~mask; }
  nz(v        , bits = 8)         {
    v &= bits === 8 ? 255 : 65535;
    this.flag(8, v & (1 << (bits - 1))); this.flag(4, v === 0); return v;
  }
  load(v        , bits = 8)         { this.cc &= ~2; return this.nz(v, bits); }
  add(a        , b        , carry = 0, bits = 8)         {
    const r = a + b + carry, sign = 1 << (bits - 1);
    this.flag(1, r >= 2 ** bits); this.flag(2, ~(a ^ b) & (a ^ r) & sign);
    if (bits === 8) this.flag(32, (a ^ b ^ r) & 16);
    return this.nz(r, bits);
  }
  sub(a        , b        , carry = 0, bits = 8)         {
    const r = a - b - carry;
    this.flag(1, r < 0); this.flag(2, (a ^ b) & (a ^ r) & (1 << (bits - 1)));
    return this.nz(r, bits);
  }
  push(v        , stack            = 's') { this[stack] = (this[stack] - 1) & 65535; this.write(this[stack], v); }
  pushWord(v        , stack            = 's') { this.push(v, stack); this.push(v >> 8, stack); }
  pull(stack            = 's')         { const v = this.read(this[stack]); this[stack] = (this[stack] + 1) & 65535; return v; }
  pullWord(stack            = 's')         { return this.pull(stack) * 256 + this.pull(stack); }
  indexed()         {
    const post = this.byte(), reg = (['x', 'y', 'u', 's']         )[(post >> 5) & 3];
    const base = this[reg];
    if (!(post & 128)) return (base + this.signed(post & 31, 5)) & 65535;
    let address        ;
    switch (post & 15) {
      case 0: address = base; this[reg] = (base + 1) & 65535; break;
      case 1: address = base; this[reg] = (base + 2) & 65535; break;
      case 2: address = this[reg] = (base - 1) & 65535; break;
      case 3: address = this[reg] = (base - 2) & 65535; break;
      case 4: address = base; break;
      case 5: address = base + this.signed(this.b); break;
      case 6: address = base + this.signed(this.a); break;
      case 8: address = base + this.signed(this.byte()); break;
      case 9: address = base + this.signed(this.nextWord(), 16); break;
      case 11: address = base + this.d; break;
      case 12: { const delta = this.signed(this.byte()); address = this.pc + delta; break; }
      case 13: { const delta = this.signed(this.nextWord(), 16); address = this.pc + delta; break; }
      case 15: if (post !== 0x9f) throw Error('Invalid indexed address'); address = this.nextWord(); break;
      default: throw Error(`Indexed postbyte $${post.toString(16)}`);
    }
    return (post & 16 ? this.word(address) : address) & 65535;
  }
  condition(code        )          {
    const c = !!(this.cc & 1), v = !!(this.cc & 2), z = !!(this.cc & 4), n = !!(this.cc & 8);
    return [true, false, !(c || z), c || z, !c, c, !z, z, !v, v, !n, n, n === v, n !== v, !z && n === v, z || n !== v][code];
  }
  getReg(code        )         {
    const regs = [this.d, this.x, this.y, this.u, this.s, this.pc, 0xffff, 0xffff, this.a, this.b, this.cc, this.dp];
    if (![0,1,2,3,4,5,8,9,10,11].includes(code)) throw Error('Invalid register');
    return regs[code];
  }
  setReg(code        , v        ) {
    switch (code) {
      case 0: this.d = v; break; case 1: this.x = v & 65535; break; case 2: this.y = v & 65535; break;
      case 3: this.u = v & 65535; break; case 4: this.s = v & 65535; break; case 5: this.pc = v & 65535; break;
      case 8: this.a = v & 255; break; case 9: this.b = v & 255; break; case 10: this.cc = v & 255; break;
      case 11: this.dp = v & 255; break; default: throw Error('Invalid register');
    }
  }
  unary(op        , value        )         {
    const carry = this.cc & 1;
    let r = value;
    switch (op) {
      case 0: return this.sub(0, value);
      case 3: this.flag(1, true); return this.load(~value);
      case 4: this.flag(1, value & 1); r = value >>> 1; this.nz(r); return r;
      case 6: this.flag(1, value & 1); r = (value >>> 1) | (carry << 7); this.nz(r); return r;
      case 7: this.flag(1, value & 1); r = (value >>> 1) | (value & 128); this.nz(r); return r;
      case 8: case 9: {
        const half = this.cc & 32;
        const result = this.add(value, value, op === 9 ? carry : 0);
        this.cc = (this.cc & ~32) | half;
        return result;
      }
      case 10: this.flag(2, value === 128); return this.nz(value - 1);
      case 12: this.flag(2, value === 127); return this.nz(value + 1);
      case 13: this.load(value); return value;
      case 15: this.cc &= ~3; return this.nz(0);
      default: throw Error(`Unary opcode $${op.toString(16)}`);
    }
  }
  step() {
    const start = this.pc;
    let op = this.byte(), page = 0;
    if (op === 16 || op === 17) { page = op; op = this.byte(); }
    if (op >= 0x20 && op <= 0x2f) {
      const offset = page ? this.signed(this.nextWord(), 16) : this.signed(this.byte());
      if (this.condition(op & 15)) this.pc = (this.pc + offset) & 65535;
      return;
    }
    if (!page && (op < 16 || (op >= 0x40 && op < 0x80))) {
      const mode = op >> 4, low = op & 15;
      if (mode === 4 || mode === 5) {
        const reg = mode === 4 ? 'a' : 'b', v = this.unary(low, this[reg]);
        if (low !== 13) this[reg] = v;
      } else {
        const ea = mode === 0 ? (this.dp << 8) | this.byte() : mode === 6 ? this.indexed() : this.nextWord();
        if (low === 14) this.pc = ea;
        else { const v = this.unary(low, this.read(ea)); if (low !== 13) this.write(ea, v); }
      }
      return;
    }
    if (op >= 0x80) {
      const low = op & 15, bankB = !!(op & 64), mode = (op >> 4) & 3;
      if (!page && op === 0x8d) { const offset = this.signed(this.byte()); this.pushWord(this.pc); this.pc = (this.pc + offset) & 65535; return; }
      const wide = [3,12,14,15].includes(low) || (bankB && low === 13);
      let ea = 0;
      if (mode === 0) { ea = this.pc; this.pc = (this.pc + (wide ? 2 : 1)) & 65535; }
      else ea = mode === 1 ? (this.dp << 8) | this.byte() : mode === 2 ? this.indexed() : this.nextWord();
      const value = wide ? this.word(ea) : this.read(ea);
      if (page) {
        if (page === 16 && low === 3 && !bankB) this.sub(this.d, value, 0, 16);
        else if (page === 17 && low === 3 && !bankB) this.sub(this.u, value, 0, 16);
        else if (page === 17 && low === 12 && !bankB) this.sub(this.s, value, 0, 16);
        else if (page === 16 && low === 12 && !bankB) this.sub(this.y, value, 0, 16);
        else if (page === 16 && (low === 14 || low === 15)) {
          const reg = bankB ? 's' : 'y';
          if (low === 14) this[reg] = this.load(value, 16); else this.putWord(ea, this.load(this[reg], 16));
        } else throw Error(`Opcode prefix $${page.toString(16)} $${op.toString(16)} at $${start.toString(16)}`);
        return;
      }
      const reg = bankB ? 'b' : 'a', acc = this[reg];
      switch (low) {
        case 0: this[reg] = this.sub(acc, value); break;
        case 1: this.sub(acc, value); break;
        case 2: this[reg] = this.sub(acc, value, this.cc & 1); break;
        case 3: this.d = bankB ? this.add(this.d, value, 0, 16) : this.sub(this.d, value, 0, 16); break;
        case 4: this[reg] = this.load(acc & value); break;
        case 5: this.load(acc & value); break;
        case 6: this[reg] = this.load(value); break;
        case 7: this.write(ea, this.load(acc)); break;
        case 8: this[reg] = this.load(acc ^ value); break;
        case 9: this[reg] = this.add(acc, value, this.cc & 1); break;
        case 10: this[reg] = this.load(acc | value); break;
        case 11: this[reg] = this.add(acc, value); break;
        case 12: if (bankB) this.d = this.load(value, 16); else this.sub(this.x, value, 0, 16); break;
        case 13: if (bankB) this.putWord(ea, this.load(this.d, 16)); else { this.pushWord(this.pc); this.pc = ea; } break;
        case 14: this[bankB ? 'u' : 'x'] = this.load(value, 16); break;
        case 15: this.putWord(ea, this.load(this[bankB ? 'u' : 'x'], 16)); break;
      }
      return;
    }
    if (page) throw Error(`Unsupported prefix at $${start.toString(16)}`);
    switch (op) {
      case 0x12: return;
      case 0x16: { const delta = this.signed(this.nextWord(), 16); this.pc = (this.pc + delta) & 65535; return; }
      case 0x17: { const delta = this.signed(this.nextWord(), 16); this.pushWord(this.pc); this.pc = (this.pc + delta) & 65535; return; }
      case 0x19: {
        const correction = ((this.a & 15) > 9 || (this.cc & 32) ? 6 : 0) +
          (this.a > 0x99 || (this.cc & 1) || ((this.a & 0xf0) > 0x80 && (this.a & 15) > 9) ? 0x60 : 0);
        const result = this.a + correction; this.flag(1, (this.cc & 1) || result > 255); this.a = this.nz(result); return;
      }
      case 0x1a: this.cc |= this.byte(); return;
      case 0x1c: this.cc &= this.byte(); return;
      case 0x1d: this.a = this.b & 128 ? 255 : 0; this.nz(this.d, 16); return;
      case 0x1e: case 0x1f: {
        const post = this.byte(), from = post >> 4, to = post & 15;
        const a = this.getReg(from), b = this.getReg(to);
        this.setReg(to, from & 8 ? a | 0xff00 : a);
        if (op === 0x1e) this.setReg(from, to & 8 ? b | 0xff00 : b); return;
      }
      case 0x30: case 0x31: case 0x32: case 0x33: {
        const value = this.indexed(); this[(['x','y','s','u']         )[op - 0x30]] = value;
        if (op < 0x32) this.flag(4, value === 0); return;
      }
      case 0x34: case 0x35: case 0x36: case 0x37: {
        const mask = this.byte(), stack = op & 2 ? 'u' : 's';
        const regs = ['cc', 'a', 'b', 'dp', 'x', 'y', stack === 's' ? 'u' : 's', 'pc']         ;
        if (!(op & 1)) { for (let i = 7; i >= 0; i--) if (mask & (1 << i)) {
          if (i >= 4) this.pushWord(this[regs[i]], stack); else this.push(this[regs[i]], stack);
        }} else { for (let i = 0; i < 8; i++) if (mask & (1 << i)) this[regs[i]] = i >= 4 ? this.pullWord(stack) : this.pull(stack); }
        return;
      }
      case 0x39: this.pc = this.pullWord(); return;
      case 0x3a: this.x = (this.x + this.b) & 65535; return;
      case 0x3d: { const result = this.a * this.b; this.d = result; this.flag(4, result === 0); this.flag(1, result & 128); return; }
      default: throw Error(`Unsupported opcode $${op.toString(16)} at $${start.toString(16)}`);
    }
  }
  run(address        , stop = 0x2100, budget = 1000000)         {
    this.pc = address;
    for (let step = 0; step < budget; step++) {
      if (this.pc === 0x2100 || this.pc === stop) return step;
      this.step();
    }
    throw Error(`6809: limite de ${budget} instruções em $${this.pc.toString(16)}`);
  }
}
