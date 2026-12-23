// Tela da locadora. Só mostra e envia a escolha (índices); preço e cobrança são do servidor.
'use strict';
const $ = (id) => document.getElementById(id);
const RES = typeof GetParentResourceName === 'function' ? GetParentResourceName() : 'spc_rental';
const post = (name, body) => fetch(`https://${RES}/${name}`, { method: 'POST', body: JSON.stringify(body || {}) })
  .then((r) => r.json()).catch(() => ({}));

const brl = (cents) => 'R$ ' + (cents / 100).toLocaleString('pt-BR', { minimumFractionDigits: 0, maximumFractionDigits: 2 });
const STAT = { speed: 'Velocidade', accel: 'Aceleração', brake: 'Freio' };
const SHAPES = [
  // silhuetas genéricas (desenho próprio): sedã velho, sedã, sedã esportivo
  'M8 44h134v-8l-10-4-20-14H46L30 32 10 35z',
  'M6 44h138v-9l-12-4-22-13H44L26 31 8 34z',
  'M4 44h142v-7l-16-6-24-12H48L24 30 6 34z',
];
let data = null; let car = 0; let pkg = 0; let busy = false;

function carSvg(i) {
  return `<svg viewBox="0 0 150 62"><path d="${SHAPES[i] || SHAPES[0]}" fill="#2a2f42" stroke="#ffcc33" stroke-width="2"/>
    <circle cx="38" cy="46" r="9" fill="#11131c" stroke="#ffcc33" stroke-width="2"/>
    <circle cx="114" cy="46" r="9" fill="#11131c" stroke="#ffcc33" stroke-width="2"/></svg>`;
}

function render() {
  $('cars').innerHTML = data.cars.map((c, i) => `
    <div class="car ${i === car ? 'sel' : ''}" data-i="${i}">
      <div class="tier">${c.tier}</div><div class="name">${c.name}</div><div class="blurb">${c.blurb}</div>
      <div class="icon">${carSvg(i)}</div>
      ${Object.keys(STAT).map((k) => `<div class="stat"><span>${STAT[k]}</span><div class="track"><i style="width:${c.stats[k]}%"></i></div></div>`).join('')}
      <div class="hour"><b>${brl(c.perHour)}</b> / hora</div>
    </div>`).join('');
  $('pkgs').innerHTML = data.packages.map((p, i) => `
    <button class="${i === pkg ? 'sel' : ''}" data-i="${i}">${p.hours} h${p.discount ? `<small>−${p.discount}%</small>` : ''}</button>`).join('');
  const total = data.prices[car][pkg];
  $('total').textContent = brl(total);
  $('balance').textContent = brl(data.balance);
  const act = data.active;
  $('active').hidden = !act;
  if (act) $('active').textContent = `Você já tem um carro alugado (placa ${act.plate}, faltam ${Math.ceil(act.secondsLeft / 60)} min). Devolva no balcão antes de alugar outro.`;
  $('rent').disabled = busy || !!act || total > data.balance;
  $('msg').textContent = !act && total > data.balance ? 'Saldo insuficiente para esta opção.' : '';
}

$('cars').addEventListener('click', (e) => { const el = e.target.closest('.car'); if (el) { car = +el.dataset.i; render(); } });
$('pkgs').addEventListener('click', (e) => { const el = e.target.closest('button'); if (el) { pkg = +el.dataset.i; render(); } });
$('close').addEventListener('click', () => post('close'));
document.addEventListener('keydown', (e) => { if (e.key === 'Escape' && !$('app').hidden) post('close'); });

$('rent').addEventListener('click', async () => {
  if (busy) return;
  busy = true; render();
  // Lua usa índices a partir de 1
  const r = await post('rent', { car: car + 1, pkg: pkg + 1 });
  busy = false;
  if (!r || !r.ok) render();
});

window.addEventListener('message', ({ data: m }) => {
  if (m?.t === 'open') { data = m.v; car = 0; pkg = 0; busy = false; $('app').hidden = false; render(); }
  if (m?.t === 'close') { $('app').hidden = true; }
});

// Avisa o Lua que a página carregou; insiste até ele responder
(async function avisarPronto() {
  for (;;) {
    try {
      const r = await fetch('https://spc_rental/ready', { method: 'POST', body: '{}' });
      if (r.ok && (await r.json()).ok) return;
    } catch { /* tenta de novo */ }
    await new Promise((ok) => setTimeout(ok, 250));
  }
}());
