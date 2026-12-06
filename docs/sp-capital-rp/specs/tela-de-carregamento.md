# Spec: Tela de carregamento (`spc_loadscreen`)

**Status:** APROVADO (dono, 2026-12-06) · **Versão:** 1.0 · **Dono:** Dev Front · **Fase:** F2 · **Prioridade:** P1

## 1. Objetivo
Primeira impressão da cidade enquanto o FiveM carrega: identidade visual da SP Capital, progresso real do
carregamento e dicas/regras que o jogador precisa saber antes de entrar.

## 2. Comportamento
1. Recurso `spc_loadscreen` (`loadscreen` + `loadscreen_manual_shutdown 'yes'`): a tela **não** fecha sozinha;
   quem fecha é a escolha de personagem (`spc_multichar`) ou o spawn (`spc_core`), que já chamam
   `ShutdownLoadingScreenNui()`. Assim não há tela preta entre o carregamento e a escolha de personagem.
2. **Progresso real**, pelos eventos do FiveM (`loadProgress`, `startInitFunctionOrder`, `initFunctionInvoking`,
   `startDataFileEntries`, `performMapLoadFunction`): barra em %, etapa em português (“Carregando o mapa”,
   “Preparando a cidade”…).
3. **Dicas** do Regulamento Geral, trocando a cada 8 s (amor à vida, metagaming, combat logging, golpes…).
4. **Lembretes fixos:** abrir o Discord antes do FiveM, microfone obrigatório, convite do Discord, ticket para suporte.
5. Visual: céu de fim de tarde, skyline fictícia com janelas acendendo, **garoa** animada (canvas, leve) e logo SP CAPITAL.
   Só fontes do sistema, sem arquivos externos (a tela abre antes de qualquer conexão).
6. Sem música automática (direitos autorais e volume inesperado).
7. Leve: uma animação em `requestAnimationFrame`, pausa quando a aba não está visível; sem bibliotecas.

## 3. Critérios de aceite
1. A tela aparece ao conectar e some quando a escolha de personagem abre.
2. A barra avança até 100% e mostra a etapa atual.
3. Funciona no FiveM for GTAV Enhanced (NUI estrito: nada de fontes, imagens ou scripts externos).
