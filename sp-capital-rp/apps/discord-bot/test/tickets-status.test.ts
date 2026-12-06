import { describe, expect, it } from 'vitest';
import { CATEGORIES, STAFF_ROLES, overwritesFor, type Access, type ChannelDef } from '../src/layout.js';
import * as st from '../src/status.js';
import * as tk from '../src/tickets.js';

describe('tickets', () => {
  const base: tk.TicketInfo = { discordId: '123456789012345678', type: 'denuncia', openedAt: 1_700_000_000_000, num: 7, claimedBy: null, priority: 'normal' };

  it('tópico guarda e devolve dono, tipo, data, número, atendente e prioridade', () => {
    expect(tk.decodeTopic(tk.encodeTopic(base))).toEqual(base);
    const claimed = { ...base, claimedBy: '223456789012345678', priority: 'urgente' as const };
    expect(tk.decodeTopic(tk.encodeTopic(claimed))).toEqual(claimed);
    expect(tk.decodeTopic('qualquer coisa')).toBeNull();
    expect(tk.decodeTopic('ticket:123456789012345678:hack:1')).toBeNull();
  });
  it('lê o tópico antigo (só autor, tipo e data)', () => {
    expect(tk.decodeTopic('ticket:123456789012345678:bug:5')).toEqual(
      { discordId: '123456789012345678', type: 'bug', openedAt: 5, num: 0, claimedBy: null, priority: 'normal' });
  });
  it('nome do canal com número e sem acento nem símbolo', () => {
    expect(tk.channelName('bug', 12, 'João.Silva__99')).toBe('🐛・0012・joao-silva-99');
    expect(tk.channelName('duvida', 1, '!!!')).toBe('❓・0001・usuario');
  });
  it('ids: modal e avaliação só aceitam valores válidos', () => {
    expect(tk.decodeModal(tk.modalId('org'))).toBe('org');
    expect(tk.decodeModal('tk:modal:xyz')).toBeNull();
    expect(tk.decodeRate(tk.rateId(7, 5))).toEqual({ num: 7, stars: 5 });
    expect(tk.decodeRate('tk:rate:7:9')).toBeNull();
  });
  it('duração legível', () => {
    expect(tk.duration(30_000)).toBe('menos de 1 min');
    expect(tk.duration(12 * 60_000)).toBe('12 min');
    expect(tk.duration(125 * 60_000)).toBe('2 h 05 min');
  });
  it('transcrição HTML em ordem e com texto escapado (sem injeção de HTML)', () => {
    const line = (at: number, content: string, att: string[] = []): tk.TranscriptLine =>
      ({ at, author: 'pessoa', authorId: '1', avatar: 'https://cdn/a.png', bot: false, content, attachments: att });
    const html = tk.transcriptHtml(base, { channel: 'canal', closedBy: 'staff', reason: '<b>motivo</b>', closedAt: base.openedAt + 60_000 },
      [line(2000, 'segunda'), line(1000, '<script>alert(1)</script>', ['https://cdn/x.png?a=1', 'https://cdn/log.txt'])]);
    expect(html.indexOf('&lt;script&gt;')).toBeLessThan(html.indexOf('segunda'));
    expect(html).not.toContain('<script>');
    expect(html).toContain('&lt;b&gt;motivo&lt;/b&gt;');
    expect(html).toContain('<img class="att" src="https://cdn/x.png?a=1"');
    expect(html).toContain('📎 log.txt');
    expect(html).toContain('Ticket #0007');
  });
  it('assuntos sensíveis avisam Admin; os demais, Helper e Moderador', () => {
    expect(tk.typeOf('denuncia')!.ping).toBe('admin');
    expect(tk.typeOf('revisao')!.ping).toBe('admin');
    expect(tk.PING_ROLES[tk.typeOf('duvida')!.ping]).toEqual(['Helper', 'Moderador']);
  });
});

describe('status da cidade', () => {
  it('lê o dynamic.json do FiveM', () => {
    expect(st.parseDynamic({ clients: 3, sv_maxclients: '8' }, 1)).toEqual({ online: true, players: 3, max: 8, at: 1 });
    expect(st.parseDynamic(null, 1).online).toBe(false);
  });
  it('só avisa queda depois de 2 falhas seguidas, e avisa a volta', () => {
    const t = new st.StatusTracker();
    const on = (at: number) => ({ online: true, players: 1, max: 8, at });
    const off = (at: number) => ({ online: false, players: 0, max: 0, at });
    expect(t.push(on(1))).toBeNull();
    expect(t.push(off(2))).toBeNull();          // 1ª falha: ignora (pode ser soluço)
    expect(t.last?.online).toBe(true);
    expect(t.push(off(3))).toBe('down');
    expect(t.since).toBe(3);
    expect(t.push(on(4))).toBe('up');
    expect(st.presenceText(t.last)).toBe('1/8 na cidade');
  });
  it('mensagem sem link de conexão não promete botão', () => {
    const e = st.statusEmbed({ online: true, players: 0, max: 8, at: 0 }, 0);
    expect(e.description).not.toContain('Entrar na cidade');
    expect(st.statusEmbed({ online: true, players: 0, max: 8, at: 0 }, 0, 'https://cfx.re/join/abc').description).toContain('Entrar na cidade');
  });
});

describe('auditoria de permissões do layout', () => {
  const all: { cat: string; access: Access; def: ChannelDef }[] = CATEGORIES.flatMap((c) =>
    c.channels.map((def) => ({ cat: c.name, access: def.access ?? c.access, def })));
  const ow = (a: Access, type: ChannelDef['type']) => overwritesFor(a, type);
  const everyone = (a: Access, type: ChannelDef['type']) => ow(a, type).find((o) => o.role === 'everyone')!;

  it('@everyone (visitante sem whitelist) só escreve na sala de espera do suporte', () => {
    const writable = all.filter(({ access, def }) => everyone(access, def.type).allow.some((p) => ['SendMessages', 'Speak'].includes(p)));
    expect(writable.map((x) => x.def.name)).toEqual(['⏳ Aguardando suporte']);
  });
  it('ninguém cria threads soltas; categorias de staff ficam invisíveis para quem não é staff', () => {
    for (const { access, def } of all) expect(everyone(access, def.type).deny).toContain('CreatePublicThreads');
    for (const c of CATEGORIES.filter((c) => c.name.includes('STAFF') && !c.name.includes('SP CAPITAL') || c.name.includes('TICKETS'))) {
      const o = ow(c.access, 'text');
      expect(o.find((x) => x.role === 'everyone')!.deny).toContain('ViewChannel');
      expect(o.filter((x) => x.allow.includes('ViewChannel')).every((x) => STAFF_ROLES.includes(x.role))).toBe(true);
    }
  });
  it('canais de instituição: só a própria instituição e a staff veem', () => {
    for (const { cat, access, def } of all.filter((x) => x.cat.includes('INSTITUIÇÕES'))) {
      const viewers = ow(access, def.type).filter((x) => x.allow.includes('ViewChannel')).map((x) => x.role);
      expect(viewers.filter((r) => !STAFF_ROLES.includes(r)), `${cat} / ${def.name}`).toHaveLength(1);
    }
  });
  it('aprovado (Cidadão) deixa de ver os canais da whitelist; visitante e staff continuam vendo', () => {
    const pre = all.filter((x) => x.access.hide?.includes('Cidadão')).map((x) => x.def.name);
    expect(pre).toEqual(['✅┊liberar・wl', '🔌┊connect']);
    for (const { access, def } of all.filter((x) => pre.includes(x.def.name))) {
      const o = ow(access, def.type);
      expect(o.find((x) => x.role === 'everyone')!.allow).toContain('ViewChannel');
      expect(o.find((x) => x.role === 'Cidadão')!.deny).toContain('ViewChannel');
      for (const r of STAFF_ROLES) expect(o.find((x) => x.role === r)!.allow).toContain('ViewChannel');
    }
  });
  it('Suspenso perde a voz em tudo que é de cidadão', () => {
    for (const { access, def } of all.filter((x) => x.access.view.includes('Cidadão'))) {
      expect(ow(access, def.type).find((x) => x.role === 'Suspenso')?.deny, def.name).toContain('ViewChannel');
    }
  });
  it('todo canal de texto e fórum tem conteúdo ou apresentação (exceto os que o bot preenche sozinho)', () => {
    const botOwned = new Set(['CHANNEL_FORM_ID', 'CHANNEL_STATUS_ID', 'CHANNEL_TICKET_ID']);
    const empty = all.filter(({ def }) => def.type !== 'voice' && !def.content && !def.intro && !botOwned.has(def.envKey ?? ''));
    expect(empty.map((x) => x.def.name)).toEqual([]);
  });
});
