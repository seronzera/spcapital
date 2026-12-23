// SPhone — tela do celular. Toda regra está no servidor; aqui só mostra e envia pedidos.
const RES = typeof GetParentResourceName === 'function' ? GetParentResourceName() : 'spc_phone';
const $ = (s) => document.querySelector(s);
const screen = $('#screen');
let S = { number: '', name: '', contacts: [], unread: 0, call: null, gps: [], adFee: 5000 };
let route = ['home'];
let thread = null;

const post = (ep, body) => fetch(`https://${RES}/${ep}`, { method: 'POST', headers: { 'Content-Type': 'application/json' }, body: JSON.stringify(body || {}) })
  .then((r) => r.json()).catch(() => ({ ok: false }));
const req = (name, ...args) => post('req', { name, args });
const esc = (s) => String(s ?? '').replace(/[&<>"']/g, (c) => ({ '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;', "'": '&#39;' }[c]));
const brl = (c) => 'R$ ' + (Math.trunc((c || 0) / 100)).toLocaleString('pt-BR') + ',' + String(Math.abs(c || 0) % 100).padStart(2, '0');
const norm = (s) => { let d = String(s || '').replace(/\D/g, ''); if (d.length === 9 && d[0] === '9') d = '11' + d;
  return d.length === 11 && d.startsWith('119') ? `(${d.slice(0, 2)}) ${d.slice(2, 7)}-${d.slice(7)}` : String(s || ''); };
const nameOf = (n) => (S.contacts.find((c) => c.number === n) || {}).name || n;

function toast(msg) {
  const t = $('#toast'); t.textContent = msg; t.classList.remove('hidden');
  clearTimeout(toast.h); toast.h = setTimeout(() => t.classList.add('hidden'), 2600);
}
const BANK_ERR = { insufficient_funds: 'Saldo insuficiente.', invalid_amount: 'Valor inválido.', over_limit: 'Valor acima do limite.',
  pix_key_invalid: 'Chave PIX inválida.', pix_key_not_found: 'Chave PIX não encontrada.', pix_self: 'Não dá PIX para você mesmo.',
  account_frozen: 'Conta bloqueada judicialmente.', rate_limited: 'Aguarde um instante.' };

function go(r) { route.push(r); render(); }
function back() { if (route.length > 1) route.pop(); thread = null; render(); }
function home() { route = ['home']; thread = null; render(); }
$('#homebar').onclick = home;

setInterval(() => { const d = new Date(); $('#clock').textContent = d.toLocaleTimeString('pt-BR', { hour: '2-digit', minute: '2-digit' }); }, 1000);

const APPS = [
  { id: 'dial', label: 'Telefone', ic: '📞', bg: '#2fbf71' },
  { id: 'contacts', label: 'Contatos', ic: '👤', bg: '#8b95a7' },
  { id: 'zap', label: 'Zap', ic: '💬', bg: '#1f8f55' },
  { id: 'bank', label: 'Banco', ic: '🏦', bg: '#3b82f6' },
  { id: 'sos', label: 'Emergência', ic: '🚨', bg: '#e5484d' },
  { id: 'ads', label: 'Desapega', ic: '🏷️', bg: '#f59e0b' },
  { id: 'gps', label: 'GPS', ic: '🗺️', bg: '#14b8a6' },
  { id: 'garage', label: 'Garagem', ic: '🚗', bg: '#0ea5e9' },
  { id: 'docs', label: 'CNH e multas', ic: '🪪', bg: '#64748b' },
  { id: 'about', label: 'Meu número', ic: '📱', bg: '#6366f1' },
];

function header(title) { return `<h2><span class="back" data-back>‹</span>${esc(title)}</h2>`; }

async function render() {
  if (S.call) return renderCall();
  const r = route[route.length - 1];
  const fn = VIEWS[r] || VIEWS.home;
  screen.innerHTML = await fn();
  screen.querySelectorAll('[data-back]').forEach((e) => (e.onclick = back));
  BIND[r] && BIND[r]();
}

const VIEWS = {
  home: async () => `<div class="hello"><div class="time">${new Date().toLocaleTimeString('pt-BR', { hour: '2-digit', minute: '2-digit' })}</div>
    <div class="who">${esc(S.name)} · ${esc(S.number)}</div></div>
    <div class="grid">${APPS.map((a) => `<div class="app" data-app="${a.id}"><div class="ic" style="background:${a.bg}">${a.ic}</div>${a.label}
      ${a.id === 'zap' && S.unread ? `<span class="badge">${S.unread}</span>` : ''}</div>`).join('')}</div>`,

  dial: async () => {
    const rec = await req('recents');
    return header('Telefone') + `<div class="dialnum" id="num"></div><div class="keypad">${'123456789*0#'.split('').map((k) => `<button data-k="${k}">${k}</button>`).join('')}</div>
      <div class="row"><button class="ghost" id="del">⌫</button><button class="green full" id="go" style="margin:0">Ligar</button></div>
      <div class="muted" style="margin:10px 0 6px">Recentes</div><div class="list">${(rec.list || []).map((c) => `<div class="item" data-call="${esc(c.number)}">
      <div class="t">${c.outgoing ? '↗' : '↙'} ${esc(nameOf(c.number))}<span class="muted">${esc(c.at)}</span></div>
      <div class="s">${c.answered ? 'Atendida · ' + esc(c.duration) : 'Não atendida'}</div></div>`).join('') || '<div class="muted">Nenhuma ligação.</div>'}</div>`;
  },

  contacts: async () => header('Contatos') + `<button class="full" id="new">+ Novo contato</button><div class="list" style="margin-top:10px">
    ${S.contacts.map((c) => `<div class="item" data-contact="${c.id}"><div class="t">${esc(c.name)}</div><div class="s">${esc(c.number)}</div></div>`).join('') || '<div class="muted">Agenda vazia.</div>'}</div>`,

  contact: async () => {
    const c = S.contacts.find((x) => x.id == S.editing) || { name: '', number: S.prefill || '' };
    return header(c.id ? 'Editar contato' : 'Novo contato') + `<input id="cn" maxlength="32" placeholder="Nome" value="${esc(c.name)}">
      <div style="height:8px"></div><input id="cnum" maxlength="16" placeholder="(11) 9XXXX-XXXX" value="${esc(c.number)}">
      <button class="full" id="save">Salvar</button>
      ${c.id ? `<div class="row"><button class="green" style="flex:1" data-call="${esc(c.number)}">Ligar</button><button style="flex:1" data-chat="${esc(c.number)}">Mensagem</button></div>
      <button class="red full" id="delc">Apagar</button>` : ''}`;
  },

  zap: async () => {
    const r = await req('conversations');
    return header('Zap') + `<div class="row"><input id="to" placeholder="Número para nova conversa"><button id="startc">Abrir</button></div><div class="list">
      ${(r.list || []).map((c) => `<div class="item" data-chat="${esc(c.number)}"><div class="t">${esc(nameOf(c.number))}${c.unread ? `<span class="pill">${c.unread}</span>` : `<span class="muted">${esc(c.at)}</span>`}</div>
      <div class="s">${esc(c.last.slice(0, 60))}</div></div>`).join('') || '<div class="muted">Nenhuma conversa.</div>'}</div>`;
  },

  chat: async () => {
    const r = await req('thread', thread);
    S.unread = 0;
    return header(nameOf(thread)) + `<div class="chat" id="chat">${(r.messages || []).map((m) => `<div class="bubble ${m.mine ? 'mine' : ''}">${esc(m.body)}<small>${esc(m.at)}</small></div>`).join('')}</div>
      <div class="row"><input id="msg" maxlength="500" placeholder="Mensagem"><button id="send">➤</button></div>`;
  },

  bank: async () => {
    const r = await req('bank');
    if (!r.ok) return header('Banco Capital') + '<div class="muted">Banco indisponível.</div>';
    return header('Banco Capital') + `<div class="muted">${esc(r.name)}</div><div class="balance">${brl(r.balance)}</div>
      <div class="muted">PIX (chave = telefone)</div><input id="pk" placeholder="(11) 9XXXX-XXXX"><div style="height:6px"></div>
      <input id="pv" placeholder="Valor em reais" inputmode="numeric"><button class="full" id="pix">Enviar PIX</button>
      <div class="muted" style="margin:12px 0 6px">Extrato</div><div class="list">${(r.statement || []).map((e) => `<div class="item"><div class="t">${e.amount >= 0 ? '+' : '−'} ${brl(Math.abs(e.amount))}<span class="muted">${esc(e.when || e.at || '')}</span></div><div class="s">${esc(e.label || e.reason)}</div></div>`).join('')}</div>`;
  },

  sos: async () => header('Emergência') + `<div class="tabs"><button data-code="190" class="on">190 Polícia</button><button data-code="192">192 SAMU</button><button data-code="193">193 Bomb.</button></div>
    <textarea id="sost" maxlength="200" placeholder="O que está acontecendo? (sua localização aproximada vai junto)"></textarea>
    <button class="red full" id="sosgo">Chamar</button><div class="muted" style="margin-top:10px">Trote é crime e dá punição.</div>`,

  ads: async () => {
    const r = await req('ads');
    return header('Desapega') + `<button class="full" id="newad">+ Anunciar (${brl(S.adFee)})</button><div class="list" style="margin-top:10px">
      ${(r.list || []).map((a) => `<div class="item"><div class="t">${esc(a.title)}<span class="muted">${a.price != null ? brl(a.price) : ''}</span></div>
      <div class="s">${esc(a.body)}</div><div class="s">${esc(a.author)} · ${esc(a.number)} · ${esc(a.at)}</div>
      <div class="row">${a.mine ? `<button class="red" data-delad="${a.id}">Apagar</button>` : `<button class="green" data-call="${esc(a.number)}">Ligar</button><button data-chat="${esc(a.number)}">Mensagem</button>`}</div></div>`).join('') || '<div class="muted">Nenhum anúncio.</div>'}</div>`;
  },

  newad: async () => header('Novo anúncio') + `<input id="at" maxlength="48" placeholder="Título"><div style="height:8px"></div>
    <textarea id="ab" maxlength="300" placeholder="Descrição"></textarea><div style="height:8px"></div><input id="ap" placeholder="Preço em reais (opcional)" inputmode="numeric">
    <button class="full" id="postad">Publicar por ${brl(S.adFee)}</button><div class="muted" style="margin-top:8px">Fica 3 dias no ar. Máximo 3 anúncios.</div>`,

  garage: async () => {
    const r = await req('garage');
    S.cars = r.list || [];
    return header('Garagem') + `<div class="list">${S.cars.map((v, i) => `<div class="item" ${v.x ? `data-car="${i}"` : ''}><div class="t">🚗 ${esc(v.label)} <span class="muted">${esc(v.plate)}</span></div>
      <div class="s">${esc(v.where)}${v.x ? ' · toque para marcar no GPS' : ''}</div></div>`).join('') || '<div class="muted">Você não tem veículos.</div>'}</div>`;
  },

  docs: async () => {
    const r = await req('docs');
    if (!r.ok) return header('CNH e multas') + '<div class="muted">Indisponível.</div>';
    const ST = { valid: 'válida', theory: 'teórica aprovada — falta a prática', suspended: 'suspensa', revoked: 'cassada' };
    const lic = Object.entries(r.licenses || {}).map(([cat, l]) => `<div class="item"><div class="t">CNH categoria ${esc(cat)}</div><div class="s">${esc(ST[l.status] || l.status)}${l.number ? ' · nº ' + esc(l.number) : ''}</div></div>`).join('');
    const fines = (r.fines || []).map((f) => `<div class="item"><div class="t">${brl(Number(f.amount))} <span class="muted">${esc(f.at)}</span></div><div class="s">${esc(f.reason)}</div></div>`).join('');
    return header('CNH e multas') + `<div class="muted">Habilitação</div><div class="list">${lic || '<div class="muted">Sem CNH. Tire no DETRAN.</div>'}</div>
      <div class="muted" style="margin-top:10px">Multas em aberto (pague no totem do DETRAN)</div><div class="list">${fines || '<div class="muted">Nenhuma multa. 👍</div>'}</div>`;
  },

  gps: async () => header('GPS') + `<div class="list">${S.gps.map((g, i) => `<div class="item" data-gps="${i}"><div class="t">📍 ${esc(g.label)}</div></div>`).join('')}</div>`,

  about: async () => header('Meu número') + `<div class="item"><div class="t">${esc(S.name)}</div><div class="s" style="font-size:20px;margin-top:6px">${esc(S.number)}</div></div>
    <div class="muted" style="margin-top:10px">Esse número também é a sua chave PIX.</div>`,
};

function startCall(n) { n = norm(n); req('call', n).then((r) => { if (r.ok) { S.call = { state: 'ringing_out', number: n }; render(); } else toast(r.error || 'Não foi possível ligar.'); }); }
function openChat(n) { thread = norm(n); go('chat'); }

function bindCommon() {
  screen.querySelectorAll('[data-call]').forEach((e) => (e.onclick = (ev) => { ev.stopPropagation(); startCall(e.dataset.call); }));
  screen.querySelectorAll('[data-chat]').forEach((e) => (e.onclick = (ev) => { ev.stopPropagation(); openChat(e.dataset.chat); }));
}

const BIND = {
  home: () => screen.querySelectorAll('[data-app]').forEach((e) => (e.onclick = () => go(e.dataset.app))),
  dial: () => {
    let num = '';
    const show = () => ($('#num').textContent = num);
    screen.querySelectorAll('[data-k]').forEach((b) => (b.onclick = () => { if (num.length < 15) num += b.dataset.k; show(); }));
    $('#del').onclick = () => { num = num.slice(0, -1); show(); };
    $('#go').onclick = () => {
      if (['190', '192', '193'].includes(num)) { S.sosCode = num; return go('sos'); }
      startCall(num);
    };
    bindCommon();
  },
  contacts: () => {
    $('#new').onclick = () => { S.editing = null; S.prefill = ''; go('contact'); };
    screen.querySelectorAll('[data-contact]').forEach((e) => (e.onclick = () => { S.editing = e.dataset.contact; go('contact'); }));
  },
  contact: () => {
    $('#save').onclick = async () => {
      const r = await req('saveContact', $('#cn').value, $('#cnum').value, S.editing);
      if (!r.ok) return toast(r.error || 'Não salvou.');
      S.contacts = r.contacts; toast('Contato salvo.'); back();
    };
    const d = $('#delc'); if (d) d.onclick = async () => { const r = await req('deleteContact', S.editing); if (r.ok) { S.contacts = r.contacts; back(); } };
    bindCommon();
  },
  zap: () => {
    $('#startc').onclick = () => { const v = $('#to').value.trim(); if (v) openChat(v); };
    bindCommon();
  },
  chat: () => {
    const c = $('#chat'); screen.scrollTop = screen.scrollHeight;
    const send = async () => {
      const v = $('#msg').value; if (!v.trim()) return;
      const r = await req('send', thread, v);
      if (!r.ok) return toast(r.error || 'Não enviou.');
      c.insertAdjacentHTML('beforeend', `<div class="bubble mine">${esc(v)}<small>agora</small></div>`);
      $('#msg').value = ''; screen.scrollTop = screen.scrollHeight;
    };
    $('#send').onclick = send;
    $('#msg').onkeydown = (e) => { if (e.key === 'Enter') send(); };
    $('#msg').focus();
  },
  bank: () => {
    const b = $('#pix'); if (!b) return;
    b.onclick = async () => {
      b.disabled = true;
      const r = await req('pix', $('#pk').value, $('#pv').value);
      b.disabled = false;
      if (!r.ok) return toast(BANK_ERR[r.error] || 'PIX não concluído.');
      toast(`PIX enviado para ${r.to}.`); render();
    };
  },
  sos: () => {
    let code = S.sosCode || '190'; S.sosCode = null;
    const tabs = screen.querySelectorAll('[data-code]');
    const sel = () => tabs.forEach((t) => t.classList.toggle('on', t.dataset.code === code));
    tabs.forEach((t) => (t.onclick = () => { code = t.dataset.code; sel(); })); sel();
    $('#sosgo').onclick = async () => {
      const r = await req('emergency', code, $('#sost').value);
      toast(r.ok ? `Chamado enviado (${r.count} em serviço).` : (r.error || 'Não foi possível.'));
      if (r.ok) home();
    };
  },
  ads: () => {
    $('#newad').onclick = () => go('newad');
    screen.querySelectorAll('[data-delad]').forEach((e) => (e.onclick = async () => { await req('deleteAd', e.dataset.delad); render(); }));
    bindCommon();
  },
  newad: () => {
    $('#postad').onclick = async () => {
      const r = await req('postAd', $('#at').value, $('#ab').value, $('#ap').value);
      if (!r.ok) return toast(r.error || 'Não publicou.');
      toast('Anúncio publicado.'); back();
    };
  },
  garage: () => screen.querySelectorAll('[data-car]').forEach((e) => (e.onclick = () => { const v = S.cars[e.dataset.car]; post('gps', { x: v.x, y: v.y }); })),
  gps: () => screen.querySelectorAll('[data-gps]').forEach((e) => (e.onclick = () => { post('gps', S.gps[e.dataset.gps]); })),
};

function renderCall() {
  const c = S.call;
  const st = c.state === 'ringing_in' ? 'Chamando você…' : c.state === 'ringing_out' ? 'Chamando…' : 'Em chamada';
  screen.innerHTML = `<div class="callscreen"><div class="avatar">👤</div><div class="name">${esc(nameOf(c.number))}</div>
    <div class="st" id="cst">${st}</div><div class="btns">${c.state === 'ringing_in' ? '<button class="green" id="ans">📞</button>' : ''}<button class="red" id="hang">✕</button></div></div>`;
  const a = $('#ans'); if (a) a.onclick = () => post('answer');
  $('#hang').onclick = () => post('hangup');
  if (c.state === 'active') {
    const t0 = Date.now();
    clearInterval(renderCall.t);
    renderCall.t = setInterval(() => { const e = $('#cst'); if (!e || !S.call) return clearInterval(renderCall.t);
      const s = Math.floor((Date.now() - t0) / 1000); e.textContent = `Em chamada · ${Math.floor(s / 60)}:${String(s % 60).padStart(2, '0')}`; }, 1000);
  }
}

window.addEventListener('message', (e) => {
  const d = e.data || {};
  if (d.action === 'open') {
    S = Object.assign(S, d.data); S.call = d.data.call || null;
    $('#phone').classList.remove('hidden'); render();
  } else if (d.action === 'close') {
    $('#phone').classList.add('hidden');
  } else if (d.action === 'call') {
    S.call = d.data || null;
    if (!S.call) { clearInterval(renderCall.t); if (d.reason) toast(d.reason); }
    if (!$('#phone').classList.contains('hidden')) render();
  } else if (d.action === 'message') {
    if (route[route.length - 1] === 'chat' && thread === d.from) {
      const c = $('#chat'); if (c) { c.insertAdjacentHTML('beforeend', `<div class="bubble">${esc(d.body)}<small>agora</small></div>`); screen.scrollTop = screen.scrollHeight; }
    } else { S.unread++; if (route[route.length - 1] === 'home') render(); }
  }
});

document.addEventListener('keydown', (e) => { if (e.key === 'Escape') post('close'); });

// Avisa o Lua que a página carregou; insiste até ele responder
(async function avisarPronto() {
  for (;;) {
    try {
      const r = await fetch('https://spc_phone/ready', { method: 'POST', body: '{}' });
      if (r.ok && (await r.json()).ok) return;
    } catch { /* tenta de novo */ }
    await new Promise((ok) => setTimeout(ok, 250));
  }
}());

// Escala do celular pela altura da tela: ocupa ~76% da altura, entre 0,6x e 2x
function ajustarEscala() {
  const k = Math.min(2, Math.max(0.6, (window.innerHeight * 0.76) / 690));
  document.documentElement.style.setProperty('--k', k.toFixed(3));
}
window.addEventListener('resize', ajustarEscala);
ajustarEscala();
