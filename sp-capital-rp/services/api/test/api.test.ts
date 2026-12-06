// Testes da API contra MariaDB e Redis reais.
// Variáveis: DB_HOST/DB_USER/DB_PASSWORD ou DB_SOCKET; REDIS_URL. Banco usado: spc_api_test (recriado).
import { afterAll, beforeAll, describe, expect, it } from 'vitest';
import { readFileSync, readdirSync } from 'node:fs';
import { createRequire } from 'node:module';
import { join } from 'node:path';
import mysql, { type Pool, type RowDataPacket } from 'mysql2/promise';
import { createClient } from 'redis';
import { buildApp } from '../src/app.js';
import { buildEnvelope } from '../src/bridge.js';
import { BANK, QUIZ } from '../src/quiz.js';

const require = createRequire(import.meta.url);
const root = join(import.meta.dirname, '..', '..', '..');
// Verificador do lado do jogo (spc_bridge) — garante compatibilidade API ↔ jogo
const { verify, ReplayCache } = require(join(root, 'game/resources/[spc-core]/spc_bridge/protocol.js'));

const TOKEN = 't'.repeat(40);
const SECRET = 'segredo-da-ponte-de-testes';
const DB = 'spc_api_test';
const conn = process.env.DB_HOST
  ? { host: process.env.DB_HOST, port: Number(process.env.DB_PORT || 3306), user: process.env.DB_USER || 'root', password: process.env.DB_PASSWORD }
  : { socketPath: process.env.DB_SOCKET || '/run/mysqld/mysqld.sock', user: process.env.DB_USER || 'root' };

let db: Pool;
/** Relógio da API nos testes (null = hora real). */
let clock: Date | null = null;
let app: ReturnType<typeof buildApp>;
const redis = createClient({ url: process.env.REDIS_URL || 'redis://127.0.0.1:6399' });
const sub = redis.duplicate();
const commands: string[] = [];

const STAFF = '100000000000000001';
const PLAYER = '200000000000000002';
const PLAYER2 = '200000000000000003';
const auth = { authorization: `Bearer ${TOKEN}` };

beforeAll(async () => {
  const admin = await mysql.createConnection({ ...conn, multipleStatements: true });
  await admin.query(`DROP DATABASE IF EXISTS ${DB}; CREATE DATABASE ${DB} CHARACTER SET utf8mb4 COLLATE utf8mb4_unicode_ci`);
  await admin.query(`USE ${DB}`);
  const dir = join(root, 'packages/db/migrations');
  for (const f of readdirSync(dir).filter((f) => f.endsWith('.sql')).sort()) await admin.query(readFileSync(join(dir, f), 'utf8'));
  await admin.query(`INSERT INTO accounts (discord_id, whitelist_status) VALUES ('${STAFF}', 'approved'), ('300000000000000004', 'approved')`);
  await admin.query(`INSERT INTO staff (account_id, role) SELECT id, 'helper' FROM accounts WHERE discord_id = '${STAFF}'`);
  await admin.end();

  db = mysql.createPool({ ...conn, database: DB, timezone: 'Z' });
  await redis.connect();
  await sub.connect();
  await sub.subscribe('spc:cmd', (m) => commands.push(m));
  await redis.del('spc:online');
  app = buildApp({ db, redis, apiToken: TOKEN, bridgeSecret: SECRET, now: () => clock ?? new Date() });
});

afterAll(async () => {
  await app.close();
  await db.end();
  await sub.quit();
  await redis.quit();
});

const call = (method: 'GET' | 'POST', url: string, payload?: unknown, headers: Record<string, string> = auth) =>
  app.inject({ method, url, payload: payload as any, headers });

const answers = { idade: '22', experiencia: '2 anos', personagem: 'Zé Ferreira', historia: 'Mecânico da Zona Leste' };
const bankById = new Map(BANK.questions.map((q) => [q.id, q]));

/** Alternativa certa (na ordem mostrada) de cada pergunta da sessão, lida do banco. */
async function answerKey(sessionId: number): Promise<{ correct: number[]; essential: boolean[] }> {
  const [rows] = await db.query<RowDataPacket[]>('SELECT questions FROM whitelist_quiz_sessions WHERE id = ?', [sessionId]);
  const qs = (typeof rows[0]!.questions === 'string' ? JSON.parse(rows[0]!.questions) : rows[0]!.questions) as { id: string; order: number[] }[];
  return { correct: qs.map((q) => q.order.indexOf(bankById.get(q.id)!.answer)),
    essential: qs.map((q) => Boolean(bankById.get(q.id)!.topic)) };
}

/** Faz a prova inteira; `wrongEssential`/`wrongGeneral` = quantas errar de cada tipo. */
async function takeQuiz(discordId: string, wrongEssential = 0, wrongGeneral = 0) {
  const start = (await call('POST', '/v1/whitelist/quiz/start', { discordId })).json();
  const key = await answerKey(start.sessionId);
  let we = wrongEssential, wg = wrongGeneral, last: any = start;
  for (let i = 0; i < QUIZ.total; i++) {
    let choice = key.correct[i]!;
    if (key.essential[i] && we > 0) { we--; choice = (choice + 1) % 4; }
    else if (!key.essential[i] && wg > 0) { wg--; choice = (choice + 1) % 4; }
    last = (await call('POST', `/v1/whitelist/quiz/${start.sessionId}/answer`, { discordId, index: i, choice })).json();
  }
  return { sessionId: start.sessionId as number, result: last };
}

describe('autenticação', () => {
  it('health é público; o resto exige token', async () => {
    expect((await call('GET', '/health', undefined, {})).statusCode).toBe(200);
    expect((await call('GET', '/v1/server/status', undefined, {})).statusCode).toBe(401);
    expect((await call('GET', '/v1/server/status', undefined, { authorization: 'Bearer errado' })).statusCode).toBe(401);
  });
});

describe('whitelist', () => {
  let appId = 0;

  it('valida entrada', async () => {
    expect((await call('POST', '/v1/whitelist/applications', { discordId: 'abc', answers })).json().error).toBe('invalid_body');
    expect((await call('POST', '/v1/whitelist/applications', { discordId: PLAYER, answers: {} })).statusCode).toBe(400);
  });

  it('cria candidatura (com prova aprovada) e recusa duplicada', async () => {
    const quiz = await takeQuiz(PLAYER);
    expect(quiz.result).toMatchObject({ status: 'passed', score: 10, essentialWrong: 0 });
    const r = await call('POST', '/v1/whitelist/applications', { discordId: PLAYER, answers, quizSessionId: quiz.sessionId });
    expect(r.statusCode).toBe(201);
    appId = r.json().id;
    expect(r.json()).toMatchObject({ accountId: null, quiz: { score: 10, total: 10, essentialWrong: 0, wrong: [] } });
    const dup = await call('POST', '/v1/whitelist/applications', { discordId: PLAYER, answers, quizSessionId: quiz.sessionId });
    expect(dup.statusCode).toBe(409);
    expect(dup.json().error).toBe('already_pending');
  });

  it('conta já aprovada não pode pedir de novo', async () => {
    expect((await call('POST', '/v1/whitelist/applications', { discordId: STAFF, answers, quizSessionId: 1 })).json().error).toBe('already_approved');
  });

  it('listar exige staff com whitelist.review', async () => {
    expect((await call('GET', `/v1/whitelist/applications?staffDiscordId=300000000000000004`)).statusCode).toBe(403);
    const r = await call('GET', `/v1/whitelist/applications?staffDiscordId=${STAFF}`);
    expect(r.statusCode).toBe(200);
    expect(r.json().applications[0]).toMatchObject({ id: appId, discordId: PLAYER, answers: { idade: '22' } });
  });

  it('entrevista e aprovação criam a conta e publicam account.refresh assinado e aceito pela ponte', async () => {
    expect((await call('POST', `/v1/whitelist/applications/${appId}/interview`, { staffDiscordId: STAFF })).statusCode).toBe(200);
    commands.length = 0;
    const r = await call('POST', `/v1/whitelist/applications/${appId}/approve`, { staffDiscordId: STAFF });
    expect(r.statusCode).toBe(200);
    const [rows] = await db.query<RowDataPacket[]>('SELECT id, whitelist_status FROM accounts WHERE discord_id = ?', [PLAYER]);
    expect(rows[0]?.whitelist_status).toBe('approved');
    expect(r.json().accountId).toBe(Number(rows[0]?.id));

    await new Promise((res) => setTimeout(res, 200));
    expect(commands).toHaveLength(1);
    const v = verify(commands[0], SECRET, Date.now(), new ReplayCache());
    expect(v.ok).toBe(true);
    expect(v.cmd).toMatchObject({ type: 'account.refresh', payload: { discordId: PLAYER }, id: r.json().commandId });

    const [audit] = await db.query<RowDataPacket[]>("SELECT COUNT(*) AS n FROM audit_log WHERE action LIKE 'whitelist.%'");
    expect(Number(audit[0]?.n)).toBe(2);
  });

  it('não aprova duas vezes', async () => {
    const r = await call('POST', `/v1/whitelist/applications/${appId}/approve`, { staffDiscordId: STAFF });
    expect(r.json()).toMatchObject({ error: 'invalid_state', status: 'approved' });
  });

  it('reprovação exige motivo e impõe prazo de 7 dias', async () => {
    const quiz = await takeQuiz(PLAYER2, 1, 1);
    expect(quiz.result).toMatchObject({ status: 'passed', score: 8, essentialWrong: 1 });
    const created = (await call('POST', '/v1/whitelist/applications', { discordId: PLAYER2, answers, quizSessionId: quiz.sessionId })).json();
    expect(created.quiz.wrong).toHaveLength(2);
    const id = created.id;
    expect((await call('POST', `/v1/whitelist/applications/${id}/reject`, { staffDiscordId: STAFF, reason: 'x' })).statusCode).toBe(400);
    const r = await call('POST', `/v1/whitelist/applications/${id}/reject`, { staffDiscordId: STAFF, reason: 'Respostas copiadas da internet' });
    expect(r.statusCode).toBe(200);
    const again = await call('POST', '/v1/whitelist/applications', { discordId: PLAYER2, answers, quizSessionId: quiz.sessionId });
    expect((await call('POST', '/v1/whitelist/quiz/start', { discordId: PLAYER2 })).json().error).toBe('retry_later');
    expect(again.json().error).toBe('retry_later');
    expect(again.json().retryAfter).toMatch(/^\d{4}-\d{2}-\d{2}T/);
  });

  it('id inexistente → 404; staff sem permissão → 403', async () => {
    expect((await call('POST', '/v1/whitelist/applications/99999/approve', { staffDiscordId: STAFF })).statusCode).toBe(404);
    expect((await call('POST', '/v1/whitelist/applications/1/approve', { staffDiscordId: '300000000000000004' })).statusCode).toBe(403);
  });
});

describe('status e protocolo', () => {
  it('status conta jogadores do conjunto spc:online', async () => {
    await redis.sAdd('spc:online', ['1', '2', '3']);
    expect((await call('GET', '/v1/server/status')).json()).toEqual({ online: 3 });
  });

  it('envelope adulterado é recusado pela ponte', () => {
    const { envelope } = buildEnvelope(SECRET, 'player.kick', { citizenid: 'SPC1' }, 'staff:1');
    const e = JSON.parse(envelope);
    e.body = e.body.replace('SPC1', 'SPC2');
    expect(verify(JSON.stringify(e), SECRET, Date.now(), new ReplayCache()).error).toBe('invalid_signature');
  });
});

describe('liberação por ID', () => {
  const NEW = '400000000000000005';
  let id = 0;

  beforeAll(async () => {
    // Simula o que o spc_core faz quando alguém sem conta tenta entrar
    const [r] = await db.query<any>("INSERT INTO accounts (discord_id, license, whitelist_status) VALUES (?, 'license:nova', 'pending')", [NEW]);
    id = r.insertId;
    await db.query("INSERT INTO whitelist_applications (discord_id, answers) VALUES (?, '{\"a\":\"b\"}')", [NEW]);
  });

  it('consulta por ID exige staff', async () => {
    expect((await call('GET', `/v1/whitelist/accounts/${id}?staffDiscordId=300000000000000004`)).statusCode).toBe(403);
    const r = await call('GET', `/v1/whitelist/accounts/${id}?staffDiscordId=${STAFF}`);
    expect(r.json()).toMatchObject({ id, discordId: NEW, status: 'pending', characters: 0 });
  });

  it('busca pelo Discord (uso interno do bot: só token de serviço)', async () => {
    expect((await call('GET', `/v1/whitelist/accounts/by-discord/${NEW}`)).json()).toMatchObject({ id, discordId: NEW, status: 'pending' });
    expect((await call('GET', '/v1/whitelist/accounts/by-discord/400000000000000099')).statusCode).toBe(404);
    expect((await call('GET', '/v1/whitelist/accounts/by-discord/abc')).statusCode).toBe(400);
  });

  it('/liberar aprova a conta, resolve a candidatura aberta e envia account.refresh', async () => {
    commands.length = 0;
    const r = await call('POST', `/v1/whitelist/accounts/${id}/approve`, { staffDiscordId: STAFF });
    expect(r.statusCode).toBe(200);
    expect(r.json()).toMatchObject({ accountId: id, discordId: NEW });
    const [acc] = await db.query<RowDataPacket[]>('SELECT whitelist_status FROM accounts WHERE id = ?', [id]);
    expect(acc[0]?.whitelist_status).toBe('approved');
    const [apps] = await db.query<RowDataPacket[]>('SELECT status FROM whitelist_applications WHERE discord_id = ?', [NEW]);
    expect(apps[0]?.status).toBe('approved');
    await new Promise((res) => setTimeout(res, 200));
    const v = verify(commands[0], SECRET, Date.now(), new ReplayCache());
    expect(v.cmd).toMatchObject({ type: 'account.refresh', payload: { discordId: NEW } });
  });

  it('liberar de novo → invalid_state; ID inexistente → 404', async () => {
    expect((await call('POST', `/v1/whitelist/accounts/${id}/approve`, { staffDiscordId: STAFF })).json())
      .toMatchObject({ error: 'invalid_state', status: 'approved' });
    expect((await call('POST', '/v1/whitelist/accounts/999999/approve', { staffDiscordId: STAFF })).statusCode).toBe(404);
  });

  it('/negar exige motivo e só vale para pendentes', async () => {
    const [r] = await db.query<any>("INSERT INTO accounts (discord_id, whitelist_status) VALUES ('400000000000000006', 'pending')");
    expect((await call('POST', `/v1/whitelist/accounts/${r.insertId}/reject`, { staffDiscordId: STAFF })).statusCode).toBe(400);
    expect((await call('POST', `/v1/whitelist/accounts/${r.insertId}/reject`, { staffDiscordId: STAFF, reason: 'Conta alternativa' })).statusCode).toBe(200);
    // Negado pode ser liberado depois (revisão)
    expect((await call('POST', `/v1/whitelist/accounts/${r.insertId}/approve`, { staffDiscordId: STAFF })).statusCode).toBe(200);
  });

  it('conta suspensa não é liberada por /liberar', async () => {
    const [r] = await db.query<any>("INSERT INTO accounts (discord_id, whitelist_status) VALUES ('400000000000000007', 'suspended')");
    expect((await call('POST', `/v1/whitelist/accounts/${r.insertId}/approve`, { staffDiscordId: STAFF })).json().error).toBe('invalid_state');
  });
});

describe('prova (unidade)', () => {
  it('sorteia 7 essenciais de temas diferentes + 3 gerais, com alternativas embaralhadas', async () => {
    const { pickQuestions } = await import('../src/quiz.js');
    for (let n = 0; n < 50; n++) {
      const qs = pickQuestions();
      expect(qs).toHaveLength(10);
      expect(new Set(qs.map((q) => q.id)).size).toBe(10);
      const topics = qs.map((q) => bankById.get(q.id)!.topic).filter(Boolean);
      expect(new Set(topics).size).toBe(7);
      for (const q of qs) expect([...q.order].sort()).toEqual([0, 1, 2, 3]);
    }
  });

  it('8 acertos com 2 essenciais erradas reprova; 8 com 1 essencial passa', async () => {
    const { grade, pickQuestions } = await import('../src/quiz.js');
    const qs = pickQuestions();
    const right = qs.map((q) => q.order.indexOf(bankById.get(q.id)!.answer));
    const ess = qs.map((q, i) => (bankById.get(q.id)!.topic ? i : -1)).filter((i) => i >= 0);
    const gen = qs.map((q, i) => (bankById.get(q.id)!.topic ? -1 : i)).filter((i) => i >= 0);
    const flip = (idx: number[]) => right.map((c, i) => (idx.includes(i) ? (c + 1) % 4 : c));
    expect(grade(qs, flip([ess[0]!, ess[1]!]))).toMatchObject({ score: 8, essentialWrong: 2, passed: false });
    expect(grade(qs, flip([ess[0]!, gen[0]!]))).toMatchObject({ score: 8, essentialWrong: 1, passed: true });
    expect(grade(qs, flip([gen[0]!, gen[1]!, gen[2]!]))).toMatchObject({ score: 7, essentialWrong: 0, passed: false });
  });
});

describe('prova (API)', () => {
  const P = (n: number) => `5000000000000000${String(n).padStart(2, '0')}`;

  it('pergunta não traz gabarito; ordem e dono são conferidos', async () => {
    const s = (await call('POST', '/v1/whitelist/quiz/start', { discordId: P(1) })).json();
    expect(s).toMatchObject({ status: 'in_progress', index: 0, total: 10 });
    expect(s.question.options).toHaveLength(4);
    expect(JSON.stringify(s)).not.toContain('answer');
    // retomar devolve a mesma sessão
    expect((await call('POST', '/v1/whitelist/quiz/start', { discordId: P(1) })).json().sessionId).toBe(s.sessionId);
    expect((await call('POST', `/v1/whitelist/quiz/${s.sessionId}/answer`, { discordId: P(1), index: 3, choice: 0 })).json())
      .toMatchObject({ error: 'wrong_question', index: 0 });
    expect((await call('POST', `/v1/whitelist/quiz/${s.sessionId}/answer`, { discordId: P(2), index: 0, choice: 0 })).statusCode).toBe(404);
  });

  it('reprovação na prova bloqueia por 24 h', async () => {
    const q = await takeQuiz(P(3), 2, 0);
    expect(q.result).toMatchObject({ status: 'failed', score: 8, essentialWrong: 2 });
    const again = (await call('POST', '/v1/whitelist/quiz/start', { discordId: P(3) })).json();
    expect(again).toMatchObject({ error: 'quiz_cooldown', reason: 'failed' });
    const wait = new Date(again.retryAfter).getTime() - Date.now();
    expect(wait).toBeGreaterThan(QUIZ.failCooldownMs - 60_000);
    expect((await call('POST', '/v1/whitelist/applications', { discordId: P(3), answers, quizSessionId: q.sessionId })).json().error).toBe('quiz_required');
  });

  it('3 min sem responder = tempo esgotado e espera de 1 h', async () => {
    const t0 = new Date('2030-01-01T12:00:00Z');
    clock = t0;
    const s = (await call('POST', '/v1/whitelist/quiz/start', { discordId: P(4) })).json();
    clock = new Date(t0.getTime() + QUIZ.questionMs + 1000);
    expect((await call('POST', `/v1/whitelist/quiz/${s.sessionId}/answer`, { discordId: P(4), index: 0, choice: 0 })).json())
      .toMatchObject({ status: 'timeout', retryAfter: new Date(t0.getTime() + QUIZ.questionMs + QUIZ.timeoutCooldownMs).toISOString() });
    expect((await call('POST', '/v1/whitelist/quiz/start', { discordId: P(4) })).json()).toMatchObject({ error: 'quiz_cooldown', reason: 'timeout' });
    clock = new Date(t0.getTime() + QUIZ.questionMs + QUIZ.timeoutCooldownMs + 1000);
    const novo = (await call('POST', '/v1/whitelist/quiz/start', { discordId: P(4) })).json();
    expect(novo.status).toBe('in_progress');
    expect(novo.sessionId).not.toBe(s.sessionId);
    clock = null;
  });

  it('15 min no total, mesmo respondendo cada pergunta em menos de 3 min', async () => {
    const t0 = new Date('2030-02-01T12:00:00Z');
    clock = t0;
    const s = (await call('POST', '/v1/whitelist/quiz/start', { discordId: P(5) })).json();
    const key = await answerKey(s.sessionId);
    let last: any;
    for (let i = 0; i < 10; i++) {
      clock = new Date(t0.getTime() + (i + 1) * 2 * 60_000); // 2 min por pergunta
      last = (await call('POST', `/v1/whitelist/quiz/${s.sessionId}/answer`, { discordId: P(5), index: i, choice: key.correct[i] })).json();
      if (last.status !== 'in_progress') break;
    }
    expect(last.status).toBe('timeout');
    // o bot consulta o estado: também mostra timeout
    expect((await call('GET', `/v1/whitelist/quiz/${s.sessionId}?discordId=${P(5)}`)).json().status).toBe('timeout');
    clock = null;
  });

  it('aprovado na prova: start devolve o resultado; formulário vale por 30 min', async () => {
    const t0 = new Date('2030-03-01T12:00:00Z');
    clock = t0;
    const q = await takeQuiz(P(6));
    expect(q.result.status).toBe('passed');
    expect((await call('POST', '/v1/whitelist/quiz/start', { discordId: P(6) })).json()).toMatchObject({ status: 'passed', sessionId: q.sessionId });
    clock = new Date(t0.getTime() + QUIZ.formWindowMs + 1000);
    expect((await call('POST', '/v1/whitelist/applications', { discordId: P(6), answers, quizSessionId: q.sessionId })).json().error).toBe('quiz_expired');
    // depois de expirar, pode refazer a prova sem espera
    expect((await call('POST', '/v1/whitelist/quiz/start', { discordId: P(6) })).json().status).toBe('in_progress');
    clock = null;
  });

  it('candidatura com a prova de outra pessoa é recusada', async () => {
    const q = await takeQuiz(P(7));
    expect((await call('POST', '/v1/whitelist/applications', { discordId: P(8), answers, quizSessionId: q.sessionId })).json().error).toBe('quiz_required');
  });
});
