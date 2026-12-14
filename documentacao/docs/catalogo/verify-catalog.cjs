const assert = require("node:assert/strict");
const fs = require("node:fs");
const path = require("node:path");
const vm = require("node:vm");
const html = fs.readFileSync(process.argv[2] || path.join(__dirname, "Catalogo_telas.html"), "utf8");
const payload = html.match(/<script type="application\/json" id="data">([\s\S]+?)<\/script>/)[1];
const javascript = html.match(/<script>\s*("use strict";[\s\S]+?)<\/script>/)[1];
const data = JSON.parse(payload);
const galleryPath = data.sg24 ? "criaturas/Criaturas.html" : "../atlas/Criaturas.html";
assert.ok(html.includes(`<a href="${galleryPath}">Criaturas e tesouros</a>`));

class Element {
  constructor(tagName = "") {
    this.tagName = tagName;
    this.value = "";
    this.dataset = {};
    this.attrs = {};
    this.children = [];
    this.listeners = {};
  }
  setAttribute(key, value) { this.attrs[key] = value; }
  removeAttribute(key) { delete this.attrs[key]; }
  replaceChildren(...children) { this.children = children; }
  append(...children) { this.children.push(...children); }
  add(option) { this.append(option); }
  addEventListener(event, handler) { this.listeners[event] = handler; }
  fire(event, args = {target: this}) { this.listeners[event](args); }
  matches(selector) {
    if (selector === "[aria-current]") return "aria-current" in this.attrs;
    if (selector === "[data-room]") return "room" in this.dataset;
    return selector.includes("data-room=") && selector.includes('"' + this.dataset.room + '"');
  }
  querySelector(selector) { return this.children.find(child => child.matches(selector)); }
  closest(selector) { return this.matches(selector) ? this : null; }
  getBoundingClientRect() { return {top: 0, bottom: 0, left: 0, right: 0}; }
}
const nodes = new Map();
const document = {
  getElementById(id) {
    if (!nodes.has(id)) nodes.set(id, new Element());
    return nodes.get(id);
  },
  createElement(tag) { return new Element(tag); },
  querySelector() { return {textContent: payload}; }
};
const browserWindow = new Element();
const element = id => document.getElementById(id);
let drawn;
element("preview").getContext = () => ({
  createImageData(w, h) { return {data: new Uint8ClampedArray(w * h * 4)}; },
  putImageData(image) { drawn = image.data; }
});
const location = {hash: "#tela-313"};
vm.runInNewContext(javascript, {
  document, window: browserWindow, atob,
  location, history: {replaceState(_state, _unused, hash) { location.hash = hash; }},
  Option: class { constructor(text, value) { this.text = text; this.value = value; } }
});
assert.equal(element("result-count").textContent, "314 telas");
assert.ok(element("treasure").children.some(option => option.value === "6" && option.text === "6 · Cédula valiosa"));
assert.equal(element("title").textContent, "Tela 313");
assert.equal(element("edition").value, "original");
assert.equal(element("address").textContent, "$79C2");
assert.equal(element("next").disabled, true);
if (data.sg24) {
  assert.equal(drawn.length, 256 * 192 * 4);
  for (const rooms of [data.editions.original, data.editions["2019"]]) {
    const native = Buffer.from(data.sg24.frames[rooms[313].cells], "base64");
    for (const [column, lines, inverse] of [
      [1, ["PARABENS,", " CHEGASTE", "AO FIM DO", "  JOGO!"], 0],
      [18, ["FIM ", " DO ", "JOGO"], 0x40],
    ]) {
      lines.forEach((line, index) => {
        const expected = Buffer.from(Array.from(line, char => (char.charCodeAt(0) & 0x3f) | inverse));
        for (let y = (index + 1) * 12; y < (index + 2) * 12; y++) {
          const offset = y * 32 + column;
          assert.deepEqual(native.subarray(offset, offset + line.length), expected);
        }
        assert.ok(expected.every(code => (code & 0x80) === 0 && code % 64 in data.sg24.textFont));
      });
    }
  }
} else {
  assert.ok(drawn.some(channel => channel === 18));
}
if (data.editions.port) {
  assert.ok(html.match(/<select id="edition">\s*<option value="port">Port CoCo<\/option>/));
  location.hash = "#port/tela-313";
  browserWindow.fire("hashchange");
  assert.equal(element("edition").value, "port");
  assert.equal(element("title").textContent, "Tela 313");
  assert.equal(element("address").textContent, data.editions.port[313].address);
  const frame = data.editions.port[313].cells;
  const native = Buffer.from(data.sg24.frames[frame], "base64");
  const offset = 24 * 32 + 1;
  assert.deepEqual(native.subarray(offset, offset + 10),
    Buffer.from(Array.from(" CHEGASTES", char => char.charCodeAt(0) & 63)));
  element("previous").fire("click");
  assert.equal(location.hash, "#port/tela-312");
  location.hash = "#tela-313";
  browserWindow.fire("hashchange");
}
element("previous").fire("click");
assert.equal(element("title").textContent, "Tela 312");
assert.equal(location.hash, "#tela-312");
function input(field, value) {
  element(field).value = value;
  element(field).fire("input");
}
function selectEdition(value) {
  element("edition").value = value;
  element("edition").fire("change");
}
function checkCloudLink() {
  assert.ok(element("elements").children.some(term =>
    term.children.some(link => link.href === `${galleryPath}#ceu-01` &&
      link.textContent.includes("Serra de quatro pontas"))));
  if (data.sg24) {
    assert.deepEqual(Array.from(drawn.subarray(0, 3)), data.sg24.colors[5]);
    const bottom = 39 * 256 * 4;
    assert.deepEqual(Array.from(drawn.subarray(bottom, bottom + 3)), data.sg24.colors[7]);
  }
}
input("search", "$8C42");
assert.equal(element("empty").hidden, false);
selectEdition("2019");
assert.equal(element("result-count").textContent, "1 tela");
assert.equal(element("title").textContent, "Tela 001");
assert.equal(element("address").textContent, "$8C42");
assert.equal(element("record").textContent, "00 00 00 00 41 00 02 00 75 00");
assert.equal(location.hash, "#2019/tela-001");
checkCloudLink();
assert.equal(element("results").children[0].children[0].textContent, "$8C42");
const revisionSprite = element("creatures").children[0].children[4].children[0].textContent;
assert.equal(element("creatures").children[0].children[0].children[0].href,
  `${galleryPath}#criatura-05`);
input("search", "");
selectEdition("original");
assert.equal(element("title").textContent, "Tela 001");
assert.equal(element("address").textContent, "$6D92");
assert.equal(location.hash, "#tela-001");
checkCloudLink();
const originalSprite = element("creatures").children[0].children[4].children[0].textContent;
assert.equal(parseInt(revisionSprite.slice(1), 16) - parseInt(originalSprite.slice(1), 16), 0x1F54);
location.hash = "#2019/tela-313";
browserWindow.fire("hashchange");
assert.equal(element("edition").value, "2019");
assert.equal(element("address").textContent, "$9872");
input("search", "FFFF");
assert.equal(element("sheet").hidden, true);
assert.equal(element("empty").hidden, false);
input("search", "");
input("feature", "lago");
input("creature", "4");
input("treasure", "1");
const expected = data.editions["2019"].filter(room =>
  room.features.some(([key]) => key === "lago") &&
  room.creatures.some(([type]) => type === 4) &&
  room.treasure === 1
);
assert.ok(expected.length > 0 && expected.length < 314);
assert.deepEqual(element("results").children.map(button => button.dataset.room), expected.map(room => room.id));
const choice = element("results").children.at(-1);
element("results").fire("click", {target: choice});
assert.equal(element("title").textContent, "Tela " + String(choice.dataset.room).padStart(3, "0"));
if (data.sg24) {
  for (const field of ["feature", "creature", "treasure"]) input(field, "");
  const pixel = (x, y) => Array.from(drawn.slice((y * 256 + x) * 4, (y * 256 + x) * 4 + 3));
  for (const hash of ["#tela-021", "#2019/tela-021"]) {
    location.hash = hash;
    browserWindow.fire("hashchange");
    assert.deepEqual(pixel(124, 0), data.sg24.colors[4]);
    assert.deepEqual(pixel(124, 56), data.sg24.colors[4]);
    for (let y = 64; y < 72; y++) {
      assert.deepEqual(pixel(124, y), data.sg24.colors[0]);
    }
  }
  for (const [room, water] of [["019", 5], ["049", 2]]) {
    location.hash = `#2019/tela-${room}`;
    browserWindow.fire("hashchange");
    assert.equal(element("title").textContent, `Tela ${room}`);
    assert.deepEqual(pixel(0, 16 * 8), data.sg24.colors[water]);
    assert.deepEqual(pixel(24 * 8, 17 * 8), data.sg24.colors[4]);
    assert.ok(element("elements").children.some(term =>
      term.children.some(link => link.href === `${galleryPath}#carapeba`)));
    const native = Buffer.from(data.sg24.frames[data.editions["2019"][Number(room)].cells], "base64");
    assert.equal(native.subarray(180 * 32 + 20, 180 * 32 + 23).toString(), room);
  }
  location.hash = "#tela-019";
  browserWindow.fire("hashchange");
  assert.ok(element("elements").children.some(term =>
    term.children.some(link => link.href === `${galleryPath}#tesouro-04` &&
      link.textContent.startsWith("Moeda de ouro"))));
  for (const hash of ["#tela-163", "#2019/tela-163"]) {
    location.hash = hash;
    browserWindow.fire("hashchange");
    assert.ok(element("elements").children.some(term =>
      term.children.some(link => link.href === `${galleryPath}#jacares-do-lago`)));
    const eyes = [[10, 13], [18, 13], [26, 13], [13, 10], [21, 10], [13, 19], [21, 19]];
    for (const [x, y] of eyes) {
      assert.deepEqual(pixel(x * 8, y * 8 + 5), data.sg24.black);
      assert.deepEqual(pixel(x * 8 + 4, y * 8 + 5), data.sg24.colors[0]);
    }
  }
  location.hash = "#tela-042";
  browserWindow.fire("hashchange");
  assert.ok(element("elements").children.some(term =>
    term.children.some(link => link.href === `${galleryPath}#paredes-piscantes`)));
  assert.deepEqual(pixel(80, 160), data.sg24.colors[6]);
  assert.deepEqual(pixel(84, 160), data.sg24.black);
  assert.deepEqual(pixel(80, 161), data.sg24.black);
  assert.deepEqual(pixel(84, 161), data.sg24.colors[6]);
  assert.deepEqual(pixel(88, 160), data.sg24.colors[6]);
  assert.deepEqual(pixel(0, 104), data.sg24.colors[5]);
  assert.match(element("elements").children[1].textContent, / · ciano$/);
  location.hash = "#tela-001";
  browserWindow.fire("hashchange");
  assert.deepEqual(pixel(0, 104), data.sg24.colors[0]);
  assert.match(element("elements").children[1].textContent, / · verde$/);
  location.hash = "#tela-120";
  browserWindow.fire("hashchange");
  assert.deepEqual(pixel(8, 44), data.sg24.colors[7]);
  assert.deepEqual(pixel(8, 45), data.sg24.colors[3]);
  for (const [room, y] of [["039", 40], ["063", 120]]) {
    location.hash = `#tela-${room}`;
    browserWindow.fire("hashchange");
    for (const x of [6, 9, 14, 17, 22, 25]) assert.deepEqual(pixel(x * 8, y), data.sg24.colors[3]);
    for (const x of [10, 13, 18, 21]) assert.deepEqual(pixel(x * 8, y), data.sg24.black);
  }
  for (const [room, points] of [
    ["006", [[212, 72, 0], [216, 72, 1], [220, 72, 1], [224, 72, 0]]],
    ["011", [[212, 81, 1], [216, 81, 0], [220, 81, 0], [224, 81, 1]]],
  ]) {
    location.hash = `#tela-${room}`;
    browserWindow.fire("hashchange");
    const {black, colors} = data.sg24;
    for (const [x, y, solid] of points) assert.deepEqual(pixel(x, y), solid ? colors[4] : black);
  }
  location.hash = "#tela-058";
  browserWindow.fire("hashchange");
  assert.deepEqual(pixel(208, 132), data.sg24.black);
  assert.deepEqual(pixel(216, 132), data.sg24.colors[7]);
  assert.deepEqual(pixel(212, 133), data.sg24.colors[7]);
  assert.deepEqual(pixel(208, 136), data.sg24.colors[7]);
  assert.deepEqual(pixel(208, 147), data.sg24.textColor);
  assert.deepEqual(pixel(212, 147), data.sg24.textBackground);
  location.hash = "#tela-019";
  browserWindow.fire("hashchange");
  assert.deepEqual(pixel(212, 66), data.sg24.colors[1]);
  assert.deepEqual(pixel(216, 65), data.sg24.black);
  assert.deepEqual(pixel(220, 65), data.sg24.colors[1]);
  location.hash = "#tela-035";
  browserWindow.fire("hashchange");
  assert.deepEqual(pixel(208, 132), data.sg24.black);
  assert.deepEqual(pixel(216, 132), data.sg24.colors[1]);
  assert.deepEqual(pixel(212, 133), data.sg24.colors[1]);
  assert.deepEqual(pixel(208, 136), data.sg24.colors[1]);
  assert.deepEqual(pixel(220, 136), data.sg24.black);
  assert.deepEqual(pixel(224, 136), data.sg24.colors[1]);
  assert.deepEqual(pixel(216, 137), data.sg24.black);
  assert.deepEqual(pixel(220, 137), data.sg24.colors[1]);
  assert.deepEqual(pixel(216, 140), data.sg24.colors[1]);
  assert.deepEqual(pixel(220, 140), data.sg24.black);
  location.hash = "#tela-313";
  browserWindow.fire("hashchange");
  assert.deepEqual(pixel(4, 72), data.sg24.colors[4]);
  assert.deepEqual(pixel(8, 76), data.sg24.black);
}
console.log("Catálogo: versões, links diretos, endereços RAM e sprites, navegação e filtros conferidos.");
