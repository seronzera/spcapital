# Spec: `spc_vehicles` — Veículos, Chaves, Garagens e Combustível

**Status:** APROVADO · **Versão:** 1.1 (implementação v1: 2026-12-06) · **Dono:** Lead Dev · **Fase:** F2 · **Prioridade:** P0

## 1. Modelo
Tabela `vehicles` (migração 0003) + colunas novas: `renavam`, `crlv_valid_until`, `ipva_paid_until`, `stolen`.
Placa Mercosul `ABC1D23` gerada no servidor (única). Veículo **é do banco**, não do cliente: o servidor cria a
entidade (`CreateVehicleServerSetter`) ao retirar da garagem e grava `state = 'out'`.

## 2. Chaves
- Item `vehicle_key` com metadados `{ plate }`. Dono recebe 1 chave na compra; cópia no chaveiro (R$ 300, dreno).
- Trancar/destrancar (tecla) valida no servidor: o jogador tem a chave da placa e está a ≤ 10 m.
- Ligação direta com `lockpick` (crime, alerta à polícia com 40% de chance).
- **Ideia do dono (2026-12-06), para o final:** cada carro tem a **chave principal**; no **chaveiro** o dono faz
  **cópias** para os amigos. Sem a chave daquele carro, não tranca, não destranca e não liga. Hoje (`spc_vehicles` 0.1)
  o acesso vem do statebag `keys` (lista de `citizenid`, usado pela locadora); quando a chave virar item, o teste de
  acesso passa a olhar o inventário (`vehicle_key` com `{ plate }`) e o statebag deixa de existir.

## 3. Garagens
- Públicas (bairros, R$ 50 por retirada — dreno) e privadas (casas, empresas, facções, instituições).
- Guardar: o servidor salva combustível, dano do motor/lataria e mods, apaga a entidade, `state = 'garage'`.
- Veículo `out` que sumiu (despawn, restart): após o restart volta como `garage` na última garagem.
- Veículo destruído: `state = 'destroyed'`; com seguro, recuperável na seguradora; sem seguro, perdido.

## 4. Combustível
- Consumo por classe/rotação, calculado no **cliente do motorista** e enviado ao servidor no máximo a cada 10 s
  como `fuel` absoluto; o servidor aceita somente **redução** (nunca aumento) — evita cheat de combustível.
- Abastecer: posto (preço do litro na config), cobrança via `Charge(... 'SINK_FUEL', 'fuel.buy')` antes de encher.

## 5. Concessionárias
Catálogo em config (modelo, preço, categoria de CNH exigida, estoque opcional). Compra: `Charge` → cria veículo,
placa, RENAVAM, chave e emplacamento automático (DETRAN). Exige CNH da categoria (export do DETRAN).

## 6. Implementação v1 (2026-12-06, Etapa 5 do Plano Mestre)
Tudo no `spc_vehicles`. Fica para depois: chave como item e chaveiro (decisão do dono), seguro/destruído, tuning (mecânica v1 em `mecanica.md`), venda entre
jogadores. **CNH na compra:** exigida desde o `spc_detran` v1 (A para motos, B para os demais).
- **Acesso**: carro próprio usa o mesmo statebag `keys = { [citizenid do dono] = true }` da locadora.
- **Concessionária Capital Motors** (`-56,-1097`): catálogo em `shared/vehicles_data.lua` (modelos do próprio GTA,
  marcas fictícias do jogo), escolha de cor. Compra: `Charge(... 'SINK_SHOP', 'vehicle.buy')` → grava o carro
  (placa Mercosul única, RENAVAM de 11 dígitos, cor) direto na **garagem da Praça** (`state = 'garage'`).
- **Garagens públicas** (Praça, Aeroporto, Sandy Shores, Paleto): ponto com ox_target e blip. A do Aeroporto usa a
  fileira de cima do estacionamento da locadora; a de baixo é só da locadora (teste garante vagas a ≥ 3 m entre si). **Retirar** custa
  R$ 50 (`SINK_FEE`); o servidor muda `garage → out` com `UPDATE ... WHERE state = 'garage'` (uma linha só =
  impossível retirar duas vezes), cria a entidade numa vaga livre e aplica cor, combustível e dano.
  **Guardar**: motorista a ≤ 20 m do ponto, carro dele; o servidor lê combustível (do statebag), motor e lataria
  e apaga a entidade. O dano salvo vai no statebag `spc_dmg`; o cliente dono do carro o aplica assim que o carro
  aparece e avisa o servidor (`spc_vehicles:dmgApplied`), que apaga o `spc_dmg`. Antes desse aviso o servidor vê
  o carro com vida 1000, então guardar/guinchar mantém o dano que já estava salvo (sem conserto grátis).
  Carro `out` que sumiu (despawn) volta para a última garagem; no início do servidor todos os
  `out` voltam.
- **Combustível** (0–100 %): statebag `fuel` do veículo, **só o servidor grava**. O motorista calcula o gasto
  (rotação × classe) e manda o valor a cada 10 s; o servidor aceita só se for **menor** que o atual. Carros da locadora saem
  com tanque cheio e gastam igual. Carros sem `fuel` (NPC) não gastam. Sem combustível o motor morre. **Postos** (27 do mapa, blip): ox_target nas bombas →
  escolhe quanto colocar; preço R$ 6,50/L, tanque de 50 L (1 % = R$ 3,25); o servidor confere que o jogador está a
  ≤ 35 m de um posto e o carro a ≤ 8 m dele, cobra (`SINK_FUEL`, `fuel.buy`) e só então enche.
- **Pátio (DETRAN)** (`409,-1623`): staff com `vehicles.manage` usa `/guinchar` (carro mais próximo, ≤ 5 m):
  carro de jogador vai para `impound`; carro sem dono some. Retirar no pátio: R$ 500 (`SINK_FINE`).
- **Celular/GPS** e "onde está meu carro" ficam para a próxima versão do celular.

## 7. Critérios de aceite
1. Não é possível retirar o mesmo veículo duas vezes.
2. Combustível nunca aumenta sem pagamento.
3. Só quem tem a chave tranca/destranca.
4. Compra, retirada, combustível e pátio cobram pelo ledger antes de entregar.
5. Testes Lua (`vehicles_core`) passando.
