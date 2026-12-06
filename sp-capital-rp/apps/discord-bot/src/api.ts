// Cliente da API da SP Capital (token de serviço).
import type { QuizView } from './whitelist.js';

export interface QuizSummary { score: number; total: number; essentialWrong: number; wrong: { text: string; essential: boolean }[] }
export interface ApiResult<T = any> { ok: boolean; status: number; data: T & { error?: string } }

export class SpcApi {
  constructor(private baseUrl: string, private token: string, private fetchFn: typeof fetch = fetch) {}

  private async req<T>(method: string, path: string, body?: unknown): Promise<ApiResult<T>> {
    const res = await this.fetchFn(`${this.baseUrl}${path}`, {
      method,
      headers: { authorization: `Bearer ${this.token}`, ...(body ? { 'content-type': 'application/json' } : {}) },
      body: body ? JSON.stringify(body) : undefined,
      signal: AbortSignal.timeout(8000),
    });
    const data = (await res.json().catch(() => ({}))) as T & { error?: string };
    return { ok: res.ok, status: res.status, data };
  }

  startQuiz(discordId: string) {
    return this.req<QuizView>('POST', '/v1/whitelist/quiz/start', { discordId });
  }
  answerQuiz(sessionId: number, discordId: string, index: number, choice: number) {
    return this.req<QuizView>('POST', `/v1/whitelist/quiz/${sessionId}/answer`, { discordId, index, choice });
  }
  getQuiz(sessionId: number, discordId: string) {
    return this.req<QuizView>('GET', `/v1/whitelist/quiz/${sessionId}?discordId=${discordId}`);
  }
  createApplication(discordId: string, answers: Record<string, string>, quizSessionId: number) {
    return this.req<{ id: number; accountId: number | null; quiz: QuizSummary }>('POST', '/v1/whitelist/applications', { discordId, answers, quizSessionId });
  }
  approve(id: number, staffDiscordId: string) {
    return this.req<{ discordId: string; accountId: number }>('POST', `/v1/whitelist/applications/${id}/approve`, { staffDiscordId });
  }
  reject(id: number, staffDiscordId: string, reason: string) {
    return this.req<{ discordId: string }>('POST', `/v1/whitelist/applications/${id}/reject`, { staffDiscordId, reason });
  }
  getAccount(id: number, staffDiscordId: string) {
    return this.req<{ id: number; discordId: string; status: string; createdAt: string; characters: number }>(
      'GET', `/v1/whitelist/accounts/${id}?staffDiscordId=${encodeURIComponent(staffDiscordId)}`);
  }
  /** Uso interno do bot (sem staff). 404 = a pessoa ainda não tem conta. */
  getAccountByDiscord(discordId: string) {
    return this.req<{ id: number; discordId: string; status: string; createdAt: string; characters: number }>(
      'GET', `/v1/whitelist/accounts/by-discord/${discordId}`);
  }
  approveAccount(id: number, staffDiscordId: string) {
    return this.req<{ accountId: number; discordId: string }>('POST', `/v1/whitelist/accounts/${id}/approve`, { staffDiscordId });
  }
  rejectAccount(id: number, staffDiscordId: string, reason: string) {
    return this.req<{ accountId: number; discordId: string }>('POST', `/v1/whitelist/accounts/${id}/reject`, { staffDiscordId, reason });
  }
  status() {
    return this.req<{ online: number }>('GET', '/v1/server/status');
  }
}
