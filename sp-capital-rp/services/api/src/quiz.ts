// Prova de whitelist. Spec: docs/sp-capital-rp/specs/discord-servidor-e-prova.md §3
// O gabarito nunca sai da API: o bot recebe só texto e alternativas, na ordem embaralhada da sessão.
import { randomInt } from 'node:crypto';
import type { Pool, PoolConnection, ResultSetHeader, RowDataPacket } from 'mysql2/promise';
import bankJson from '../data/whitelist-quiz.json' with { type: 'json' };
import { HttpError } from './errors.js';

export const QUIZ = {
  total: 10,
  essentials: 7,
  general: 3,
  minScore: 8,
  maxEssentialWrong: 1,
  questionMs: 3 * 60_000,
  totalMs: 15 * 60_000,
  timeoutCooldownMs: 60 * 60_000,
  failCooldownMs: 24 * 60 * 60_000,
  formWindowMs: 30 * 60_000,
} as const;

export interface BankQuestion { id: string; topic?: string; text: string; options: string[]; answer: number }
export interface Bank { essentialTopics: string[]; questions: BankQuestion[] }
export interface SessionQuestion { id: string; order: number[] }

/** Valida o banco: 4 alternativas, gabarito válido, ids únicos, temas essenciais com ≥ 2 variações, ≥ 15 gerais. */
export function validateBank(bank: Bank): Bank {
  const ids = new Set<string>();
  for (const q of bank.questions) {
    if (ids.has(q.id)) throw new Error(`pergunta duplicada: ${q.id}`);
    ids.add(q.id);
    if (q.options.length !== 4) throw new Error(`${q.id}: precisa de 4 alternativas`);
    if (!Number.isInteger(q.answer) || q.answer < 0 || q.answer > 3) throw new Error(`${q.id}: gabarito inválido`);
    if (q.topic && !bank.essentialTopics.includes(q.topic)) throw new Error(`${q.id}: tema desconhecido ${q.topic}`);
  }
  if (bank.essentialTopics.length !== QUIZ.essentials) throw new Error(`precisa de ${QUIZ.essentials} temas essenciais`);
  for (const t of bank.essentialTopics) {
    if (bank.questions.filter((q) => q.topic === t).length < 2) throw new Error(`tema ${t}: precisa de ≥ 2 variações`);
  }
  if (bank.questions.filter((q) => !q.topic).length < 15) throw new Error('precisa de ≥ 15 perguntas gerais');
  return bank;
}

export const BANK: Bank = validateBank(bankJson as Bank);
const byId = new Map(BANK.questions.map((q) => [q.id, q]));

export type Rng = (maxExclusive: number) => number;
const cryptoRng: Rng = (max) => randomInt(max);

function shuffle<T>(arr: T[], rng: Rng): T[] {
  const a = [...arr];
  for (let i = a.length - 1; i > 0; i--) {
    const j = rng(i + 1);
    [a[i], a[j]] = [a[j]!, a[i]!];
  }
  return a;
}

/** Sorteia 1 variação por tema essencial + 3 gerais, embaralha a ordem das perguntas e das alternativas. */
export function pickQuestions(bank: Bank = BANK, rng: Rng = cryptoRng): SessionQuestion[] {
  const essentials = bank.essentialTopics.map((t) => {
    const variants = bank.questions.filter((q) => q.topic === t);
    return variants[rng(variants.length)]!;
  });
  const general = shuffle(bank.questions.filter((q) => !q.topic), rng).slice(0, QUIZ.general);
  return shuffle([...essentials, ...general], rng).map((q) => ({ id: q.id, order: shuffle([0, 1, 2, 3], rng) }));
}

/** Texto e alternativas na ordem mostrada (sem gabarito). */
export function render(sq: SessionQuestion) {
  const q = byId.get(sq.id);
  if (!q) throw new Error(`pergunta removida do banco: ${sq.id}`);
  return { text: q.text, options: sq.order.map((i) => q.options[i]!) };
}

/** Corrige: `answers[i]` é o índice escolhido na ordem mostrada. */
export function grade(questions: SessionQuestion[], answers: number[], bank: Bank = BANK) {
  const map = bank === BANK ? byId : new Map(bank.questions.map((q) => [q.id, q]));
  let score = 0;
  let essentialWrong = 0;
  const wrong: string[] = [];
  questions.forEach((sq, i) => {
    const q = map.get(sq.id)!;
    const chosen = answers[i];
    const correct = chosen !== undefined && sq.order[chosen] === q.answer;
    if (correct) score++;
    else {
      wrong.push(q.id);
      if (q.topic) essentialWrong++;
    }
  });
  const passed = score >= QUIZ.minScore && essentialWrong <= QUIZ.maxEssentialWrong;
  return { score, essentialWrong, wrong, passed };
}

export function questionText(id: string) { return byId.get(id)?.text ?? id; }
export function isEssential(id: string) { return Boolean(byId.get(id)?.topic); }

// ---------------------------------------------------------------------------
// Sessões no banco
// ---------------------------------------------------------------------------

type Row = RowDataPacket & Record<string, any>;
const iso = (d: Date) => d.toISOString();
const parse = <T>(v: unknown): T => (typeof v === 'string' ? JSON.parse(v) : v) as T;

/** Momento em que a sessão estourou o tempo (ou null se ainda está no prazo). */
export function timedOutAt(s: Record<string, any>, now: Date): Date | null {
  const questionDeadline = new Date(s.question_shown_at.getTime() + QUIZ.questionMs);
  const deadline = questionDeadline < s.expires_at ? questionDeadline : s.expires_at;
  return now > deadline ? deadline : null;
}

function questionView(s: Row, questions: SessionQuestion[]) {
  const shown: Date = s.question_shown_at;
  const qDeadline = new Date(Math.min(shown.getTime() + QUIZ.questionMs, (s.expires_at as Date).getTime()));
  return {
    sessionId: Number(s.id), status: 'in_progress' as const, index: Number(s.current_index), total: questions.length,
    question: render(questions[s.current_index]!), questionDeadline: iso(qDeadline), deadline: iso(s.expires_at),
  };
}

function resultView(s: Row) {
  const base = { sessionId: Number(s.id), status: s.status as string };
  if (s.status === 'timeout') return { ...base, retryAfter: iso(s.retry_after) };
  const res = { ...base, score: Number(s.score), essentialWrong: Number(s.essential_wrong), total: QUIZ.total };
  if (s.status === 'failed') return { ...res, retryAfter: iso(s.retry_after) };
  return { ...res, formDeadline: iso(new Date((s.finished_at as Date).getTime() + QUIZ.formWindowMs)), applicationId: s.application_id ? Number(s.application_id) : null };
}

export function view(s: Row) {
  return s.status === 'in_progress' ? questionView(s, parse<SessionQuestion[]>(s.questions)) : resultView(s);
}

async function markTimeout(conn: Pool | PoolConnection, s: Row, at: Date) {
  const retry = new Date(at.getTime() + QUIZ.timeoutCooldownMs);
  await conn.query("UPDATE whitelist_quiz_sessions SET status = 'timeout', finished_at = ?, retry_after = ? WHERE id = ?", [at, retry, s.id]);
  Object.assign(s, { status: 'timeout', finished_at: at, retry_after: retry });
}

/** Regras de elegibilidade comuns à prova e à candidatura. */
export async function assertEligible(conn: Pool | PoolConnection, discordId: string) {
  const [acc] = await conn.query<Row[]>('SELECT whitelist_status FROM accounts WHERE discord_id = ?', [discordId]);
  if (acc[0]?.whitelist_status === 'approved') throw new HttpError(409, 'already_approved');
  if (acc[0]?.whitelist_status === 'suspended') throw new HttpError(409, 'suspended');

  const [open] = await conn.query<Row[]>(
    "SELECT id FROM whitelist_applications WHERE discord_id = ? AND status IN ('pending','interview') LIMIT 1", [discordId]);
  if (open[0]) throw new HttpError(409, 'already_pending', { applicationId: Number(open[0].id) });

  const [wait] = await conn.query<Row[]>(
    `SELECT DATE_FORMAT(retry_after, '%Y-%m-%dT%H:%i:%sZ') AS retry_after FROM whitelist_applications
     WHERE discord_id = ? AND status = 'rejected' AND retry_after > UTC_TIMESTAMP() ORDER BY retry_after DESC LIMIT 1`, [discordId]);
  if (wait[0]) throw new HttpError(409, 'retry_later', { retryAfter: wait[0].retry_after });
}

async function withLock<T>(db: Pool, discordId: string, fn: (conn: PoolConnection) => Promise<T>): Promise<T> {
  const conn = await db.getConnection();
  try {
    const [l] = await conn.query<Row[]>('SELECT GET_LOCK(?, 5) AS ok', [`spc:quiz:${discordId}`]);
    if (Number(l[0]?.ok) !== 1) throw new HttpError(409, 'busy');
    try {
      await conn.beginTransaction();
      const result = await fn(conn);
      await conn.commit();
      return result;
    } catch (e) {
      await conn.rollback().catch(() => {});
      throw e;
    } finally {
      await conn.query('SELECT RELEASE_LOCK(?)', [`spc:quiz:${discordId}`]).catch(() => {});
    }
  } finally {
    conn.release();
  }
}

async function latestSession(conn: PoolConnection, discordId: string) {
  const [rows] = await conn.query<Row[]>(
    'SELECT * FROM whitelist_quiz_sessions WHERE discord_id = ? ORDER BY id DESC LIMIT 1 FOR UPDATE', [discordId]);
  return rows[0];
}

/** Inicia (ou retoma) a prova. Devolve a pergunta atual ou, se já passou e falta o formulário, o resultado. */
export function startQuiz(db: Pool, discordId: string, now: Date, rng: Rng = cryptoRng) {
  return withLock(db, discordId, async (conn) => {
    await assertEligible(conn, discordId);
    const last = await latestSession(conn, discordId);
    if (last) {
      if (last.status === 'in_progress') {
        const t = timedOutAt(last, now);
        if (!t) return view(last);
        await markTimeout(conn, last, t);
      }
      if ((last.status === 'timeout' || last.status === 'failed') && last.retry_after > now) {
        throw new HttpError(409, 'quiz_cooldown', { retryAfter: iso(last.retry_after), reason: last.status });
      }
      if (last.status === 'passed' && !last.application_id && now.getTime() - last.finished_at.getTime() <= QUIZ.formWindowMs) {
        return view(last);
      }
    }
    const questions = pickQuestions(BANK, rng);
    const expires = new Date(now.getTime() + QUIZ.totalMs);
    const [res] = await conn.query<ResultSetHeader>(
      `INSERT INTO whitelist_quiz_sessions (discord_id, questions, answers, question_shown_at, started_at, expires_at)
       VALUES (?, ?, '[]', ?, ?, ?)`, [discordId, JSON.stringify(questions), now, now, expires]);
    const [rows] = await conn.query<Row[]>('SELECT * FROM whitelist_quiz_sessions WHERE id = ?', [res.insertId]);
    return view(rows[0]!);
  });
}

async function ownSession(conn: PoolConnection, id: number, discordId: string) {
  const [rows] = await conn.query<Row[]>('SELECT * FROM whitelist_quiz_sessions WHERE id = ? FOR UPDATE', [id]);
  const s = rows[0];
  if (!s || s.discord_id !== discordId) throw new HttpError(404, 'not_found');
  return s;
}

/** Estado atual (marca timeout se o prazo passou). */
export function getQuiz(db: Pool, id: number, discordId: string, now: Date) {
  return withLock(db, discordId, async (conn) => {
    const s = await ownSession(conn, id, discordId);
    if (s.status === 'in_progress') {
      const t = timedOutAt(s, now);
      if (t) await markTimeout(conn, s, t);
    }
    return view(s);
  });
}

/** Registra a resposta da pergunta `index`; na última, corrige. */
export function answerQuiz(db: Pool, id: number, discordId: string, index: number, choice: number, now: Date) {
  return withLock(db, discordId, async (conn) => {
    const s = await ownSession(conn, id, discordId);
    if (s.status !== 'in_progress') return view(s);
    const t = timedOutAt(s, now);
    if (t) {
      await markTimeout(conn, s, t);
      return view(s);
    }
    if (index !== Number(s.current_index)) throw new HttpError(409, 'wrong_question', { index: Number(s.current_index) });

    const questions = parse<SessionQuestion[]>(s.questions);
    const answers = [...parse<number[]>(s.answers), choice];
    if (answers.length < questions.length) {
      await conn.query('UPDATE whitelist_quiz_sessions SET answers = ?, current_index = ?, question_shown_at = ? WHERE id = ?',
        [JSON.stringify(answers), index + 1, now, s.id]);
      return view({ ...s, answers, current_index: index + 1, question_shown_at: now });
    }

    const g = grade(questions, answers);
    const status = g.passed ? 'passed' : 'failed';
    const retry = g.passed ? null : new Date(now.getTime() + QUIZ.failCooldownMs);
    await conn.query(
      `UPDATE whitelist_quiz_sessions SET answers = ?, status = ?, score = ?, essential_wrong = ?, finished_at = ?, retry_after = ?
       WHERE id = ?`, [JSON.stringify(answers), status, g.score, g.essentialWrong, now, retry, s.id]);
    return view({ ...s, status, score: g.score, essential_wrong: g.essentialWrong, finished_at: now, retry_after: retry, application_id: null });
  });
}

/** Usada pela candidatura: exige prova aprovada, do mesmo Discord, sem candidatura, dentro da janela do formulário. */
export async function consumePassedSession(conn: PoolConnection, id: number, discordId: string, now: Date) {
  const [rows] = await conn.query<Row[]>('SELECT * FROM whitelist_quiz_sessions WHERE id = ? FOR UPDATE', [id]);
  const s = rows[0];
  if (!s || s.discord_id !== discordId || s.status !== 'passed' || s.application_id) throw new HttpError(409, 'quiz_required');
  if (now.getTime() - (s.finished_at as Date).getTime() > QUIZ.formWindowMs) throw new HttpError(409, 'quiz_expired');
  const questions = parse<SessionQuestion[]>(s.questions);
  const g = grade(questions, parse<number[]>(s.answers));
  return {
    sessionId: Number(s.id), score: g.score, essentialWrong: g.essentialWrong,
    wrong: g.wrong.map((qid) => ({ text: questionText(qid), essential: isEssential(qid) })),
  };
}
