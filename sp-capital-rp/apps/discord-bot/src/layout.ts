// Estrutura do servidor do Discord (dados puros). Spec: docs/sp-capital-rp/specs/discord-servidor-e-prova.md §4
// O script `npm run setup` aplica isto de forma idempotente: procura cada canal pelo nome atual OU por um
// nome antigo (`aliases`) e renomeia/move/ajusta permissões. Nada é apagado (exceto os canais padrão vazios).

export interface RoleDef { name: string; color: number; hoist?: boolean; mentionable?: boolean; staff?: boolean }

/** De cima para baixo (ordem de hierarquia). `@everyone` = Visitante. */
export const ROLES: RoleDef[] = [
  { name: 'Fundador', color: 0xff9f1a, hoist: true, staff: true },
  { name: 'Diretoria', color: 0xf1c40f, hoist: true, staff: true },
  { name: 'Head', color: 0xe67e22, hoist: true, staff: true },
  { name: 'Dev', color: 0x9b59b6, hoist: true, staff: true },
  { name: 'Admin', color: 0xe74c3c, hoist: true, staff: true },
  { name: 'Moderador', color: 0x3498db, hoist: true, staff: true },
  { name: 'Helper', color: 0x1abc9c, hoist: true, staff: true },
  { name: 'Streamer', color: 0x8e44ad, hoist: true },
  { name: 'Booster', color: 0xf47fff, hoist: true },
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
/** `deny`: cargo punido (não vê). `hide`: some para quem já passou desta etapa (ex.: Cidadão não vê a whitelist). */
export interface Access { view: string[]; send: string[]; deny?: string[]; hide?: string[] }

/** Canais só de quem ainda não foi aprovado: somem ao ganhar o cargo Cidadão (a staff continua vendo). */
const PRE_WL: Access = { view: ['everyone'], send: [], hide: ['Cidadão'] };

const PUBLIC_READ: Access = { view: ['everyone'], send: [] };
const PUBLIC_CHAT: Access = { view: ['everyone'], send: ['everyone'], deny: ['Suspenso'] };
const CITIZENS: Access = { view: ['Cidadão'], send: ['Cidadão'], deny: ['Suspenso'] };
const CITIZENS_READ: Access = { view: ['Cidadão'], send: [], deny: ['Suspenso'] };
const STAFF_ONLY: Access = { view: [], send: [] };

export type ContentKey = 'boas-vindas' | 'regras' | 'codigo-penal' | 'como-entrar' | 'faq'
  | 'golpes' | 'seja-staff' | 'boosters' | 'streamers' | 'vip' | 'atualizacoes'
  | 'rec-policia' | 'rec-hospital' | 'rec-detran' | 'rec-prefeitura'
  | 'comandos-rp' | 'tutorial-empregos' | 'sugestoes' | 'staff-guia';

export interface ChannelDef {
  name: string; type: 'text' | 'voice' | 'forum'; topic?: string; access?: Access; content?: ContentKey;
  /** Texto curto de apresentação do canal (o que é e como usar), publicado quando não há `content`. */
  intro?: string;
  /** Guardar o ID no .env do bot com esta chave. */
  envKey?: string;
  /** Nomes anteriores (o setup renomeia em vez de criar outro). */
  aliases?: string[];
}
export interface CategoryDef { name: string; access: Access; channels: ChannelDef[]; aliases?: string[]; envKey?: string }

const t = (name: string, extra: Partial<ChannelDef> = {}): ChannelDef => ({ name, type: 'text', ...extra });
const f = (name: string, extra: Partial<ChannelDef> = {}): ChannelDef => ({ name, type: 'forum', ...extra });
const v = (name: string, extra: Partial<ChannelDef> = {}): ChannelDef => ({ name, type: 'voice', ...extra });

const OOC = 'Canal **fora do personagem** (OOC). Respeito sempre (Regulamento 6.1); passar informação de cena em andamento é metagaming (2.3).';
const IC = 'Canal **dentro do personagem** (IC): escreva como o seu personagem escreveria na cidade.';

export const CATEGORIES: CategoryDef[] = [
  // Nome vazio = canais soltos no topo, fora de categoria
  { name: '', access: PUBLIC_READ, channels: [
    t('⚠️┊cuidado・golpes', { content: 'golpes', topic: 'A staff NUNCA pede senha, código ou Pix por DM' }),
  ] },
  { name: '💛✦ BEM-VINDO À SP CAPITAL', aliases: ['📢 INFORMAÇÕES'], access: PUBLIC_READ, channels: [
    t('📕┊bem・vindos', { content: 'boas-vindas', aliases: ['boas-vindas'], topic: 'Bem-vindo(a) à SP Capital RP' }),
    t('✅┊liberar・wl', { access: PRE_WL, envKey: 'CHANNEL_FORM_ID', aliases: ['formulário'], topic: 'Clique em "Fazer whitelist" e faça a prova' }),
    t('🔌┊connect', { access: PRE_WL, content: 'como-entrar', aliases: ['como-entrar'], topic: 'Como entrar na cidade (FiveM for GTAV Enhanced)' }),
    t('🟢┊status・servidor', { envKey: 'CHANNEL_STATUS_ID', aliases: ['status-servidor'], topic: 'Status da cidade, atualizado a cada minuto pelo bot' }),
    t('❓┊faq', { content: 'faq', aliases: ['faq'], topic: 'Perguntas frequentes' }),
  ] },
  { name: '📢✦ IMPORTANTE', access: PUBLIC_READ, channels: [
    t('📢┊avisos', { topic: 'Avisos rápidos da staff',
      intro: 'Avisos rápidos da staff: reinícios fora de hora, instabilidades e lembretes. Ative as notificações deste canal.' }),
    t('📢┊anúncios', { aliases: ['anúncios'], topic: 'Anúncios oficiais da diretoria',
      intro: 'Anúncios oficiais da diretoria: abertura da cidade, eventos, editais da staff e a loja oficial. Só a diretoria publica aqui.' }),
    t('📢┊atualizações', { content: 'atualizacoes', aliases: ['changelog'], topic: 'O que mudou na cidade' }),
    t('📜┊regras', { content: 'regras', aliases: ['regras'], topic: 'Regulamento Geral — leitura obrigatória' }),
    t('⚖️┊código・penal', { content: 'codigo-penal', aliases: ['código-penal'], topic: 'Código Penal da cidade' }),
  ] },
  { name: '👑✦ STAFF SP CAPITAL', aliases: ['🎫 WHITELIST'], access: PUBLIC_READ, channels: [
    t('👑┊seja・staff', { content: 'seja-staff', topic: 'Como entrar para a equipe' }),
    t('✅┊aprovados', { envKey: 'CHANNEL_RESULT_ID', aliases: ['resultado'], topic: 'Aprovações da whitelist',
      intro: 'Cada whitelist aprovada aparece aqui automaticamente. Bem-vindos à cidade! 🎉' }),
  ] },
  { name: '🚀✦ BENEFÍCIOS', access: PUBLIC_READ, channels: [
    t('🚀┊boosters', { content: 'boosters', topic: 'Quem impulsiona o servidor' }),
    t('🎬┊streamers', { content: 'streamers', topic: 'Lives da cidade' }),
    t('💎┊seja・vip', { content: 'vip', topic: 'Apoie a cidade — só cosméticos (Regulamento 8)' }),
  ] },
  { name: '💬✦ COMUNIDADE', aliases: ['💬 COMUNIDADE'], access: CITIZENS, channels: [
    t('💬┊geral', { aliases: ['geral'], intro: `Bate-papo geral da comunidade. ${OOC}` }),
    t('📸┊mídia', { aliases: ['mídia'], intro: 'Prints e fotos da cidade. Só mídia: comente nas respostas (threads desligadas, use o geral).' }),
    t('🎬┊clips', { aliases: ['clips'], intro: 'Seus melhores clipes da cidade. Sem expor cena de outra pessoa sem permissão.' }),
    f('💡┊sugestões', { content: 'sugestoes', aliases: ['sugestões'], access: CITIZENS, topic: 'Uma sugestão por postagem; vote com 👍/👎' }),
    t('🎲┊off・topic', { aliases: ['off-topic'], intro: `Qualquer assunto fora da cidade. ${OOC}` }),
  ] },
  { name: '💀✦ ORGS E FACÇÕES', aliases: ['🏴 ORGANIZAÇÕES'], access: CITIZENS_READ, channels: [
    t('💀┊recrutamento・facções', { access: CITIZENS, topic: 'Facções ilegais recrutando (Regulamento 3.6: novatos < 10 h não)',
      intro: `${IC}\nModelo: **nome da facção · o que procura · como achar vocês na cidade**. Uma mensagem por dia por facção.\nNovatos com menos de 10 h de cidade não podem ser recrutados (Regulamento 3.6).` }),
    t('🌐┊recrutamento・organizações', { access: CITIZENS, topic: 'Empresas e organizações legais recrutando',
      intro: `${IC}\nModelo: **empresa · vaga · salário ou comissão · contato no celular da cidade**. Uma mensagem por dia por empresa.` }),
  ] },
  { name: '💼✦ RECRUTAMENTOS', access: CITIZENS_READ, channels: [
    f('👮┊polícia', { content: 'rec-policia', topic: 'Concursos da PMC e da PCiv' }),
    f('🚑┊hospital', { content: 'rec-hospital', topic: 'Seleção do Hospital Central, SAMU e Bombeiros' }),
    f('📋┊detran', { content: 'rec-detran', topic: 'Seleção do DETRAN da Capital' }),
    f('🏛️┊prefeitura', { content: 'rec-prefeitura', topic: 'Seleção da Prefeitura e da Justiça' }),
  ] },
  { name: '📰✦ JORNAL', aliases: ['🏙️ CIDADE'], access: CITIZENS_READ, channels: [
    t('📰┊jornal・da・capital', { aliases: ['jornal-da-capital'], topic: 'Notícias IC da cidade',
      intro: `${IC}\nNotícias publicadas pelos jornalistas da cidade (emprego de Jornalista). Quer publicar? Procure o jornal na cidade.` }),
    t('🗞️┊classificados', { access: CITIZENS, aliases: ['classificados'], topic: 'Compra, venda e serviços (IC)',
      intro: `${IC}\nModelo: **vendo/compro/ofereço · o quê · preço em R$ da cidade · contato**. Venda por dinheiro real = ban permanente (Regulamento 5.4).` }),
    t('🎉┊eventos', { aliases: ['eventos'], topic: 'Eventos oficiais',
      intro: 'Eventos oficiais da cidade: corridas, festas, campeonatos. Data, horário e local de cada evento ficam aqui.' }),
  ] },
  { name: '🚓✦ INSTITUIÇÕES', aliases: ['🚓 INSTITUIÇÕES'], access: STAFF_ONLY, channels: INSTITUTIONS.map((r) =>
    t(`🔒┊${r.toLowerCase()}`, { access: { view: [r], send: [r] }, aliases: [r.toLowerCase()], topic: `Canal interno — ${r}`,
      intro: `Canal interno da **${r}** (só membros e staff veem). Escalas, comunicados e organização da equipe. O que acontece em serviço é IC; aqui é a parte administrativa.` })) },
  { name: '🧭✦ AJUDAS E COMANDOS', access: CITIZENS_READ, channels: [
    f('💻┊comandos・rp', { content: 'comandos-rp', topic: 'Comandos e atalhos da cidade' }),
    f('💲┊tutorial・empregos', { content: 'tutorial-empregos', topic: 'Como funcionam os empregos' }),
  ] },
  { name: '🆘✦ SUPORTE', aliases: ['🆘 SUPORTE'], access: PUBLIC_READ, channels: [
    t('🎫┊abrir・ticket', { envKey: 'CHANNEL_TICKET_ID', aliases: ['abrir-ticket'], topic: 'Escolha o tipo e abra um ticket com a staff' }),
  ] },
  // Os canais de ticket são criados pelo bot dentro desta categoria (privados: autor + staff)
  { name: '🎫✦ TICKETS', envKey: 'CATEGORY_TICKETS_ID', access: STAFF_ONLY, channels: [] },
  { name: '🔊✦ VOZ', aliases: ['🎙️ VOZ'], access: CITIZENS, channels: [
    v('🔊 Lobby', { aliases: ['Lobby'] }), v('🎉 Eventos', { aliases: ['Eventos'] }), v('🆘 Suporte', { aliases: ['Suporte'] }),
    v('⏳ Aguardando suporte', { access: PUBLIC_CHAT }),
  ] },
  { name: '🛡️✦ STAFF', aliases: ['🛡️ STAFF'], access: STAFF_ONLY, channels: [
    t('💬┊staff・chat', { content: 'staff-guia', aliases: ['staff-chat'] }),
    t('📝┊revisão・whitelist', { envKey: 'CHANNEL_REVIEW_ID', aliases: ['revisão-whitelist'], topic: 'Cartões da whitelist: Aprovar / Reprovar',
      intro: 'Cada whitelist que passou na prova chega aqui como cartão. Leia as respostas e clique em **Aprovar** (libera o ID e dá o cargo Cidadão) ou **Reprovar** (pede o motivo, que vai por DM).' }),
    t('🔨┊punições', { aliases: ['punições'], intro: 'Registro de punições. Modelo: **ID · @discord · regra quebrada · punição · prova (link)**.' }),
    t('📂┊logs・admin', { aliases: ['logs-admin'], intro: 'Resumos de ações da staff e avisos do Discord. Logs completos ficam no painel.' }),
    t('🎫┊logs・tickets', { envKey: 'CHANNEL_TICKET_LOG_ID', intro: 'Transcrição e avaliação de cada ticket fechado (automático).' }),
    t('🚨┊alertas・anticheat', { aliases: ['alertas-anticheat'], intro: 'Alertas automáticos do anticheat (em construção).' }),
    t('💰┊alertas・economia', { aliases: ['alertas-economia'], intro: 'Alertas automáticos da economia: transações fora do padrão (em construção).' }),
  ] },
];

/** Cargos cujo ID o bot precisa. */
export const ROLE_ENV: Record<string, string> = { 'Cidadão': 'ROLE_CITIZEN_ID', 'Em análise': 'ROLE_REVIEW_ID' };

/** Categorias padrão de um servidor novo (removidas pelo setup se só tiverem os canais padrão). */
export const DEFAULT_CATEGORY_NAMES = ['text channels', 'voice channels', 'canais de texto', 'canais de voz'];

/** Nome usado nas menções entre canais (ex.: ch('regras')). Aceita o nome atual ou um alias. */
export function findChannelDef(key: string): ChannelDef | undefined {
  for (const c of CATEGORIES) {
    const d = c.channels.find((ch) => ch.name === key || ch.aliases?.includes(key));
    if (d) return d;
  }
  return undefined;
}

/**
 * Permissões efetivas de um canal: staff sempre vê/escreve; `@everyone` não vê nada que não seja liberado.
 * Devolve uma lista neutra (nome do cargo → allow/deny) que o setup traduz para a API do Discord.
 */
export function overwritesFor(access: Access, type: 'text' | 'voice' | 'forum') {
  const out: { role: string; allow: string[]; deny: string[] }[] = [];
  const talk = type === 'voice' ? ['Connect', 'Speak'] : type === 'forum' ? ['SendMessages', 'SendMessagesInThreads', 'AddReactions'] : ['SendMessages', 'AddReactions'];
  const everyoneSees = access.view.includes('everyone');
  const everyoneTalks = access.send.includes('everyone');
  out.push({ role: 'everyone', allow: [...(everyoneSees ? ['ViewChannel', 'ReadMessageHistory'] : []), ...(everyoneTalks ? talk : [])],
    deny: [...(everyoneSees ? [] : ['ViewChannel']), ...(everyoneTalks ? [] : talk), 'CreatePublicThreads', 'CreatePrivateThreads'] });
  for (const r of access.view.filter((x) => x !== 'everyone')) {
    out.push({ role: r, allow: ['ViewChannel', 'ReadMessageHistory', ...(access.send.includes(r) ? talk : [])], deny: [] });
  }
  for (const r of [...(access.deny ?? []), ...(access.hide ?? [])]) out.push({ role: r, allow: [], deny: ['ViewChannel', ...talk] });
  for (const r of STAFF_ROLES) {
    out.push({ role: r, allow: ['ViewChannel', 'ReadMessageHistory', ...talk, 'ManageMessages'], deny: [] });
  }
  return out;
}
