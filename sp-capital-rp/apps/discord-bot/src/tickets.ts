// Tickets de suporte (lógica pura). Spec: docs/sp-capital-rp/specs/discord-servidor-e-prova.md §5
// O estado do ticket mora no tópico do canal — sem banco:
//   ticket:<autor>:<tipo>:<abertoEm>:<número>:<atendente|->:<prioridade>
// (o formato antigo, só com os 3 primeiros campos, continua sendo lido)

export const TICKET_TYPES = [
  { id: 'duvida', label: 'Dúvida', emoji: '❓', description: 'Perguntas sobre a cidade ou o Discord', ping: 'helper' },
  { id: 'denuncia', label: 'Denúncia', emoji: '🚨', description: 'Quebra de regra por outro jogador (com prova)', ping: 'admin' },
  { id: 'bug', label: 'Bug', emoji: '🐛', description: 'Algo quebrado no jogo (reportar rende recompensa)', ping: 'helper' },
  { id: 'revisao', label: 'Revisão de punição', emoji: '⚖️', description: 'Contestar uma punição (outro staff analisa)', ping: 'admin' },
  { id: 'doacao', label: 'Doação', emoji: '💎', description: 'Apoio, cosméticos e cargo de apoiador', ping: 'admin' },
  { id: 'org', label: 'Facção / Empresa', emoji: '🏢', description: 'Registro e assuntos de organizações', ping: 'admin' },
] as const;
export type TicketType = (typeof TICKET_TYPES)[number]['id'];

/** Quem é avisado quando o ticket abre (assuntos sensíveis vão direto para Admin+). */
export const PING_ROLES = { helper: ['Helper', 'Moderador'], admin: ['Admin'] } as const;

export const PRIORITIES = [
  { id: 'baixa', label: 'Baixa', emoji: '🟢', color: 0x2ecc71 },
  { id: 'normal', label: 'Normal', emoji: '🔵', color: 0x4aa3ff },
  { id: 'alta', label: 'Alta', emoji: '🟠', color: 0xf39c12 },
  { id: 'urgente', label: 'Urgente', emoji: '🔴', color: 0xe74c3c },
] as const;
export type Priority = (typeof PRIORITIES)[number]['id'];
export const priorityOf = (id: string) => PRIORITIES.find((p) => p.id === id) ?? PRIORITIES[1];

// IDs dos componentes
export const OPEN_ID = 'tk:open';
export const CLAIM_ID = 'tk:claim';
export const UNCLAIM_ID = 'tk:unclaim';
export const CLOSE_ID = 'tk:close';
export const CLOSE_CONFIRM_ID = 'tk:closeok';
export const CLOSE_REASON_ID = 'tk:closereason';
export const CLOSE_REASON_MODAL = 'tk:closereasonmodal';
export const ADD_ID = 'tk:add';
export const REMOVE_ID = 'tk:remove';
export const ADD_SELECT = 'tk:addsel';
export const REMOVE_SELECT = 'tk:remsel';
export const NOTIFY_ID = 'tk:notify';
export const TRANSCRIPT_ID = 'tk:transcript';
export const PRIORITY_SELECT = 'tk:prio';
export const modalId = (type: TicketType) => `tk:modal:${type}`;
export const rateId = (num: number, stars: number) => `tk:rate:${num}:${stars}`;

export function typeOf(id: string) { return TICKET_TYPES.find((t) => t.id === id); }

export function decodeModal(customId: string): TicketType | null {
  const m = /^tk:modal:([a-z]+)$/.exec(customId);
  return m && typeOf(m[1]!) ? (m[1] as TicketType) : null;
}

export function decodeRate(customId: string) {
  const m = /^tk:rate:(\d{1,7}):([1-5])$/.exec(customId);
  return m ? { num: Number(m[1]), stars: Number(m[2]) } : null;
}

export interface TicketInfo {
  discordId: string; type: TicketType; openedAt: number;
  num: number; claimedBy: string | null; priority: Priority;
}

export function encodeTopic(t: TicketInfo) {
  return `ticket:${t.discordId}:${t.type}:${t.openedAt}:${t.num}:${t.claimedBy ?? '-'}:${t.priority}`;
}

export function decodeTopic(topic: string | null | undefined): TicketInfo | null {
  const m = /^ticket:(\d{17,20}):([a-z]+):(\d+)(?::(\d+):(\d{17,20}|-):([a-z]+))?/.exec(topic ?? '');
  if (!m || !typeOf(m[2]!)) return null;
  return { discordId: m[1]!, type: m[2] as TicketType, openedAt: Number(m[3]), num: Number(m[4] ?? 0),
    claimedBy: m[5] && m[5] !== '-' ? m[5] : null, priority: priorityOf(m[6] ?? 'normal').id };
}

export const pad = (n: number) => String(n).padStart(4, '0');

/** Nome do canal: emoji・número・usuário (só letras/números, como o Discord aceita). */
export function channelName(type: TicketType, num: number, username: string) {
  const t = typeOf(type)!;
  const user = username.toLowerCase().normalize('NFD').replace(/[̀-ͯ]/g, '').replace(/[^a-z0-9]+/g, '-')
    .replace(/^-+|-+$/g, '').slice(0, 20) || 'usuario';
  return `${t.emoji}・${pad(num)}・${user}`;
}

/** Duração legível: "2 h 05 min", "12 min", "menos de 1 min". */
export function duration(ms: number) {
  const min = Math.floor(ms / 60_000);
  if (min < 1) return 'menos de 1 min';
  const h = Math.floor(min / 60);
  return h ? `${h} h ${String(min % 60).padStart(2, '0')} min` : `${min} min`;
}

export interface TranscriptLine {
  at: number; author: string; authorId: string; avatar: string; bot: boolean; content: string; attachments: string[];
}

const esc = (s: string) => s.replace(/[&<>"']/g, (c) => ({ '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;', "'": '&#39;' })[c]!);
const fmt = (ms: number) => new Date(ms).toLocaleString('pt-BR', { timeZone: 'America/Sao_Paulo' });

/** Transcrição em HTML (abre no navegador com cara de Discord). Todo texto vindo de usuário é escapado. */
export function transcriptHtml(info: TicketInfo, meta: { channel: string; closedBy: string; reason: string | null; closedAt: number },
  lines: TranscriptLine[]) {
  const t = typeOf(info.type)!;
  const rows = [...lines].sort((a, b) => a.at - b.at).map((l) => {
    const files = l.attachments.map((u) => /\.(png|jpe?g|gif|webp)(\?|$)/i.test(u)
      ? `<a href="${esc(u)}"><img class="att" src="${esc(u)}" alt="anexo"></a>` : `<a class="file" href="${esc(u)}">📎 ${esc(u.split('/').pop()!.split('?')[0]!)}</a>`).join('');
    return `<div class="msg"><img class="av" src="${esc(l.avatar)}" alt=""><div><div class="hd"><b>${esc(l.author)}</b>`
      + `${l.bot ? '<span class="bot">BOT</span>' : ''}<time>${esc(fmt(l.at))}</time></div>`
      + `<div class="tx">${esc(l.content).replace(/\n/g, '<br>')}</div>${files}</div></div>`;
  }).join('\n');
  return `<!DOCTYPE html><html lang="pt-BR"><head><meta charset="utf-8"><title>Ticket #${pad(info.num)} — ${esc(t.label)}</title>
<style>body{margin:0;background:#313338;color:#dbdee1;font:15px/1.45 "Segoe UI",Arial,sans-serif}
header{background:#1e1f22;padding:18px 24px;border-bottom:3px solid #ffcc33}header h1{margin:0 0 6px;font-size:20px;color:#fff}
header p{margin:2px 0;color:#b5bac1}.msg{display:flex;gap:14px;padding:10px 24px}.msg:hover{background:#2e3035}
.av{width:40px;height:40px;border-radius:50%}.hd b{color:#fff}.hd time{color:#949ba4;font-size:12px;margin-left:8px}
.bot{background:#5865f2;color:#fff;font-size:10px;padding:1px 5px;border-radius:4px;margin-left:6px}.tx{white-space:normal;word-break:break-word}
.att{max-width:360px;max-height:280px;border-radius:6px;margin-top:6px;display:block}.file{display:block;margin-top:6px;color:#00a8fc}</style></head>
<body><header><h1>${esc(t.emoji)} Ticket #${pad(info.num)} — ${esc(t.label)}</h1>
<p>Canal: ${esc(meta.channel)} · Aberto por ${esc(info.discordId)} em ${esc(fmt(info.openedAt))}</p>
<p>Fechado por ${esc(meta.closedBy)} em ${esc(fmt(meta.closedAt))} · Duração: ${esc(duration(meta.closedAt - info.openedAt))}</p>
${meta.reason ? `<p>Motivo: ${esc(meta.reason)}</p>` : ''}<p>${lines.length} mensagem(ns)</p></header>
${rows}
</body></html>`;
}

export const MIN_DESCRIPTION = 10;
export const MAX_DESCRIPTION = 1000;
export const MAX_REASON = 300;
