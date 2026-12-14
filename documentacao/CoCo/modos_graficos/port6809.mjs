import { M6809 } from './cpu6809.mjs';
                                                                         
                                                                                                                                                             
export class CoCo {
  cpu = new M6809();
  original            ;
  header            ;
           page = 0x2400;
  constructor(bytes            ) {
    if (new TextDecoder().decode(bytes.subarray(0, 8)) !== 'EBDT6809') throw Error('Selecione o pacote port.bin do visualizador CoCo.');
    const size = new DataView(bytes.buffer, bytes.byteOffset, bytes.byteLength).getUint32(8);
    if (size > 1000000 || bytes.length !== 12 + size + 65536) throw Error('Pacote CoCo truncado ou inválido.');
    this.header = JSON.parse(new TextDecoder().decode(bytes.subarray(12, 12 + size)));
    if (this.header.version !== 1) throw Error('Versão de pacote CoCo não suportada.');
    this.original = bytes.slice(12 + size);
    this.reset();
  }
  address(name        )         {
    const value = this.header.symbols[name.toUpperCase()];
    if (!Number.isInteger(value) || value < 0 || value > 65535) throw Error(`Símbolo ausente ou inválido: ${name}`);
    return value;
  }
  set(name        , value        ) { this.cpu.write(this.address(name), value); }
  setWord(name        , value        ) { this.cpu.putWord(this.address(name), value); }
  reset() {
    this.cpu.memory.set(this.original);
    this.set('KID_CODIGO', 0); this.set('KID_ENTRADA_TESTE', 0);
    this.call('EXPANDIR_ONDAS'); this.call('KID_ZX_RELOGIO_INICIAR');
  }
  call(name        , a = 0, x = 0, y = 0, u = 0, stop = 0x2100) {
    const cpu = this.cpu;
    cpu.s = 0x3ffe; cpu.putWord(cpu.s, 0x2100);
    cpu.cc = 0x50; cpu.dp = 3; cpu.a = a; cpu.b = 0; cpu.x = x; cpu.y = y; cpu.u = u;
    try { cpu.run(this.address(name), stop); }
    catch (error) { throw Error(`${name}: ${(error         ).message}`); }
  }
  clear() { this.cpu.memory.fill(0x80, this.page, this.page + 6144); this.setWord('PAGINA_OCULTA', this.page); }
  crop(x = 0, y = 0, width = 32, height = 192)        {
    const cells = new Uint8Array(width * height);
    for (let row = 0; row < height; row++) cells.set(this.cpu.memory.subarray(this.page + (y + row) * 32 + x, this.page + (y + row) * 32 + x + width), row * width);
    return { width, height, cells };
  }
  room(number        )        {
    if (!Number.isInteger(number) || number < 0 || number > 313) throw Error('Sala inválida');
    this.reset(); this.clear(); this.call('KID_NOVA_PARTIDA');
    this.setWord('SALA', number); this.set('PAGINA_VISIVEL', 0);
    for (const name of ['FASE_SALA','FASE_CAVEIRA','FASE_ELEVADOR']) this.set(name, 0);
    this.call('KID_RENDERIZAR_QUADRO', 0, this.page, 0, this.page + 6144, number === 1 ? 0x2100 : this.address('KID_SALVAR_SPRITE'));
    return this.crop();
  }
  group(pose        , lines        ) { this.call('KID_PINTAR_GRUPOS_COMPILADOS', 0, this.page, this.address(lines), this.address(pose)); }
  height(name        )         {
    let total = 0, p = this.address(name);
    for (let i = 0; i < 256; i++, p += 2) {
      const h = this.cpu.read(p); if (!h) return total; total += h;
    }
    throw Error(`Lista de grupos inválida: ${name}`);
  }
  get enemyStride()         { return this.header.symbols.INIMIGOS_DESCRITOR_TAMANHO ?? 7; }
  enemyRange(kind        )                   {
    const p = this.address('INIMIGOS_PRIMEIROS');
    const first = this.cpu.read(p + kind - 1);
    const end = kind < 15 ? this.cpu.read(p + kind) : (this.address('INIMIGO_POSE_0') - this.address('INIMIGOS_QUADROS')) / this.enemyStride;
    return [first, end];
  }
  enemy(index        )        {
    this.clear();
    this.cpu.memory.set([index,12,12,255,0,0,255,0,0,255,0,0], this.address('INIMIGOS_SLOTS'));
    this.call('INIMIGOS_DESENHAR', 0, this.page, this.address('KID_CONTAR_CAMPO'));
    return this.crop(12, 72, 4, 32);
  }
  frames(name        , animated = false)          {
    this.reset(); const out          = [];
    const add = (x        , y        , w        , h        ) => out.push(this.crop(x,y,w,h));
    if (/^criatura-\d\d$/.test(name)) {
      const kind = Number(name.slice(-2)); if (kind < 1 || kind > 15) throw Error('Criatura inválida');
      const [first, end] = this.enemyRange(kind);
      if (!animated) { for (let i = first; i < end; i++) out.push(this.enemy(i)); }
      else {
        // Advance the original slot/movement state, including reversed poses and loops.
        this.call('KID_NOVA_PARTIDA'); this.clear();
        const record = new Uint8Array(10); record[0] = 0x60 | kind;
        // Same movement family as the first room containing this creature.
        const rooms = this.address('REGISTRO_PREVIA_ZERO');
        for (let i = 0; i < 314; i++) {
          const p = rooms + i * 10, positions = [0,1,8,9];
          const found = positions.findIndex(offset => (this.cpu.read(p + offset) & 15) === kind);
          if (found >= 0) { const motion = this.cpu.read(p + 2); record[2] = found < 2 ? motion & 240 : (motion & 15) << 4; break; }
        }
        this.cpu.memory.set(record, 0x2200);
        this.call('INIMIGOS_INVALIDAR'); this.call('INIMIGOS_PREPARAR', 0, 0, 0, 0x2200);
        const seen = new Set        ();
        for (let step = 0; step < 512; step++) {
          const index = this.cpu.read(this.address('INIMIGOS_SLOTS'));
          const motion = this.cpu.word(this.address('INIMIGOS_MOV_SUPERIOR'));
          const key = `${index}/${motion}`; if (seen.has(key)) break; seen.add(key);
          out.push(this.enemy(index)); this.call('INIMIGOS_AVANCAR');
        }
      }
    } else if (/^(cara|morte)-(direita|esquerda)$/.test(name)) {
      const [type, dir] = name.toUpperCase().split('-');
      for (let i = 0; i < (animated && type === 'CARA' ? 3 : 4); i++) {
        this.clear(); this.group(`KID_${type === 'MORTE' ? 'MORTE_' : ''}${dir}_${i}`, type === 'MORTE' ? 'KID_LINHAS_MORTE' : 'KID_LINHAS'); add(0,0,type === 'MORTE' ? 4 : 3,32);
      }
    } else if (/^tesouro-0[1-7]$/.test(name)) {
      this.clear(); this.call('KID_PINTAR_TESOURO', Number(name.slice(-2)), this.page); add(0,0,3,36);
    } else if (name === 'jacare-do-lago' || (name === 'aranha-gigante' && !animated)) {
      const spider = name === 'aranha-gigante';
      const poses = spider ? ['ARANHA_POSE_FECHADA','ARANHA_POSE_ABERTA'] : ['JACARE_LAGO_FECHADO','JACARE_LAGO_ABERTO'];
      for (const pose of poses) { this.clear(); this.group(pose, spider ? 'LINHAS_ARANHA' : 'LINHAS_JACARES_LAGO_SG24'); add(0,0,spider ? 7 : 5,this.height(poses[0])); }
    } else if (name === 'aranha-gigante') {
      const p = this.address('INIMIGOS_ARANHA_CURSO'), steps = this.address('INIMIGOS_ARANHA_CURSO_FIM') - p;
      const longest = Math.max(...this.cpu.memory.subarray(p,p+steps));
      this.cpu.memory.set([0,0,0,0,8,0,0,0,0,0],0x2200); this.setWord('REGISTRO',0x2200);
      for (let i = 0; i < steps * 2; i++) {
        this.clear(); const phase = Math.floor((i+1)/2) % steps;
        this.set('INIMIGOS_ARANHA_FASE',phase); this.set('FASE_SALA',phase); this.set('KID_SUBQUADRO',i&1);
        this.call('ARANHAS'); add(12,0,7,this.height('ARANHA_POSE_FECHADA')+longest);
      }
    } else if (name === 'parede-piscante') {
      this.cpu.memory.set([0,0,0,0,0,0,0,0x40,0,0],0x2200); this.setWord('REGISTRO',0x2200);
      for (let phase = 0; phase < 3; phase++) { this.clear(); this.set('FASE_SALA', phase*8); this.call('OBSTACULO_PAINEL'); add(10,56,3,48); }
    } else if (name === 'carapeba') {
      for (let step = 0; step < (animated ? 32 : 1); step++) {
        const variants          = [];
        for (let variant = 0; variant < 2; variant++) {
          this.clear(); this.cpu.memory.fill(variant ? 0xaf : 0xdf,this.page+128*32,this.page+160*32);
          this.cpu.memory.set([0,0,0,0x80+variant*0x40,0,0,0,8,0,0],0x2200);
          this.call('INIMIGOS_CARAPEBA',step,this.page,0,0x2200);
          variants.push(this.crop(animated ? 0 : 22,128,animated ? 32 : 9,32));
        }
        out.push(stack(variants,8));
      }
    } else if (/^padrao-\d\d$/.test(name)) {
      const n = Number(name.slice(-2)); if (n > 31) throw Error('Topo inválido');
      const variants          = [];
      for (const a of [n,n+32]) { this.clear(); this.call('DESENHAR_TOPO_SG24',a,this.page); variants.push(this.crop(0,0,32,40)); }
      out.push(stack(variants,8));
    } else throw Error(`Grupo desconhecido: ${name}`);
    if (!out.length) throw Error(`Grupo vazio: ${name}`);
    return out;
  }
}
export function stack(frames         , gap = 0)        {
  const width = Math.max(...frames.map(f => f.width)), height = frames.reduce((n,f) => n+f.height,0)+gap*(frames.length-1);
  const cells = new Uint8Array(width*height).fill(0x80); let y = 0;
  for (const f of frames) { for (let r=0;r<f.height;r++) cells.set(f.cells.subarray(r*f.width,(r+1)*f.width),(y+r)*width); y += f.height+gap; }
  return {width,height,cells};
}
export function strip(frames         , gap = 1)        {
  const width = frames.reduce((n,f) => n+f.width,0)+gap*(frames.length-1), height = Math.max(...frames.map(f=>f.height));
  const cells = new Uint8Array(width*height).fill(0x80); let x=0;
  for (const f of frames) { for(let r=0;r<f.height;r++) cells.set(f.cells.subarray(r*f.width,(r+1)*f.width),r*width+x); x+=f.width+gap; }
  return {width,height,cells};
}
