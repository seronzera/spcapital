# Spec: Imóveis v1 (`spc_housing`) — apartamentos, chaves, baú e campainha

**Status:** APROVADO (Etapa 9 do Plano Mestre; dono: "aprovo tudo / vamos começar a colocar tudo") · **Versão:** 1.0
**Base:** `03-sistemas.md` §2 (Imóveis), `05-economia.md` (preços/aluguel), `CATALOGO-CIDADE-RP.md` §12.
Fica para a v2: garagem da casa, guarda-roupa, móveis, IPTU de quem comprou, invasão/roubo a residência, venda entre jogadores.

## 1. Modelo
- **Imóvel** = uma porta de entrada no mapa + um **padrão de interior** + preço. Vários imóveis podem usar a mesma porta
  (prédio com vários apartamentos): o menu da porta lista todos os imóveis a até 3 m.
- O interior é do próprio GTA (sem baixar nada) e cada imóvel tem a sua **instância** (routing bucket `SPC.Buckets.housing(id)` = `100000 + id`):
  ninguém vê o apartamento do outro.

| Padrão | Interior do GTA | Compra | Aluguel (7 dias) | Baú |
|--------|-----------------|--------|------------------|-----|
| `low` (quarto e sala) | apartamento simples | R$ 350.000 | R$ 2.000 | 30 espaços / 150 kg |
| `medium` (apartamento) | apartamento médio | R$ 1.200.000 | R$ 6.000 | 50 espaços / 300 kg |

## 2. Comprar e alugar
- Na porta: "Ver imóveis" mostra cada unidade (livre / ocupada / sua). Livre → **Comprar** (`SINK_SHOP`, `housing.buy`) ou
  **Alugar 7 dias** (`SINK_RENT`, `housing.rent`). Cada personagem tem no máximo **2 imóveis**.
- Aluguel pode ser renovado na porta a qualquer hora (+7 dias, no máximo 28 dias à frente).
- Aluguel vencido: o morador perde a entrada; depois de **3 dias** de carência o imóvel volta a ficar livre e o **baú é esvaziado**
  (aviso no celular antes não existe na v1 — fica no TESTE-LOCAL).
- Imóvel comprado pode ser **vendido de volta ao governo por 60%** do preço (`MINT_NPC_SALE`, `housing.sell`), baú precisa estar vazio.

## 3. Chaves e visitas
- Dono (comprador ou inquilino) dá chave a até **5 pessoas** (pelo nome na lista de quem está a ≤ 5 m) e tira quando quiser.
- Quem tem chave entra direto. Quem não tem pode **tocar a campainha**: todos que estão dentro recebem a pergunta
  "Deixar entrar Fulano?" por 15 s; o primeiro "sim" libera a entrada.
- Polícia em serviço (PMC/PCiv) com cargo ≥ 2 pode **arrombar** (log `housing/breach` com o nome) — a regra de RP (mandado) é da staff.

## 4. Dentro do imóvel
- Porta de saída no ponto onde se chega. Menu do imóvel (**/casa** ou pelo F1): **Baú**, **Chaves**, **Sair**.
- O baú é um stash do ox_inventory (`spc_house_<id>`) aberto **pelo servidor** só para quem está dentro daquela instância. Ao sair do imóvel, o inventário aberto é fechado.
- Quem sair do jogo dentro de um imóvel volta na porta de entrada ao logar. Enquanto a pessoa está dentro, a posição gravada é a da porta (`SetSavePosition` do `spc_core`), então isso vale até se o servidor cair.

## 5. Staff
- `/imovel criar <low|medium> [rótulo]` (permissão `properties.manage`, head): cria um imóvel com a porta na posição atual.
- `/imovel remover <id>` (só se estiver livre e com baú vazio). Tudo no log `housing/*`.
- A cidade já começa com alguns imóveis de exemplo (coordenadas a conferir no jogo).

## 6. Banco de dados (`0013_housing.sql`)
- `properties` (id, label, tier, x, y, z, h, owner_citizenid, mode `owned|rented`, rented_until, created_at)
- `property_keys` (property_id, citizenid) — chave única por par.

## Critérios de aceite
1. Dois jogadores em apartamentos diferentes da mesma porta não se veem. 2. Sem chave não entra (só por campainha ou arrombamento).
3. Baú não abre por evento falso de fora da instância. 4. Aluguel vencido bloqueia a entrada. 5. Testes Lua do `housing_core` passando.
