# Spec — Teste automático no jogo (`spc_autotest`)

> Pedido do dono (22/12/2026): os dois Claudes testam sozinhos, controlando o FiveM do PC, sem depender dele.

## 1. O que é
- `game/resources/[spc-dev]/spc_autotest`: executa roteiros Lua no servidor e no cliente **de verdade**.
- `tools/autotest/jogo.py`: envia o roteiro, recebe o resultado e tira foto da janela do jogo (funciona atrás de outras janelas).
- `tools/autotest/tela.mjs`: lê, clica e escreve nas telas (NUI) pela porta de depuração do FiveM (`127.0.0.1:13172`).

## 2. Servidor de teste separado
- Pasta `C:\SPCapital\server\data-teste`: cópia dos recursos (feita pelo `ligar.ps1`), **banco copiado** `spcapital_teste`. A cidade de verdade não muda.
- Ligar: `powershell -File tools/autotest/ligar.ps1`. Não liga junto com o servidor normal (mesma porta).
- Abrir o jogo: `explorer.exe "cfx://connect/localhost:30120"` (pelo Explorer; direto pelo app do Claude o FiveM fecha com código 2).
- O Discord precisa estar aberto. Se alguém estiver usando o PC, o teste avisa e espera.

## 3. Segurança
- Só liga com `set spc_autotest true`, que existe **apenas** no `server.cfg` do servidor de teste.
- Só usa jogador conectado do próprio PC (`127.0.0.1`). O código vem de arquivo na pasta `fila/`, nunca da rede.
- **Nunca** instalar em servidor público: quem escreve na pasta executa código.

### 3.1 Atalhos de teste nos recursos
Alguns testes precisam adiantar o relógio (fim de aluguel, prazos). O recurso pode expor um export `Test*` **só quando
`spc_autotest` é `true`** (`GetConvar`); no servidor de verdade ele nem existe. Lista atual:
- `spc_rental:TestSetSecondsLeft(src, segundos)` — faz o aluguel do jogador acabar em N segundos.

Regra do teste: mudança em recurso = religar o servidor de teste inteiro (`ligar.ps1`). Trocar a pasta de um recurso com
o jogo ligado derruba os que dependem dele (ex.: o prédio `spc_locadora` depende do `spc_rental`) e o jogo fecha ao
chegar perto (crash visto em 23/12).

## 4. Uso
```
python tools/autotest/jogo.py cliente "return GetEntityCoords(PlayerPedId())"
python tools/autotest/jogo.py servidor @roteiro.lua
python tools/autotest/jogo.py foto nome
node tools/autotest/tela.mjs lista
node tools/autotest/tela.mjs clicar spc_multichar "texto=criar personagem"
python tools/autotest/teclado.py "DOWN*3,ENTER"      # tecla de verdade; só com o PC parado há 20 s
```
No cliente existem `Ir(x, y, z, h)`, `Segurar(controle, ms)` e `Esperar(função, ms)`; no servidor, `jogador`.

## 5. Critérios de aceite
1. Um roteiro roda sem ninguém no teclado e devolve resultado e foto.
2. Nada do teste aparece no banco `spcapital`.
3. Item do plano só vira `[x]` depois de passar nos testes de fora do jogo e aqui.

## 6. Defeitos que ele já achou (22/12/2026)
- Entrar sem Discord (ou sem whitelist) mostrava "Websocket closed" em vez do motivo → espera de 1,5 s antes de recusar.
- Tela de personagens podia ficar vazia com o mouse preso → a página avisa que carregou antes de receber a lista. HUD igual.
- Dinheiro e bairro originais do GTA por cima da nossa HUD → escondidos.
- Dava para criar personagem com outro já em jogo → recusado no servidor.
