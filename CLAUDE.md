# SP Capital RP — instruções para o Claude Code

Cidade GTA RP (FiveM) em português, para 500+ jogadores. **Antes de qualquer tarefa, leia
`docs/sp-capital-rp/ESTADO-ATUAL.md`** (o que existe, o que falta, pendências) **e
`docs/sp-capital-rp/GUIA-COMPLETO.md`** (cada arquivo, função, tabela, configuração e armadilha explicados).

## Regras do projeto
- **Documentar antes de programar:** todo sistema tem spec em `docs/sp-capital-rp/specs/`. Sem spec aprovada, sem código.
  Mudou o comportamento → atualize a spec no mesmo commit.
- **Servidor autoritativo:** o cliente nunca decide dinheiro, itens, status ou permissões.
- **Dinheiro só pelo ledger** (`exports.spc_core:Execute/Pay/Charge/Transfer`), em centavos.
- **Nada real:** marcas, facções e órgãos são fictícios.
- **Segredos nunca no git** (license key, senhas, tokens) — vão em `secrets.cfg` / `.env`, ignorados.
- Escreva em português (BR); código, tabelas e eventos em inglês `snake_case`; recursos com prefixo `spc_`.
- Lógica pura em `shared/*_core.lua` com testes em `sp-capital-rp/tests/lua/`; fluxos com banco em `sp-capital-rp/tests/integration/`.
- Ao terminar uma etapa, atualize `docs/sp-capital-rp/ESTADO-ATUAL.md`.

## Testes (a partir de `sp-capital-rp/`)
```
lua5.4 tests/lua/run.lua
node 'game/resources/[spc-core]/spc_bridge/protocol.test.js'
cd tests/integration && npm ci && npm test      # MariaDB
cd services/api && npm ci && npm test           # MariaDB + Redis
cd apps/discord-bot && npm ci && npm test
```

## Branch
Trabalho atual na branch `ccr-ba2247e0-kzpupq` (PR #1 para `main`).
