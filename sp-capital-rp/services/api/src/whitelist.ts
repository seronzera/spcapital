// Regras de whitelist. Spec: docs/sp-capital-rp/specs/api-e-bot-whitelist.md · fila-whitelist.md
import type { Pool, PoolConnection, RowDataPacket, ResultSetHeader } from 'mysql2/promise';
import { HttpError } from './errors.js';
import { roleHas } from './permissions.js';
import * as quiz from './quiz.js';

export { HttpError };

export const RETRY_DAYS = 7;

type Row = RowDataPacket & Record<string, any>;

export interface Staff { accountId: number; role: string }

/** Confere se o Discord pertence a staff ativa com a permissão exigida. */
export async function requireStaff(db: Pool, discordId: string, permission: string): Promise<Staff> {
  const [rows] = await db.query<Row[]>(
    `SELECT a.id, s.role FROM accounts a JOIN staff s ON s.account_id = a.id
     WHERE a.discord_id = ? AND s.active = 1`, [discordId]);
  const r = rows[0];
  if (!r || !roleHas(r.role, permission)) throw new HttpError(403, 'forbidden');
  return { accountId: Number(r.id), role: r.role };
}

async function audit(conn: Pool | PoolConnection, staff: Staff, action: string, target: string, after: unknown) {
  await conn.query('INSERT INTO audit_log (staff_account_id, action, target, after_data) VALUES (?, ?, ?, ?)',
    [staff.accountId, action, target, JSON.stringify(after)]);
}

/** Candidatura (v1.2): exige prova aprovada (discord-servidor-e-prova.md §3.1). */
export async function createApplication(db: Pool, discordId: string, answers: Record<string, string>, quizSessionId: number, now: Date) {
  const conn = await db.getConnection();
  try {
    await conn.beginTransaction();
    await quiz.assertEligible(conn, discordId);
    const q = await quiz.consumePassedSession(conn, quizSessionId, discordId, now);
    const [res] = await conn.query<ResultSetHeader>(
      `INSERT INTO whitelist_applications (discord_id, answers, quiz_session_id, quiz_score, quiz_essential_wrong)
       VALUES (?, ?, ?, ?, ?)`, [discordId, JSON.stringify(answers), q.sessionId, q.score, q.essentialWrong]);
    await conn.query('UPDATE whitelist_quiz_sessions SET application_id = ? WHERE id = ?', [res.insertId, q.sessionId]);
    const [acc] = await conn.query<Row[]>('SELECT id FROM accounts WHERE discord_id = ?', [discordId]);
    await conn.commit();
    return { id: res.insertId, accountId: acc[0] ? Number(acc[0].id) : null,
      quiz: { score: q.score, total: quiz.QUIZ.total, essentialWrong: q.essentialWrong, wrong: q.wrong } };
  } catch (e) {
    await conn.rollback().catch(() => {});
    throw e;
  } finally {
    conn.release();
  }
}

export async function listApplications(db: Pool, status: string, limit = 25) {
  const [rows] = await db.query<Row[]>(
    `SELECT id, discord_id, answers, status, DATE_FORMAT(created_at, '%Y-%m-%dT%H:%i:%sZ') AS created_at
     FROM whitelist_applications WHERE status = ? ORDER BY created_at, id LIMIT ?`, [status, limit]);
  return rows.map((r) => ({
    id: Number(r.id), discordId: r.discord_id, status: r.status, createdAt: r.created_at,
    answers: typeof r.answers === 'string' ? JSON.parse(r.answers) : r.answers,
  }));
}

/** Executa `fn` com a candidatura bloqueada (FOR UPDATE) e exige um dos estados permitidos. */
async function withApplication<T>(db: Pool, id: number, allowed: string[],
  fn: (conn: PoolConnection, app: Row) => Promise<T>): Promise<T> {
  const conn = await db.getConnection();
  try {
    await conn.beginTransaction();
    const [rows] = await conn.query<Row[]>('SELECT * FROM whitelist_applications WHERE id = ? FOR UPDATE', [id]);
    const app = rows[0];
    if (!app) throw new HttpError(404, 'not_found');
    if (!allowed.includes(app.status)) throw new HttpError(409, 'invalid_state', { status: app.status });
    const result = await fn(conn, app);
    await conn.commit();
    return result;
  } catch (e) {
    await conn.rollback().catch(() => {});
    throw e;
  } finally {
    conn.release();
  }
}

export function markInterview(db: Pool, staff: Staff, id: number) {
  return withApplication(db, id, ['pending'], async (conn, app) => {
    await conn.query("UPDATE whitelist_applications SET status = 'interview', reviewer_account_id = ? WHERE id = ?", [staff.accountId, id]);
    await audit(conn, staff, 'whitelist.interview', `application:${id}`, { discordId: app.discord_id });
    return { discordId: app.discord_id as string };
  });
}

export function approve(db: Pool, staff: Staff, id: number) {
  return withApplication(db, id, ['pending', 'interview'], async (conn, app) => {
    await conn.query(
      `INSERT INTO accounts (discord_id, whitelist_status) VALUES (?, 'approved')
       ON DUPLICATE KEY UPDATE whitelist_status = 'approved'`, [app.discord_id]);
    await conn.query("UPDATE whitelist_applications SET status = 'approved', reviewer_account_id = ? WHERE id = ?", [staff.accountId, id]);
    const [acc] = await conn.query<Row[]>('SELECT id FROM accounts WHERE discord_id = ?', [app.discord_id]);
    const accountId = Number(acc[0]!.id);
    await audit(conn, staff, 'whitelist.approve', `application:${id}`, { discordId: app.discord_id, accountId });
    return { discordId: app.discord_id as string, accountId };
  });
}

export function reject(db: Pool, staff: Staff, id: number, reason: string) {
  return withApplication(db, id, ['pending', 'interview'], async (conn, app) => {
    await conn.query(
      `UPDATE whitelist_applications SET status = 'rejected', reviewer_account_id = ?, retry_after = NOW() + INTERVAL ? DAY
       WHERE id = ?`, [staff.accountId, RETRY_DAYS, id]);
    await audit(conn, staff, 'whitelist.reject', `application:${id}`, { discordId: app.discord_id, reason });
    return { discordId: app.discord_id as string };
  });
}

// ---------------------------------------------------------------------------
// Liberação por ID (spec fila-whitelist §1.1): o jogador vê "Seu ID: N" ao tentar entrar.
// ---------------------------------------------------------------------------

export async function getAccount(db: Pool, id: number) { return accountWhere(db, 'id = ?', id); }
export async function getAccountByDiscord(db: Pool, discordId: string) { return accountWhere(db, 'discord_id = ?', discordId); }

async function accountWhere(db: Pool, where: 'id = ?' | 'discord_id = ?', value: number | string) {
  const [rows] = await db.query<Row[]>(
    `SELECT id, discord_id, whitelist_status, DATE_FORMAT(created_at, '%Y-%m-%dT%H:%i:%sZ') AS created_at,
            (SELECT COUNT(*) FROM characters c WHERE c.account_id = accounts.id AND c.deleted_at IS NULL) AS characters
     FROM accounts WHERE ${where}`, [value]);
  const r = rows[0];
  if (!r) throw new HttpError(404, 'not_found');
  return { id: Number(r.id), discordId: r.discord_id as string, status: r.whitelist_status as string,
    createdAt: r.created_at as string, characters: Number(r.characters) };
}

/** Executa `fn` com a conta bloqueada e exige um dos estados permitidos. */
async function withAccount<T>(db: Pool, id: number, allowed: string[],
  fn: (conn: PoolConnection, acc: Row) => Promise<T>): Promise<T> {
  const conn = await db.getConnection();
  try {
    await conn.beginTransaction();
    const [rows] = await conn.query<Row[]>('SELECT id, discord_id, whitelist_status FROM accounts WHERE id = ? FOR UPDATE', [id]);
    const acc = rows[0];
    if (!acc) throw new HttpError(404, 'not_found');
    if (!allowed.includes(acc.whitelist_status)) throw new HttpError(409, 'invalid_state', { status: acc.whitelist_status });
    const result = await fn(conn, acc);
    await conn.commit();
    return result;
  } catch (e) {
    await conn.rollback().catch(() => {});
    throw e;
  } finally {
    conn.release();
  }
}

export function approveAccount(db: Pool, staff: Staff, id: number) {
  return withAccount(db, id, ['pending', 'rejected'], async (conn, acc) => {
    await conn.query("UPDATE accounts SET whitelist_status = 'approved' WHERE id = ?", [id]);
    // Candidaturas abertas do mesmo Discord ficam resolvidas junto
    await conn.query(
      "UPDATE whitelist_applications SET status = 'approved', reviewer_account_id = ? WHERE discord_id = ? AND status IN ('pending','interview')",
      [staff.accountId, acc.discord_id]);
    await audit(conn, staff, 'whitelist.approve_id', `account:${id}`, { discordId: acc.discord_id, from: acc.whitelist_status });
    return { accountId: id, discordId: acc.discord_id as string };
  });
}

export function rejectAccount(db: Pool, staff: Staff, id: number, reason: string) {
  return withAccount(db, id, ['pending'], async (conn, acc) => {
    await conn.query("UPDATE accounts SET whitelist_status = 'rejected' WHERE id = ?", [id]);
    await audit(conn, staff, 'whitelist.reject_id', `account:${id}`, { discordId: acc.discord_id, reason });
    return { accountId: id, discordId: acc.discord_id as string };
  });
}
