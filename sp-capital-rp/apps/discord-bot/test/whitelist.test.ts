import { describe, expect, it } from 'vitest';
import { SpcApi } from '../src/api.js';
import * as wl from '../src/whitelist.js';
import { contentFor } from '../src/content.js';
import { CATEGORIES, ROLES, ROLE_ENV, STAFF_ROLES, overwritesFor } from '../src/layout.js';
import { Config } from '../src/config.js';
import { docToEmbeds } from '../src/markdown.js';

describe('customId', () => {
  it('codifica e decodifica', () => {
    const id = wl.encodeId('approve', 42, '123456789012345678');
    expect(id.length).toBeLessThanOrEqual(100); // limite do Discord
    expect(wl.decodeId(id)).toEqual({ action: 'approve', appId: 42, discordId: '123456789012345678' });
  });
  it('recusa ids estranhos', () => {
    expect(wl.decodeId('wl:delete:1:123456789012345678')).toBeNull();
    expect(wl.decodeId('wl:approve:x:123')).toBeNull();
  });
});

describe('regras', () => {
  it('idade da conta pelo snowflake', () => {
    // 175928847299117063 = 2016-04-30T11:18:25.796Z (exemplo da documentação do Discord; mês 3 = abril)
    expect(wl.accountAgeDays('175928847299117063', Date.UTC(2016, 3, 30, 11, 18, 26))).toBe(0);
    expect(wl.accountAgeDays('175928847299117063', Date.UTC(2016, 4, 31, 12))).toBe(31);
  });
  it('idade mínima 16', () => {
    expect(wl.validateAge('15')).toMatch(/16 anos/);
    expect(wl.validateAge('abc')).toBe('Idade inválida.');
    expect(wl.validateAge('22')).toBeNull();
  });
  it('mensagens de erro em português com data de nova tentativa', () => {
    expect(wl.errorMessage('retry_later', { retryAfter: '2026-11-17T15:00:00Z' })).toContain(`<t:${Date.UTC(2026, 10, 17, 15) / 1000}:R>`);
    expect(wl.errorMessage('qualquer')).toMatch(/Algo deu errado/);
  });
  it('formulário cabe no modal do Discord (máx. 5, rótulo ≤ 45)', () => {
    expect(wl.FORM_FIELDS.length).toBeLessThanOrEqual(5);
    for (const q of wl.FORM_FIELDS) expect(q.label.length).toBeLessThanOrEqual(45);
  });
});

describe('cliente da API', () => {
  it('envia token e corpo JSON', async () => {
    let seen: any;
    const fake = (async (url: string, init: any) => {
      seen = { url, init };
      return new Response(JSON.stringify({ id: 7 }), { status: 201 });
    }) as unknown as typeof fetch;
    const r = await new SpcApi('http://api', 'tok', fake).createApplication('123456789012345678', { a: 'b' }, 9);
    expect(r).toEqual({ ok: true, status: 201, data: { id: 7 } });
    expect(seen.url).toBe('http://api/v1/whitelist/applications');
    expect(seen.init.headers.authorization).toBe('Bearer tok');
    expect(JSON.parse(seen.init.body)).toEqual({ discordId: '123456789012345678', answers: { a: 'b' }, quizSessionId: 9 });
  });
});

describe('liberação por ID', () => {
  it('comandos de barra: /liberar, /negar e /wl só para quem gerencia cargos', () => {
    const cmds = wl.slashCommands(268435456n);
    const byName = Object.fromEntries(cmds.map((c: any) => [c.name, c]));
    expect(Object.keys(byName).sort()).toEqual(['liberar', 'negar', 'status', 'wl']);
    expect(byName.liberar.default_member_permissions).toBe('268435456');
    expect(byName.status.default_member_permissions).toBeUndefined();
    expect(byName.negar.options.map((o: any) => o.name)).toEqual(['id', 'motivo']);
    for (const c of cmds as any[]) expect(c.description.length).toBeLessThanOrEqual(100);
  });
  it('mensagens explicam o estado da conta', () => {
    expect(wl.accountErrorMessage('invalid_state', { status: 'approved' })).toBe('Esse ID já está liberado.');
    expect(wl.accountErrorMessage('invalid_state', { status: 'suspended' })).toMatch(/painel/);
    expect(wl.accountErrorMessage('not_found')).toMatch(/tentar entrar/);
  });
  it('cliente chama a rota de liberação com o staff', async () => {
    let seen: any;
    const fake = (async (url: string, init: any) => { seen = { url, init }; return new Response('{"accountId":57,"discordId":"1"}', { status: 200 }); }) as unknown as typeof fetch;
    const r = await new SpcApi('http://api', 'tok', fake).approveAccount(57, '123456789012345678');
    expect(r.ok).toBe(true);
    expect(seen.url).toBe('http://api/v1/whitelist/accounts/57/approve');
    expect(JSON.parse(seen.init.body)).toEqual({ staffDiscordId: '123456789012345678' });
  });
});

describe('prova no Discord', () => {
  const q: wl.QuizQuestionView = { sessionId: 12, status: 'in_progress', index: 2, total: 10,
    question: { text: 'O que é RDM?', options: ['a', 'b', 'c', 'd'] },
    questionDeadline: '2030-01-01T12:03:00Z', deadline: '2030-01-01T12:15:00Z' };

  it('ids das respostas: só A–D, sessão e índice numéricos', () => {
    expect(wl.decodeAnswer(wl.answerId(12, 2, 3))).toEqual({ sessionId: 12, index: 2, choice: 3 });
    expect(wl.decodeAnswer('wlq:12:2:4')).toBeNull();
    expect(wl.decodeAnswer('wlq:x:2:1')).toBeNull();
    expect(wl.decodeSession(wl.formButtonId(12), 'wlf')).toBe(12);
    expect(wl.decodeSession(wl.formModalId(12), 'wlf')).toBeNull();
  });

  it('pergunta mostra número, alternativas com letra e prazos', () => {
    const b = wl.questionBody(q);
    expect(b.title).toContain('pergunta 3 de 10');
    expect(b.description).toContain('**A)** a');
    expect(b.description).toContain('**D)** d');
    expect(b.timer).toContain(`<t:${Date.UTC(2030, 0, 1, 12, 3) / 1000}:R>`);
  });

  it('resultados explicam o próximo passo', () => {
    expect(wl.resultText({ sessionId: 1, status: 'passed', score: 9, total: 10, essentialWrong: 0, formDeadline: '2030-01-01T12:45:00Z' })).toMatch(/passou.*9\/10/s);
    expect(wl.resultText({ sessionId: 1, status: 'failed', score: 8, total: 10, essentialWrong: 2, retryAfter: '2030-01-02T12:00:00Z' })).toMatch(/Reprovado.*essenciais/s);
    expect(wl.resultText({ sessionId: 1, status: 'timeout', retryAfter: '2030-01-01T13:00:00Z' })).toMatch(/Tempo esgotado/);
  });

  it('cartão destaca essenciais erradas com ⭐', () => {
    const s = wl.quizSummary({ score: 8, total: 10, essentialWrong: 1, wrong: [{ text: 'O que é RDM?', essential: true }, { text: 'Idade?', essential: false }] });
    expect(s).toContain('**8/10**');
    expect(s).toContain('⭐ O que é RDM?');
    expect(s).toContain('• Idade?');
    expect(wl.quizSummary({ score: 10, total: 10, essentialWrong: 0, wrong: [] })).toContain('Gabaritou');
  });
});

describe('servidor do Discord (layout)', () => {
  it('nomes únicos e IDs necessários ao bot', () => {
    expect(new Set(ROLES.map((r) => r.name)).size).toBe(ROLES.length);
    // Todo ID de canal/categoria que o bot exige na config sai do layout, uma vez só
    const envKeys = CATEGORIES.flatMap((c) => [c.envKey, ...c.channels.map((ch) => ch.envKey)]).filter(Boolean);
    const needed = Object.keys(Config.shape).filter((k) => /^(CHANNEL|CATEGORY)_/.test(k));
    expect([...envKeys].sort()).toEqual(needed.sort());
    const names = CATEGORIES.flatMap((c) => c.channels.map((ch) => ch.name));
    expect(new Set(names).size).toBe(names.length);
    for (const name of Object.keys(ROLE_ENV)) expect(ROLES.some((r) => r.name === name)).toBe(true);
  });

  it('staff vê tudo; @everyone não vê STAFF nem COMUNIDADE; Suspenso perde a comunidade', () => {
    const staff = CATEGORIES.find((c) => c.name === '🛡️✦ STAFF')!;
    const ow = overwritesFor(staff.access, 'text');
    expect(ow.find((o) => o.role === 'everyone')!.deny).toContain('ViewChannel');
    for (const r of STAFF_ROLES) expect(ow.find((o) => o.role === r)!.allow).toContain('ViewChannel');
    const com = overwritesFor(CATEGORIES.find((c) => c.name.includes('COMUNIDADE'))!.access, 'text');
    expect(com.find((o) => o.role === 'everyone')!.deny).toContain('ViewChannel');
    expect(com.find((o) => o.role === 'Cidadão')!.allow).toContain('SendMessages');
    expect(com.find((o) => o.role === 'Suspenso')!.deny).toContain('ViewChannel');
    const info = overwritesFor(CATEGORIES[0]!.access, 'text');
    expect(info.find((o) => o.role === 'everyone')).toMatchObject({ allow: ['ViewChannel', 'ReadMessageHistory'] });
    expect(info.find((o) => o.role === 'everyone')!.deny).toContain('SendMessages');
  });

  it('todas as mensagens fixas cabem nos limites do Discord', () => {
    const keys = CATEGORIES.flatMap((c) => c.channels.map((ch) => ch.content)).filter(Boolean) as any[];
    for (const k of keys) {
      const embeds = contentFor(k, (n) => `#${n}`);
      expect(embeds.length).toBeGreaterThan(0);
      for (const e of embeds) {
        expect(e.title.length).toBeLessThanOrEqual(256);
        expect(e.description.length).toBeLessThanOrEqual(4096);
        expect(e.description).not.toMatch(/\|---/); // nenhuma tabela crua
      }
    }
  });

  it('regulamento vira uma mensagem por seção; código penal lista artigos', () => {
    const regras = contentFor('regras', (n) => n);
    expect(regras.map((e) => e.title)).toContain('2. Roleplay');
    const cp = contentFor('codigo-penal', (n) => n).map((e) => e.description).join('\n');
    expect(cp).toContain('**Art. 101** — Homicídio doloso · 60 meses');
  });

  it('markdown: links relativos viram texto e tabelas genéricas viram lista', () => {
    const e = docToEmbeds('# T\n\n## S\nVer [doc](../x.md) e [site](https://a.b).\n\n| A | B |\n|---|---|\n| 1 | 2 |');
    expect(e[0]!.title).toBe('S');
    expect(e[0]!.description).toContain('Ver doc e [site](https://a.b).');
    expect(e[0]!.description).toContain('• **1** — 2');
  });
});

describe('apelido "Nome do Personagem | ID"', () => {
  it('valida nome e sobrenome, só letras, até 24', () => {
    expect(wl.validateCharacterName('Rafael Duarte')).toBeNull();
    expect(wl.validateCharacterName('  João   D\'Ávila-Souza ')).toBeNull();
    expect(wl.validateCharacterName('Rafael')).toMatch(/nome e sobrenome/);
    expect(wl.validateCharacterName('xX_Sniper_Xx 99')).toMatch(/só letras/);
    expect(wl.validateCharacterName('Maximiliano Bartolomeu Silva')).toMatch(/entre 5 e 24/);
  });
  it('monta o apelido dentro do limite de 32 do Discord', () => {
    expect(wl.nicknameFor('Rafael Duarte', 12)).toBe('Rafael Duarte | 12');
    expect(wl.nicknameFor('Rafael  Duarte | 3', 12)).toBe('Rafael Duarte | 12');
    const long = wl.nicknameFor('Maximiliano Bartolomeu Silva Santos', 123456);
    expect(long.length).toBeLessThanOrEqual(32);
    expect(long.endsWith(' | 123456')).toBe(true);
    expect(wl.nicknameFor('', 5)).toBe('Cidadão | 5');
  });
});
