# Spec: Vida básica (Etapa 1 do Plano Mestre)

**Status:** APROVADO pelo dono em 2026-12-06 ("aprovo tudo") · **Versão:** 1.0 · **Teclas:** `CATALOGO-CIDADE-RP.md` §17

Pacote de sistemas pequenos que fazem a cidade parecer viva logo no primeiro minuto. Todas as teclas usam
`RegisterKeyMapping` (o jogador pode trocar em Esc → Configurações → Teclas → FiveM).

## 1. `spc_world` — mundo, clima e hora
- **Hora** do servidor: 1 minuto do jogo = 2 s reais (dia de 48 min). Começa às 08:00 a cada boot.
  O servidor publica `GlobalState.spc_clock = { base = minutos_do_dia, at = os.time() }`; cada cliente calcula a hora
  sozinho (sem evento por minuto).
- **Clima** de São Paulo: a cada 20–40 min o servidor sorteia o próximo clima por pesos e transições permitidas
  (`shared/world_core.lua`, testado). Pesos: nublado 30, parcialmente limpo 20, limpo 15, garoa (`CLEARING`) 15,
  chuva 8, neblina 7, tempestade 3, encoberto 2. Sem neve. `GlobalState.spc_weather`.
- Staff com `server.manage`: `/clima <tipo>`, `/hora <h> [min]`, `/congelarhora`. Tudo no log.
- Mundo: sem polícia/estrelas do GTA, sem despacho de NPC (polícia, SAMU, bombeiro), NPC não larga arma, sem
  recompensa de arma em viatura, densidade de trânsito 0,6 e pedestres 0,7, sem helicópteros/aviões NPC aleatórios.

## 2. `spc_vehicles` (parte básica, sem chaves ainda)
- **Acesso ao carro** = estado de entidade `keys` com os `citizenid` que podem usar (o servidor grava; ex.: locadora).
  Carro sem `keys` (NPC/staff) funciona como no GTA. Quando o sistema de **chaves como item** chegar (ver
  `veiculos.md` §2, deixado para o final pelo dono), o mesmo teste passa a olhar a chave no inventário.
- **Z** liga/desliga o motor (motorista). Entrar como motorista num carro com acesso liga o motor e tira a
  "ligação direta" do GTA — **corrige o carro alugado que não ligava**.
- **L** tranca/destranca (até 10 m). O **servidor** confere o acesso e a distância e tranca; os outros veem pisca e buzina curta.
- **G** cinto. Sem cinto, batida forte (perda de velocidade > 45 km/h de um quadro para outro, acima de 60 km/h)
  joga o jogador pelo para-brisa. Com cinto, não. Sair do carro solta o cinto. Estado `cinto` no statebag do jogador (HUD).
- **B** (no carro, motorista): limitador de velocidade na velocidade atual / desliga.
- **← / →** pisca esquerdo/direito, **↓** alerta. Sincronizado por statebag do veículo `pisca` (0–3).

## 3. `spc_interact` — corpo e texto
- **X** mãos pra cima (fica até apertar de novo; bloqueia atirar). **B** (a pé) apontar com o dedo.
  **Ctrl esq.** agachar (substitui o modo furtivo do GTA). **U** cair/levantar (ragdoll). **Y** cancela animação.
- `/me texto` e `/do texto`: o **servidor** manda só para quem está a ≤ 15 m; aparece como texto 3D sobre a cabeça por 7 s.
  Máximo 120 caracteres, 1 por 2 s por jogador.

## 3b. Carregar no ombro e porta-malas (2026-12-06)
- Olhando para um jogador (≤ 2,5 m): **Carregar no ombro**. Caído ou algemado vai direto; acordado e solto precisa
  **aceitar** (10 s). O servidor confere distância e estados (statebags `carrying` / `carriedBy`). **/largar** solta;
  quem é carregado sem algema aperta **X** para se soltar.
- Carregando alguém, olhando para a traseira de um carro destrancado: **Colocar no porta-malas** (1 pessoa por carro,
  statebag `inTrunk`). Qualquer um com o carro destrancado pode **Tirar do porta-malas**; quem está dentro aperta **E**
  para sair se não estiver algemado e o carro não estiver trancado. Carro sumiu = a pessoa sai.

## 4. `spc_emotes` — animações
- **F3** abre o menu de emotes por categoria (ox_lib); `/e nome` faz direto; `/e c` ou **Y** cancela; `/emotes` lista.
- ~60 emotes do próprio GTA (sem baixar nada): gestos, dança, sentar, deitar, trabalho, objetos na mão (café,
  celular, cigarro, prancheta, guarda-chuva, caixa). Lista em `shared/emotes_data.lua`; testes garantem nomes únicos.
- Não funciona algemado, caído ou no carro (exceto gestos com `car = true`).

## 5. `spc_documents` — carteira (F9)
- **F9**: o **servidor** monta o RG do personagem (nome, nascimento, sexo, RG, **CPF = ID da cidade**, que é o
  `accountId` mostrado na whitelist — decisão do dono) e envia para o próprio jogador e para quem estiver a ≤ 3 m
  (o servidor mede a distância; o cliente só mostra). Quem recebe vê "Fulano mostrou o documento".
- O cartão aparece 8 s (ou até Esc). Limite: 1 vez a cada 5 s. O cartão mostra também a CNH válida (categorias e número, pelo `spc_detran`); porte entra com a Polícia.

## 6. `spc_menu` — menu F1 e ajuda F10
- **F1**: menu de interação (ox_lib): Documentos, Emotes, Veículo (motor, trancar, cinto, portas, capô, porta-malas,
  vidros), Ações (mãos pra cima, cair, agachar), Ajuda. Cada item chama o mesmo comando da tecla.
- **F10**: janela com a tabela de teclas e comandos.

## 7. `spc_appearance` — aparência (rosto, cabelo, roupa)
- Editor visual do **illenium-appearance 5.7.0** (terceiro, já baixado), usado **só como editor**: lojas, salas e
  blips dele desligados; ponte `spc` no framework dele (ver `sp-capital-rp/game/vendor-patches/illenium-appearance`).
- Ao entrar com o personagem: aparência salva em `characters.appearance` é aplicada. **Personagem sem aparência**
  abre o **criador próprio, desenhado pelo jogo (sem NUI)** — painel com ↑↓/←→: pai, mãe, semelhança, pele, cabelo e
  cor, barba (homem), sobrancelha, camisa, por baixo, braços, calça, sapato (com cores); A/D gira, Q/E alterna rosto/corpo,
  ENTER duas vezes em "Pronto" salva. Motivo: o editor do illenium depende do navegador embutido do FiveM, que em alguns
  PCs não desenha (`nui-core: non-OSR paint`) e prendia o jogador. O resultado é salvo de graça **uma vez** (o servidor só
  aceita esse salvamento se o personagem ainda não tinha aparência). O editor completo do illenium fica para as lojas.
- O servidor valida: modelo só `mp_m_freemode_01`/`mp_f_freemode_01`, JSON ≤ 60 kB.
- Trocar depois: lojas de roupa, barbearia, tatuagem e cirurgião (próxima etapa, cobrando pelo ledger).

## 8. HUD
- Estamina, oxigênio (debaixo d'água), indicadores de CINTO e MOTOR no veículo (`specs/hud.md`).

## Critérios de aceite
1. Carro alugado liga ao entrar e com Z. 2. Só quem tem acesso tranca (validado no servidor). 3. Hora e clima iguais
para todos. 4. `/me` não chega a quem está longe. 5. F9 só mostra para quem está perto. 6. Testes Lua passando.
