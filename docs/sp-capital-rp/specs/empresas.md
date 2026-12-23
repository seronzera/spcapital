# Spec: Empresas de jogador v1 (`spc_business`)

**Status:** APROVADO (Etapa 9 do Plano Mestre; dono: "aprovo tudo / vamos começar a colocar tudo") · **Versão:** 1.0
**Base:** `07-empresas.md`. Fica para a v2: cardápio/produção em bancada, NPC cliente, delivery, alvará anual,
irregularidade/fechamento automático, lavagem pela fachada, venda de CNPJ, painel web.

## 1. Abertura
- A proposta continua por ticket no Discord. Aprovada, a **staff** (`orgs.manage`) vai até o local e usa
  `/empresa criar <tipo> <id do dono> <nome>` → a empresa nasce **pendente** com o **ponto da empresa** ali.
- A conta da empresa é aberta **antes** de cobrar a licença; se o pagamento falhar, ela fica vazia e é reaproveitada.
- O dono vai ao ponto e paga a **licença** (`SINK_FEE`, `business.license`) → a empresa fica **ativa** e ganha uma
  **conta bancária própria** (`owner_type = business`, número `0003-xxxxxxx`).
- Limites: no máximo **2 empresas** por pessoa e **1 por tipo**.

| Tipo | Licença | | Tipo | Licença |
|------|---------|-|------|---------|
| restaurante | R$ 80.000 | | loja (roupa/tatuagem/barbearia) | R$ 50.000 |
| bar | R$ 60.000 | | advocacia | R$ 100.000 |
| oficina | R$ 120.000 | | seguranca | R$ 100.000 |
| revenda (usados) | R$ 150.000 | | midia | R$ 50.000 |
| imobiliaria | R$ 80.000 | | lavanderia | R$ 150.000 |
| transportes | R$ 50.000 | | | |

## 2. Cargos e permissões
| Cargo | Nº | Pode |
|-------|----|------|
| Estagiário | 0 | bater ponto, cobrar |
| Funcionário | 1 | + abrir estoque |
| Gerente | 2 | + contratar/demitir cargos abaixo, depositar |
| Dono | 3 | tudo: sacar, salários, promover |

- Contratar: a pessoa precisa estar a ≤ 5 m. Máximo **15 membros**.
- Staff `/empresa fechar <id>` (motivo obrigatório) fecha a empresa; o saldo inteiro vai para a conta pessoal do dono
  (`business.close`, mesmo offline). Se a transferência falhar, a empresa não fecha.

## 3. Ponto e folha
- **Bater ponto** no ponto da empresa (≤ 30 m). Em serviço, a cada **30 min** a folha paga o salário do cargo
  **da conta da empresa** para o funcionário (`business.payroll`). Precisa estar a ≤ 80 m da empresa e ter se mexido
  (anti-AFK); senão não conta. Teto de **8 h pagas por dia** por pessoa.
- Salário por hora definido pelo dono por cargo: mínimo **R$ 3.000/h**, máximo **R$ 20.000/h** (padrão: 3.000 / 3.500 / 4.500 / 0).
- Conta sem saldo: o pagamento não sai, o funcionário e o dono são avisados.

## 4. Cobrança (caixa)
- Quem está em serviço escolhe um cliente a ≤ 3 m, digita valor (R$ 1 a R$ 50.000) e descrição.
- O cliente vê "Pagar R$ X para <empresa>: <descrição>?" por 20 s. Aceitou: numa transação só, **6%** vão para
  `SINK_TAX` (`business.tax`, imposto Simples Capital) e o resto para a conta da empresa (`business.sale`).
- Comissão do funcionário fica para a v2 (o dono pode pagar bônus pelo saque/PIX).

## 5. Estoque
- Baú da empresa (`spc_biz_<id>`, 80 espaços / 500 kg), aberto **pelo servidor** só para membros com cargo ≥ 1 a ≤ 30 m do ponto.

## 6. Banco de dados (`0014_business.sql`)
- `businesses` (id, name, type, owner_citizenid, account_id, x, y, z, status `pending|active|closed`, wages JSON, created_at)
- `business_members` (business_id, citizenid, grade, hired_at)
- Exports novos do `spc_core`: `CreateAccount(ownerType, ownerId, kind)`.
- Exports do `spc_business`: `GetDuty(src)` (id da empresa em serviço) e `GetBusiness(id)` (nome, tipo, ponto, status) — usado pela oficina (`mecanica.md`).

## Critérios de aceite
1. Sem licença paga a empresa não opera. 2. Folha sai da conta da empresa, nunca é criada (mint). 3. Imposto de 6% sai em
toda cobrança. 4. Cargo baixo não saca nem contrata. 5. Testes Lua do `business_core` passando.
