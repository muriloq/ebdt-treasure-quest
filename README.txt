Em Busca dos Tesouros e Defenda-se

Extraia o pacote inteiro. Nesta pasta, execute:

    python3 serve_web.py --host 127.0.0.1

Abra http://localhost:8000/. O servidor também lista os endereços da
documentação e de cada jogo. Ele aceita intervalos HTTP para avançar e
retroceder nos vídeos; use um servidor com suporte a requisições Range se
publicar o pacote em outro endereço.

Use o seletor PT-BR / EN-US, ao lado do tema, para mudar o idioma da
página. Para começar em inglês, abra http://localhost:8000/index.en.html.

A edição completa inclui os PDFs integrais das revistas e do caderno e os
vídeos locais, incluindo as duas gravações da demo. A edição leve inclui os
jogos, as páginas digitalizadas e a documentação. As duas edições exibem
os vídeos do YouTube em players incorporados. Na edição completa, use
Reproduzir cópia local para assistir sem internet.

O aviso de licença de Em Busca dos Tesouros está em LICENCA.txt e o
texto integral da GNU GPL v3 em GPL-3.0-only.txt. Abra
documentacao/LICENCA.html para os downloads gratuitos, o código-fonte
e o acordo para edições físicas. LICENCAS.md reúne também os termos
dos componentes do acervo, dos emuladores e dos firmwares.
Na pasta fontes/, cada ZIP inclui o script de montagem e os hashes dos
binários. Os arquivos .en.zip contêm os comentários Assembly em inglês.
Em Linux, use sha256sum -c SHA256SUMS nesta pasta para conferir os arquivos.
