# Licenças do jogo, dos emuladores e do acervo

O código de *Em Busca dos Tesouros* está sob a **GNU GPL v3** (`GPL-3.0-only`), com crédito a Tadeu Curinga da Silva pelo original e a Murilo Saraiva de Queiroz pelo porte CoCo. [Licença do jogo, downloads gratuitos, fontes e acordo para edições físicas](documentacao/LICENCA.html).

As seções abaixo reúnem as licenças dos emuladores e a procedência dos firmwares e demais materiais do acervo.

## ZX81

O porte web do [sz81](https://github.com/SegHaxx/sz81) usa a revisão
`8af7369968146db9e56e436e7640a8c2061c8fdf`, sob a GNU GPL versão 2 ou
posterior. [Licença](zx81/COPYING.txt) · [Código-fonte](zx81/sz81-web-source.tar.gz).

O arquivo de fontes contém a revisão original, a ponte C para o navegador e
`scripts/build.py`, que aplica as alterações antes da compilação. A pasta
`ebdt-web/` dentro do arquivo contém o HTML, o CSS e o JavaScript da edição
servida a partir do seletor do EBDT.

O build incorpora as ROMs do diretório `upstream/data/` do sz81. O firmware
tem titulares e condições próprios. A permissão divulgada pelo projeto
[Open81](https://groups.google.com/g/comp.sys.sinclair/c/F90HbKTDkRk) deve
ser examinada para a versão de cada ROM efetivamente incluída.

Conferência dos arquivos montados em `/data` pelo WASM:

| Arquivo | SHA-256 |
| --- | --- |
| `aszmic.rom` | `4c0310f3887c4733c8c2466914714e5be100dde617c38a1866e162aad7b1f073` |
| `h4thz.rom` | `617c78cd9302c825a6c5b62dffbeb436b1e32031202006188e3ff3543bb78758` |
| `zx80.rom` | `5a817e71bf3b055493ff20c451887e32fb6522567d630b0c385dfcbb1dc8d416` |
| `zx81.rom` e `zx81.org.rom` | `14ad84f4243efcd41587ff46ab932d11087043e8d455a1ed2a227b9657828dfa` |
| `zx81font.rom` | `549beb9872ddf278eaa7a0e8ff8836bf0493c67f6b885905e4b9d338531005a4` |
| `zx81x2apu.rom` | `39361663c7bd4511b18e0c1c838784aa620f0f9f6846273659b899217fddddb3` |
| `zxnu.rom` | `dc9a4693a05dea1ed5d9139a0263a3797d20cabc11ccc3522d3d633546cbddbb` |

`zx81.rom` é o firmware da máquina selecionada para EBdT e Defenda-se.
O pacote de fontes conserva esses arquivos e as cópias presentes nos recursos
do aplicativo upstream para macOS.

## Tandy CoCo

O [XRoar Online](https://www.6809.org.uk/xroar/online/about.shtml), de
Ciaran Anscomb, usa a GNU GPL versão 3 ou posterior para o emulador.
[Licença](coco/COPYING.GPL.txt) · [Código-fonte](coco/xroar-1.13.1-ebdt-source.tar.gz).

O pacote contém o snapshot oficial do código XRoar 1.13.1 obtido de
`https://www.6809.org.uk/xroar/online/xroar-snap.tar.gz` e os arquivos
modificados para o EBDT em `ebdt-web/`. O JavaScript gerado pelo Emscripten
e o WASM distribuídos aqui vieram do XRoar Online. A adaptação do EBDT foi
feita na interface HTML/JavaScript.

| ROM incluída no pacote local | Origem | SHA-256 |
| --- | --- | --- |
| Color BASIC 1.3 | [bas13.rom](https://www.6809.org.uk/xroar/online/bas13.rom) | `5375b1caef9df815b781d9cd6df81ecdaddd2642b06a01adac521e40f1329751` |
| Extended Color BASIC 1.1 | [extbas11.rom](https://www.6809.org.uk/xroar/online/extbas11.rom) | `a18f270d3495d82b9f515de049f46253a623a2d9b1bb226c9ad338508344c5ee` |
| Disk Extended Color BASIC 1.1 (RS-DOS) | [disk11.rom](https://www.6809.org.uk/xroar/online/disk11.rom) | `1c40c5a74e72edaeecc2511fee1aab347eae2c3d5fc6778cb622e3df14d63157` |

Essas ROMs são firmware Tandy/Microsoft. A GPL do XRoar não concede
direitos sobre elas. A hospedagem dos arquivos na origem informa sua
procedência. A autorização para redistribuição pública dessas cópias
não foi confirmada. O [manual original do Color BASIC](https://colorcomputerarchive.com/repo/Documents/Manuals/Hardware/Getting%20Started%20With%20Color%20Basic%20-%20TRS-80%20Color%20Computer%202%20%28Tandy%29.pdf#page=4)
identifica o firmware como proprietário.

## Jogos, música e acervo

- O jogo ZX81 foi criado por Tadeu Curinga da Silva. A edição histórica do
  site registra que o autor autorizou a distribuição do jogo pela Internet.
  A versão histórica com vidas infinitas é creditada a Cleber J. Barranco.
- *Defenda-se* é de Tadeu Curinga da Silva. A cópia digital de referência é
  de Kelly Abrantes Murta. A autoria e a procedência constam na documentação
  do jogo.
- A trilha do EBdT é de Pedro Pimenta. Os artigos, as digitalizações de
  revistas e cartas e os vídeos mantêm os créditos nas páginas do acervo.
  A licença [CC BY-NC-SA 2.5](https://creativecommons.org/licenses/by-nc-sa/2.5/)
  é a indicada pelo site histórico. A situação de cada obra de terceiros
  deve ser verificada com seus titulares antes de republicá-la.
- Os filmes integrais *Loading* e *Especial: Em Busca dos Tesouros*
  têm páginas próprias na [Bitnamic](https://www.bitnamic.com.br/).
  O acervo mantém o endereço do fornecedor e os créditos de cada vídeo.
