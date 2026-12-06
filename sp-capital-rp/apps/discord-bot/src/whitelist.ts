// Lógica pura do fluxo de whitelist no Discord (testável sem conexão).
// Specs: docs/sp-capital-rp/specs/api-e-bot-whitelist.md §3 · discord-servidor-e-prova.md

/** Formulário curto, depois da prova aprovada (modal: máx. 5 campos). */
export const FORM_FIELDS = [
  { id: 'idade', label: 'Qual a sua idade (real)?', style: 'short', max: 3 },
  { id: 'experiencia', label: 'Sua experiência com roleplay', style: 'paragraph', max: 500 },
  { id: 'personagem', label: 'Nome e sobrenome do personagem', style: 'short', max: 24 },
  { id: 'historia', label: 'História do seu personagem', style: 'paragraph', max: 1000 },
] as const;

export const LETTERS = ['A', 'B', 'C', 'D'] as const;

// ---------------------------------------------------------------------------
// customIds (máx. 100 caracteres)
//   wl:start                         botão fixo em #formulário
//   wlq:<sessão>:<pergunta>:<0-3>    resposta da prova
//   wlf:<sessão>                     abrir formulário (após passar)
//   wlm:<sessão>                     envio do formulário (modal)
//   wl:<approve|reject>:<cand>:<discordId>   cartão de revisão
//   wl:rejectReason:<cand>:<discordId>       modal de motivo
// ---------------------------------------------------------------------------
export const START_ID = 'wl:start';

export const answerId = (sessionId: number, index: number, choice: number) => `wlq:${sessionId}:${index}:${choice}`;
export function decodeAnswer(customId: string) {
  const m = /^wlq:(\d+):(\d+):([0-3])$/.exec(customId);
  return m ? { sessionId: Number(m[1]), index: Number(m[2]), choice: Number(m[3]) } : null;
}
export const formButtonId = (sessionId: number) => `wlf:${sessionId}`;
export const formModalId = (sessionId: number) => `wlm:${sessionId}`;
export function decodeSession(customId: string, prefix: 'wlf' | 'wlm') {
  const m = new RegExp(`^${prefix}:(\\d+)$`).exec(customId);
  return m ? Number(m[1]) : null;
}

export type Action = 'approve' | 'reject';
export function encodeId(action: Action | 'rejectReason', appId: number, discordId: string) {
  return `wl:${action}:${appId}:${discordId}`;
}
export function decodeId(customId: string): { action: string; appId: number; discordId: string } | null {
  const m = /^wl:(approve|reject|rejectReason):(\d+):(\d{17,20})$/.exec(customId);
  if (!m) return null;
  return { action: m[1]!, appId: Number(m[2]), discordId: m[3]! };
}

// ---------------------------------------------------------------------------
// Visões da prova (o bot só mostra o que a API devolve; nunca conhece o gabarito)
// ---------------------------------------------------------------------------
export interface QuizQuestionView {
  sessionId: number; status: 'in_progress'; index: number; total: number;
  question: { text: string; options: string[] }; questionDeadline: string; deadline: string;
}
export interface QuizResultView {
  sessionId: number; status: 'passed' | 'failed' | 'timeout'; score?: number; essentialWrong?: number; total?: number;
  retryAfter?: string; formDeadline?: string;
}
export type QuizView = QuizQuestionView | QuizResultView;

const unix = (iso: string) => Math.floor(new Date(iso).getTime() / 1000);
export const relTime = (iso: string) => `<t:${unix(iso)}:R>`;
export const dateTime = (iso: string) => `<t:${unix(iso)}:f>`;

/** Corpo da pergunta (embed). */
export function questionBody(v: QuizQuestionView) {
  const lines = v.question.options.map((o, i) => `**${LETTERS[i]})** ${o}`);
  return {
    title: `Prova de whitelist — pergunta ${v.index + 1} de ${v.total}`,
    description: `**${v.question.text}**\n\n${lines.join('\n')}`,
    footer: 'Responda com os botões. 3 min por pergunta · 15 min no total.',
    timer: `⏱️ Esta pergunta termina ${relTime(v.questionDeadline)} · a prova termina ${relTime(v.deadline)}`,
  };
}

/** Texto do resultado. */
export function resultText(v: QuizResultView): string {
  if (v.status === 'timeout') {
    return `⏰ **Tempo esgotado.** Você pode tentar a prova de novo ${relTime(v.retryAfter!)} (${dateTime(v.retryAfter!)}).`;
  }
  const nota = `**${v.score}/${v.total}** (essenciais erradas: ${v.essentialWrong})`;
  if (v.status === 'failed') {
    return `❌ **Reprovado na prova** — nota ${nota}.\nPara passar: pelo menos 8 acertos e no máximo 1 erro nas perguntas essenciais.\n`
      + `Leia o #regras com calma. Nova tentativa ${relTime(v.retryAfter!)} (${dateTime(v.retryAfter!)}).`;
  }
  return `✅ **Você passou na prova!** Nota ${nota}.\nAgora preencha o formulário (prazo: ${relTime(v.formDeadline!)}). `
    + 'Depois disso, um admin analisa e você recebe o resultado por mensagem direta.';
}

// ---------------------------------------------------------------------------
// Erros
// ---------------------------------------------------------------------------
const ERRORS: Record<string, string> = {
  already_pending: 'Você já tem uma whitelist em análise. Aguarde o resultado por mensagem direta.',
  already_approved: 'Sua conta já está aprovada. Bem-vindo(a) à SP Capital!',
  suspended: 'Sua conta está suspensa. Abra um ticket.',
  retry_later: 'Sua última whitelist foi reprovada pela staff. Você poderá tentar de novo {retryAfter}.',
  quiz_cooldown: 'Você precisa esperar para fazer a prova de novo: liberada {retryAfter}.',
  quiz_required: 'Essa prova não vale mais. Clique em **Fazer whitelist** para começar de novo.',
  quiz_expired: 'O prazo de 30 minutos para o formulário acabou. Clique em **Fazer whitelist** para refazer a prova.',
  wrong_question: 'Essa pergunta já foi respondida. Use a mensagem mais recente da prova.',
  busy: 'Calma! Uma resposta por vez.',
  forbidden: 'Você não tem permissão para revisar whitelists.',
  invalid_state: 'Esta whitelist já foi decidida por outra pessoa.',
  not_found: 'Não encontrado.',
  invalid_body: 'Respostas inválidas. Revise e tente de novo.',
};

export function errorMessage(code: string | undefined, extra: object = {}) {
  let msg = (code && ERRORS[code]) || 'Algo deu errado. Tente novamente em instantes.';
  const retryAfter = (extra as { retryAfter?: unknown }).retryAfter;
  if (typeof retryAfter === 'string') {
    msg = msg.replace('{retryAfter}', `${relTime(retryAfter)} (${dateTime(retryAfter)})`);
  }
  return msg;
}

const ACCOUNT_ERRORS: Record<string, string> = {
  not_found: 'Não existe conta com esse ID. Peça para a pessoa tentar entrar na cidade e mandar o ID que aparece.',
  forbidden: 'Você não tem permissão para liberar whitelist.',
  invalid_body: 'Dados inválidos (o motivo precisa de pelo menos 5 caracteres).',
};

const STATUS_LABEL: Record<string, string> = {
  pending: '⏳ aguardando liberação', approved: '✅ liberada', rejected: '❌ negada', suspended: '⛔ suspensa',
};

/** Mensagem de erro dos comandos por ID. `invalid_state` explica o estado atual da conta. */
export function accountErrorMessage(code: string | undefined, extra: Record<string, unknown> = {}) {
  if (code === 'invalid_state') {
    const st = String(extra.status ?? '');
    if (st === 'approved') return 'Esse ID já está liberado.';
    if (st === 'suspended') return 'Essa conta está suspensa: a revisão é feita pelo painel da staff.';
    return `Não é possível fazer isso com essa conta agora (${STATUS_LABEL[st] ?? st}).`;
  }
  return (code && ACCOUNT_ERRORS[code]) || 'Algo deu errado. Tente novamente em instantes.';
}

export function statusLabel(status: string) { return STATUS_LABEL[status] ?? status; }

// ---------------------------------------------------------------------------
// Outros
// ---------------------------------------------------------------------------
const DISCORD_EPOCH = 1420070400000n;
/** Idade da conta Discord em dias, a partir do snowflake. */
export function accountAgeDays(discordId: string, now = Date.now()) {
  const created = Number((BigInt(discordId) >> 22n) + DISCORD_EPOCH);
  return Math.floor((now - created) / 86_400_000);
}
export const RECENT_ACCOUNT_DAYS = 30;

export function validateAge(value: string): string | null {
  const n = Number(value.trim());
  if (!Number.isInteger(n) || n < 1 || n > 120) return 'Idade inválida.';
  if (n < 16) return 'A idade mínima para jogar na SP Capital é 16 anos.';
  return null;
}

/** Nome do personagem: nome e sobrenome, só letras (cabe no apelido "Nome | ID" do Discord). */
export const CHARACTER_NAME_MAX = 24;
export function validateCharacterName(value: string): string | null {
  const v = value.trim().replace(/\s+/g, ' ');
  if (!/^[A-Za-zÀ-ÖØ-öø-ÿ'-]+( [A-Za-zÀ-ÖØ-öø-ÿ'-]+)+$/.test(v)) return 'Nome do personagem: use nome e sobrenome, só letras (ex.: Rafael Duarte).';
  if (v.length < 5 || v.length > CHARACTER_NAME_MAX) return `Nome do personagem: entre 5 e ${CHARACTER_NAME_MAX} letras.`;
  return null;
}

/** Apelido no servidor: "Nome do Personagem | ID" (limite do Discord: 32). Tira um "| N" antigo se houver. */
export function nicknameFor(name: string, accountId: number) {
  const suffix = ` | ${accountId}`;
  const base = name.replace(/\s*\|\s*\d+\s*$/, '').trim().replace(/\s+/g, ' ') || 'Cidadão';
  return base.slice(0, 32 - suffix.length).trim() + suffix;
}

/** Linha do cartão de revisão com a nota da prova e as perguntas erradas. */
export function quizSummary(q: { score: number; total: number; essentialWrong: number; wrong: { text: string; essential: boolean }[] }) {
  const head = `**${q.score}/${q.total}** · essenciais erradas: **${q.essentialWrong}**`;
  if (!q.wrong.length) return `${head}\nGabaritou ✅`;
  const list = q.wrong.map((w) => `• ${w.essential ? '⭐ ' : ''}${w.text}`).join('\n');
  return `${head}\nErrou:\n${list}`.slice(0, 1024);
}

/** Definição dos comandos de barra (registrados no servidor do Discord). */
export function slashCommands(manageRolesPermission: bigint) {
  const id = { name: 'id', description: 'ID que aparece para a pessoa ao tentar entrar na cidade', type: 4, required: true, min_value: 1 };
  const staffOnly = manageRolesPermission.toString();
  return [
    { name: 'status', description: 'Status da cidade (jogadores online)' },
    { name: 'liberar', description: 'Libera a whitelist pelo ID', options: [id], default_member_permissions: staffOnly },
    { name: 'negar', description: 'Nega a whitelist pelo ID', default_member_permissions: staffOnly,
      options: [id, { name: 'motivo', description: 'Motivo (fica registrado)', type: 3, required: true, min_length: 5, max_length: 500 }] },
    { name: 'wl', description: 'Consulta uma whitelist pelo ID', options: [id], default_member_permissions: staffOnly },
  ];
}
