// Converte os documentos públicos (Markdown) em embeds do Discord (lógica pura).
// Discord não mostra tabelas nem links relativos: tabelas viram linhas, links viram só o texto.

export interface EmbedData { title: string; description: string }

const EMBED_MAX = 4000;

function cleanLine(line: string) {
  return line
    .replace(/\[([^\]]+)\]\((?!https?:)[^)]*\)/g, '$1') // links relativos → texto
    .replace(/^>\s?/, '');
}

function tableToLines(rows: string[]) {
  const cells = rows.map((r) => r.trim().replace(/^\||\|$/g, '').split('|').map((c) => c.trim()));
  const header = cells[0] ?? [];
  const body = cells.slice(1).filter((c) => !c.every((x) => /^:?-+:?$/.test(x)));
  // Tabela de artigos (Código Penal): "Art. · Crime · Pena · Multa · F"
  if (header[0]?.startsWith('Art')) {
    return body.map(([art, crime, pena, multa, f]) =>
      `**Art. ${art}** — ${crime} · ${pena} meses · ${multa}${f ? ` · ${f}` : ''}`);
  }
  return body.map((c) => `• ${c.map((x, i) => (i === 0 ? `**${x}**` : x)).join(' — ')}`);
}

function splitLong(title: string, text: string): EmbedData[] {
  if (text.length <= EMBED_MAX) return [{ title, description: text }];
  const out: EmbedData[] = [];
  let buf = '';
  for (const line of text.split('\n')) {
    if (buf.length + line.length + 1 > EMBED_MAX) {
      out.push({ title: out.length ? `${title} (cont.)` : title, description: buf.trimEnd() });
      buf = '';
    }
    buf += `${line}\n`;
  }
  if (buf.trim()) out.push({ title: out.length ? `${title} (cont.)` : title, description: buf.trimEnd() });
  return out;
}

/** Uma embed por seção `## `; o texto antes da primeira seção vira a embed de abertura (título = `# `). */
export function docToEmbeds(md: string): EmbedData[] {
  const lines = md.replace(/\r\n/g, '\n').split('\n');
  const sections: { title: string; lines: string[] }[] = [];
  let current = { title: '', lines: [] as string[] };
  for (const raw of lines) {
    if (/^\*\*Status:\*\*/.test(raw)) continue; // cabeçalho interno do documento
    if (raw.startsWith('# ')) { current.title = raw.slice(2).trim(); continue; }
    if (raw.startsWith('## ')) {
      if (current.title || current.lines.some((l) => l.trim())) sections.push(current);
      current = { title: raw.slice(3).trim(), lines: [] };
      continue;
    }
    current.lines.push(raw);
  }
  sections.push(current);

  const embeds: EmbedData[] = [];
  for (const s of sections) {
    const out: string[] = [];
    let table: string[] = [];
    const flush = () => { if (table.length) { out.push(...tableToLines(table)); table = []; } };
    for (const l of s.lines) {
      if (l.trim().startsWith('|')) { table.push(l); continue; }
      flush();
      out.push(cleanLine(l));
    }
    flush();
    const text = out.join('\n').replace(/\n{3,}/g, '\n\n').trim();
    if (!text) continue;
    embeds.push(...splitLong(s.title || '—', text));
  }
  return embeds;
}
