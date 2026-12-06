// Tickets de suporte (lógica pura). Spec: docs/sp-capital-rp/specs/discord-servidor-e-prova.md §5
// O estado do ticket mora no tópico do canal (`ticket:<discordId>:<tipo>:<abertoEm>`) — sem banco.

export const TICKET_TYPES = [
  { id: 'duvida', label: 'Dúvida', emoji: '❓', description: 'Perguntas sobre a cidade ou o Discord' },
  { id: 'denuncia', label: 'Denúncia', emoji: '🚨', description: 'Quebra de regra por outro jogador (com prova)' },
  { id: 'bug', label: 'Bug', emoji: '🐛', description: 'Algo quebrado no jogo (reportar rende recompensa)' },
  { id: 'revisao', label: 'Revisão de punição', emoji: '⚖️', description: 'Contestar uma punição (outro staff analisa)' },
  { id: 'doacao', label: 'Doação', emoji: '💎', description: 'Apoio, cosméticos e cargo de apoiador' },
  { id: 'org', label: 'Facção / Empresa', emoji: '🏢', description: 'Registro e assuntos de organizações' },
] as const;
export type TicketType = (typeof TICKET_TYPES)[number]['id'];

export const OPEN_ID = 'tk:open';
export const CLAIM_ID = 'tk:claim';
export const CLOSE_ID = 'tk:close';
export const CLOSE_CONFIRM_ID = 'tk:closeok';
export const modalId = (type: TicketType) => `tk:modal:${type}`;
export const rateId = (channelId: string, stars: number) => `tk:rate:${channelId}:${stars}`;

export function typeOf(id: string) { return TICKET_TYPES.find((t) => t.id === id); }

export function decodeModal(customId: string): TicketType | null {
  const m = /^tk:modal:([a-z]+)$/.exec(customId);
  return m && typeOf(m[1]!) ? (m[1] as TicketType) : null;
}

export function decodeRate(customId: string) {
  const m = /^tk:rate:(\d{17,20}):([1-5])$/.exec(customId);
  return m ? { channelId: m[1]!, stars: Number(m[2]) } : null;
}

export interface TicketInfo { discordId: string; type: TicketType; openedAt: number }

export function encodeTopic(t: TicketInfo) { return `ticket:${t.discordId}:${t.type}:${t.openedAt}`; }

export function decodeTopic(topic: string | null | undefined): TicketInfo | null {
  const m = /^ticket:(\d{17,20}):([a-z]+):(\d+)/.exec(topic ?? '');
  if (!m || !typeOf(m[2]!)) return null;
  return { discordId: m[1]!, type: m[2] as TicketType, openedAt: Number(m[3]) };
}

/** Nome do canal: emoji・tipo・usuário (só letras/números, como o Discord aceita). */
export function channelName(type: TicketType, username: string) {
  const t = typeOf(type)!;
  const user = username.toLowerCase().normalize('NFD').replace(/[̀-ͯ]/g, '').replace(/[^a-z0-9]+/g, '-')
    .replace(/^-+|-+$/g, '').slice(0, 20) || 'usuario';
  return `${t.emoji}・${t.id}・${user}`;
}

export interface TranscriptLine { at: number; author: string; bot: boolean; content: string; attachments: string[] }

/** Transcrição em texto puro (vai como arquivo .txt para os logs e para o usuário). */
export function transcript(info: TicketInfo, channel: string, lines: TranscriptLine[]) {
  const d = (ms: number) => new Date(ms).toISOString().replace('T', ' ').slice(0, 19);
  const head = [`Ticket ${channel} — ${typeOf(info.type)!.label}`, `Aberto por ${info.discordId} em ${d(info.openedAt)} (UTC)`, ''];
  const body = [...lines].sort((a, b) => a.at - b.at).map((l) =>
    `[${d(l.at)}] ${l.author}${l.bot ? ' (bot)' : ''}: ${l.content}${l.attachments.length ? ` [anexos: ${l.attachments.join(' ')}]` : ''}`);
  return [...head, ...body].join('\n');
}

export const MIN_DESCRIPTION = 10;
export const MAX_DESCRIPTION = 1000;
