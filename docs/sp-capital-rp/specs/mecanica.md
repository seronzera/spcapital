# Spec: Mecânica v1 (`spc_mechanic`) — kit de reparo, oficina e autopeças

**Status:** APROVADO (Etapa 5 do Plano Mestre; dono: "aprovo tudo / vamos começar a colocar tudo") · **Versão:** 1.0
**Base:** `veiculos.md`, `empresas.md` (empresa tipo `oficina`, cobrança pela empresa). Tunagem (cor, rodas, peças de
desempenho), guincho e chamado de mecânico pelo celular ficam para a v2.

## 1. Kit de reparo (qualquer pessoa)
- O item `repairkit` (vendido na conveniência) passa a funcionar: a pé, a até 3 m de um veículo, 15 s de animação.
- É um **quebra-galho**: o motor volta para **600** (de 1000) se estiver abaixo disso; não conserta lataria nem pneus.
  Motor já em 600 ou mais: não gasta o kit. O servidor confere tempo, distância e a vida do motor; consome o kit.

## 2. Oficina (empresa tipo `oficina`)
- Funcionário **em serviço** da empresa (`spc_business`), a até **80 m** do ponto da empresa, mira no veículo:
  - **Reparo completo** (20 s): gasta 1 **peça automotiva** (`car_parts`) → motor, lataria e pneus 100%.
  - **Lavar** (8 s): tira a sujeira. Sem custo.
- O mecânico cobra o cliente pela **cobrança da empresa** que já existe (vai para o caixa da empresa, com imposto).

## 3. Autopeças
- NPC **Autopeças** (Burton, perto da Los Santos Customs): vende `car_parts` a **R$ 400** (banco, `SINK_SHOP`,
  `mechanic.parts`), até 10 por compra. Qualquer pessoa compra; só a oficina consegue usar.

## 4. Logs
`mechanic/kit`, `mechanic/repair`, `mechanic/wash`, `mechanic/parts_buy`.

## Critérios de aceite
1. Kit não gasta em motor já bom e não funciona de dentro do carro. 2. Reparo completo só por funcionário em serviço de
oficina, perto da oficina, com peça. 3. Testes Lua do `mechanic_core` passando.
