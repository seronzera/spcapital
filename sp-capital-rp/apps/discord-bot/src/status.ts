// Monitor de status da cidade (lógica pura). Spec: docs/sp-capital-rp/specs/discord-servidor-e-prova.md §6
// Lê o `dynamic.json` público do servidor FiveM (o mesmo dado do navegador de servidores).

export interface Snapshot { online: boolean; players: number; max: number; at: number }

export function parseDynamic(json: unknown, at: number): Snapshot {
  const o = (json ?? {}) as { clients?: unknown; sv_maxclients?: unknown };
  const players = Number(o.clients);
  const max = Number(o.sv_maxclients);
  if (!Number.isFinite(players) || !Number.isFinite(max)) return { online: false, players: 0, max: 0, at };
  return { online: true, players, max, at };
}

/** Só considera "caiu" depois de N falhas seguidas (evita alarme falso num restart rápido ou soluço de rede). */
export const OFFLINE_AFTER_FAILS = 2;

export class StatusTracker {
  last: Snapshot | null = null;
  since = 0;
  private fails = 0;
  /** Devolve 'up' / 'down' quando o estado público muda; null quando não mudou. */
  push(s: Snapshot): 'up' | 'down' | null {
    if (!s.online) {
      this.fails++;
      if (this.fails < OFFLINE_AFTER_FAILS && this.last?.online) return null;
    } else this.fails = 0;
    const was = this.last?.online;
    if (was === undefined || was !== s.online) this.since = s.at;
    this.last = s;
    if (was === undefined || was === s.online) return null;
    return s.online ? 'up' : 'down';
  }
}

export function presenceText(s: Snapshot | null) {
  if (!s) return 'verificando a cidade…';
  return s.online ? `${s.players}/${s.max} na cidade` : 'cidade offline';
}

export function statusEmbed(s: Snapshot | null, since: number, connectUrl?: string) {
  const ts = (ms: number) => `<t:${Math.floor(ms / 1000)}:R>`;
  if (!s) return { title: '⏳ Verificando a cidade…', description: 'Aguarde alguns segundos.', color: 0x95a5a6 };
  const lines = s.online
    ? [`**Status:** 🟢 Online ${since ? `(desde ${ts(since)})` : ''}`, `**Jogadores:** ${s.players}/${s.max}`]
    : [`**Status:** 🔴 Offline ${since ? `(desde ${ts(since)})` : ''}`, 'A cidade está fora do ar. Acompanhe os avisos da staff.'];
  lines.push('', '**Como entrar:** abra o Discord, depois o **FiveM for GTAV Enhanced**'
    + (connectUrl ? ' e clique em **Entrar na cidade** abaixo.' : ' e procure **SP Capital** na lista de servidores.'));
  lines.push('', `-# Atualizado ${ts(s.at)} · checagem a cada minuto`);
  return { title: '🏙️ SP Capital RP — Status da cidade', description: lines.join('\n'), color: s.online ? 0x2ecc71 : 0xe74c3c };
}
