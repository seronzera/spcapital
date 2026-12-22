#!/usr/bin/env python3
"""Gera docs/sp-capital-rp/MAPA-RECURSOS.md lendo o código: o que cada recurso faz, de quem depende e o que oferece."""
import pathlib, re

root = pathlib.Path(__file__).resolve().parents[3]
res = root / 'sp-capital-rp/game/resources'
out = root / 'docs/sp-capital-rp/MAPA-RECURSOS.md'
TABLES = set(re.findall(r'CREATE TABLE (?:IF NOT EXISTS )?`?(\w+)', '\n'.join(
    p.read_text(encoding='utf-8') for p in (root / 'sp-capital-rp/packages/db/migrations').glob('*.sql'))))


def uniq(items):
    return sorted(set(items))


def line(label, items):
    return f"- **{label}:** " + ', '.join(f'`{i}`' for i in items) if items else None


lines = ['# Mapa dos recursos do jogo', '',
         '> **Arquivo gerado** por `python sp-capital-rp/infra/scripts/gen-resource-map.py`. Não edite: rode o script depois de mudar o código.',
         '> Explicação de cada sistema: `GUIA-COMPLETO.md` e `specs/`. Situação: `ESTADO-ATUAL.md`.', '',
         'Como ler: **exports** são as funções que outros recursos chamam; **callbacks** e **eventos** são os pedidos que o jogador manda',
         'e o servidor confere; **tabelas** são as do banco que o recurso cita; **usa** são os recursos chamados por exports.', '']
count = 0
for cat in sorted(p for p in res.iterdir() if p.is_dir()):
    lines += [f'## {cat.name}', '']
    for r in sorted(p for p in cat.iterdir() if (p / 'fxmanifest.lua').exists()):
        count += 1
        man = (r / 'fxmanifest.lua').read_text(encoding='utf-8')
        desc = ' '.join(l.lstrip('- ').strip() for l in man.split('fx_version')[0].splitlines() if l.startswith('--'))
        files = [p for p in r.rglob('*.lua') if p.name != 'fxmanifest.lua']
        code = {p: p.read_text(encoding='utf-8') for p in files}
        srv = '\n'.join(t for p, t in code.items() if 'server' in p.relative_to(r).parts)
        cli = '\n'.join(t for p, t in code.items() if 'client' in p.relative_to(r).parts)
        every = '\n'.join(code.values())
        rows = [line('Exports do servidor', uniq(re.findall(r"exports\('(\w+)'", srv))),
                line('Exports do cliente', uniq(re.findall(r"exports\('(\w+)'", cli))),
                line('Comandos', ['/' + c for c in uniq(re.findall(r"(?:addCommand|RegisterCommand)\('(\w+)'", every)) if not c.startswith('spc_')]),
                line('Teclas', uniq(re.findall(r"RegisterKeyMapping\([^\n]*'keyboard',\s*'(\w+)'", every))),
                line('Callbacks', uniq(re.findall(r"callback\.register\('([\w:.-]*\w)'", srv))),
                line('Eventos do jogador', uniq(re.findall(r"RegisterNetEvent\('([\w:.-]+)'", srv))),
                line('Tabelas', [t for t in uniq(re.findall(r'(?:FROM|INTO|UPDATE|JOIN|TABLE)\s+`?(\w+)', srv)) if t in TABLES]),
                line('Usa', [u for u in uniq(re.findall(r"exports\.(\w+)", every) + re.findall(r"exports\['([\w-]+)'\]", every)) if u != r.name])]
        lines += [f'### `{r.name}`', '', desc or '(sem descrição no fxmanifest)', ''] + [x for x in rows if x] + ['']
out.write_text('\n'.join(lines), encoding='utf-8', newline='\n')
print(f'{count} recursos → {out.relative_to(root)}')
