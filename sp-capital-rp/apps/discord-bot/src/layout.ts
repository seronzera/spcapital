// Estrutura do servidor do Discord (dados puros). Spec: docs/sp-capital-rp/specs/discord-servidor-e-prova.md §4
// O script `npm run setup` aplica isto de forma idempotente (procura por nome).

export interface RoleDef { name: string; color: number; hoist?: boolean; mentionable?: boolean; staff?: boolean }

/** De cima para baixo (ordem de hierarquia). `@everyone` = Visitante. */
export const ROLES: RoleDef[] = [
  { name: 'Diretoria', color: 0xf1c40f, hoist: true, staff: true },
  { name: 'Head', color: 0xe67e22, hoist: true, staff: true },
  { name: 'Dev', color: 0x9b59b6, hoist: true, staff: true },
  { name: 'Admin', color: 0xe74c3c, hoist: true, staff: true },
  { name: 'Moderador', color: 0x3498db, hoist: true, staff: true },
  { name: 'Helper', color: 0x1abc9c, hoist: true, staff: true },
  { name: 'Streamer', color: 0x8e44ad, hoist: true },
  { name: 'Apoiador Ouro', color: 0xd4af37 },
  { name: 'Apoiador Prata', color: 0xc0c0c0 },
  { name: 'Apoiador Bronze', color: 0xcd7f32 },
  { name: 'PMC', color: 0x2c3e91 },
  { name: 'PCiv', color: 0x34495e },
  { name: 'Hospital', color: 0xff6b81 },
  { name: 'DETRAN', color: 0xf39c12 },
  { name: 'Justiça', color: 0x7f8c8d },
  { name: 'Prefeitura', color: 0x16a085 },
  { name: 'Cidadão', color: 0x2ecc71, hoist: true },
  { name: 'Em análise', color: 0x95a5a6 },
  { name: 'Suspenso', color: 0x2c2c2c },
];

export const STAFF_ROLES = ROLES.filter((r) => r.staff).map((r) => r.name);
export const INSTITUTIONS = ['PMC', 'PCiv', 'Hospital', 'DETRAN', 'Justiça', 'Prefeitura'];

/** Quem vê e quem escreve (nomes de cargos; 'everyone' = @everyone). Staff sempre vê e escreve. */
export interface Access { view: string[]; send: string[]; deny?: string[] }

const PUBLIC_READ: Access = { view: ['everyone'], send: [] };
const CITIZENS: Access = { view: ['Cidadão'], send: ['Cidadão'], deny: ['Suspenso'] };
const STAFF_ONLY: Access = { view: [], send: [] };

export type ContentKey = 'boas-vindas' | 'regras' | 'codigo-penal' | 'como-entrar' | 'faq' | 'abrir-ticket' | 'status-servidor';

export interface ChannelDef {
  name: string; type: 'text' | 'voice'; topic?: string; access?: Access; content?: ContentKey;
  /** Guardar o ID no .env do bot com esta chave. */
  envKey?: string;
}
export interface CategoryDef { name: string; access: Access; channels: ChannelDef[] }

export const CATEGORIES: CategoryDef[] = [
  { name: '📢 INFORMAÇÕES', access: PUBLIC_READ, channels: [
    { name: 'boas-vindas', type: 'text', content: 'boas-vindas', topic: 'Bem-vindo(a) à SP Capital RP' },
    { name: 'regras', type: 'text', content: 'regras', topic: 'Regulamento Geral — leitura obrigatória' },
    { name: 'código-penal', type: 'text', content: 'codigo-penal', topic: 'Código Penal da cidade' },
    { name: 'anúncios', type: 'text', topic: 'Avisos oficiais da diretoria' },
    { name: 'changelog', type: 'text', topic: 'Atualizações da cidade' },
    { name: 'status-servidor', type: 'text', content: 'status-servidor', topic: 'Status e reinícios' },
    { name: 'faq', type: 'text', content: 'faq', topic: 'Perguntas frequentes' },
  ] },
  { name: '🎫 WHITELIST', access: PUBLIC_READ, channels: [
    { name: 'como-entrar', type: 'text', content: 'como-entrar', topic: 'Passo a passo para entrar na cidade' },
    { name: 'formulário', type: 'text', envKey: 'CHANNEL_FORM_ID', topic: 'Clique em "Fazer whitelist"' },
    { name: 'resultado', type: 'text', envKey: 'CHANNEL_RESULT_ID', topic: 'Aprovações da whitelist' },
  ] },
  { name: '🆘 SUPORTE', access: PUBLIC_READ, channels: [
    { name: 'abrir-ticket', type: 'text', content: 'abrir-ticket', topic: 'Suporte da staff' },
  ] },
  { name: '💬 COMUNIDADE', access: CITIZENS, channels: [
    { name: 'geral', type: 'text' }, { name: 'mídia', type: 'text' }, { name: 'clips', type: 'text' },
    { name: 'sugestões', type: 'text', topic: 'Uma sugestão por mensagem; reaja com 👍/👎' }, { name: 'off-topic', type: 'text' },
  ] },
  { name: '🏙️ CIDADE', access: { view: ['Cidadão'], send: [], deny: ['Suspenso'] }, channels: [
    { name: 'jornal-da-capital', type: 'text', topic: 'Notícias IC da cidade' },
    { name: 'classificados', type: 'text', access: CITIZENS, topic: 'Compra, venda e serviços (IC)' },
    { name: 'eventos', type: 'text', topic: 'Eventos oficiais' },
  ] },
  { name: '🚓 INSTITUIÇÕES', access: STAFF_ONLY, channels: INSTITUTIONS.map((r) => ({
    name: r.toLowerCase(), type: 'text' as const, access: { view: [r], send: [r] }, topic: `Canal interno — ${r}`,
  })) },
  { name: '🏴 ORGANIZAÇÕES', access: STAFF_ONLY, channels: [] },
  { name: '🎙️ VOZ', access: CITIZENS, channels: [
    { name: 'Lobby', type: 'voice' }, { name: 'Eventos', type: 'voice' }, { name: 'Suporte', type: 'voice' },
  ] },
  { name: '🛡️ STAFF', access: STAFF_ONLY, channels: [
    { name: 'staff-chat', type: 'text' },
    { name: 'revisão-whitelist', type: 'text', envKey: 'CHANNEL_REVIEW_ID', topic: 'Cartões da whitelist: Aprovar / Reprovar' },
    { name: 'punições', type: 'text' }, { name: 'logs-admin', type: 'text' },
    { name: 'alertas-anticheat', type: 'text' }, { name: 'alertas-economia', type: 'text' },
  ] },
];

/** Cargos cujo ID o bot precisa. */
export const ROLE_ENV: Record<string, string> = { 'Cidadão': 'ROLE_CITIZEN_ID', 'Em análise': 'ROLE_REVIEW_ID' };

/** Categorias padrão de um servidor novo (removidas pelo setup se só tiverem os canais padrão). */
export const DEFAULT_CATEGORY_NAMES = ['text channels', 'voice channels', 'canais de texto', 'canais de voz'];

/**
 * Permissões efetivas de um canal: staff sempre vê/escreve; `@everyone` não vê nada que não seja liberado.
 * Devolve uma lista neutra (nome do cargo → allow/deny) que o setup traduz para a API do Discord.
 */
export function overwritesFor(access: Access, type: 'text' | 'voice') {
  const out: { role: string; allow: string[]; deny: string[] }[] = [];
  const talk = type === 'voice' ? ['Connect', 'Speak'] : ['SendMessages', 'AddReactions'];
  const everyoneSees = access.view.includes('everyone');
  out.push({ role: 'everyone', allow: everyoneSees ? ['ViewChannel', 'ReadMessageHistory'] : [],
    deny: [...(everyoneSees ? [] : ['ViewChannel']), ...(access.send.includes('everyone') ? [] : talk), 'CreatePublicThreads', 'CreatePrivateThreads'] });
  for (const r of access.view.filter((x) => x !== 'everyone')) {
    out.push({ role: r, allow: ['ViewChannel', 'ReadMessageHistory', ...(access.send.includes(r) ? talk : [])], deny: [] });
  }
  for (const r of access.deny ?? []) out.push({ role: r, allow: [], deny: ['ViewChannel', ...talk] });
  for (const r of STAFF_ROLES) {
    out.push({ role: r, allow: ['ViewChannel', 'ReadMessageHistory', ...talk, 'ManageMessages'], deny: [] });
  }
  return out;
}
