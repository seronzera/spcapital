// Tela de carregamento: progresso real do FiveM, dicas do regulamento, garoa e janelas acendendo.
'use strict';

// ---------------------------------------------------------------- dicas (Regulamento Geral)
const TIPS = [
  ['Amor à vida', 'Seu personagem teme a morte. Arma apontada e sem chance real? Coopere (Regulamento 2.1).'],
  ['Metagaming', 'Nada de usar informação de fora do personagem — live, Discord ou chamada (2.3).'],
  ['Powergaming', 'Dê chance de reação ao outro. Ações irreais forçadas são proibidas (2.4).'],
  ['Combat logging', 'Desconectar para fugir de consequência dá punição automática (2.5).'],
  ['Esquecimento', 'Respawnou no hospital? Seu personagem esquece os 15 minutos antes da morte (2.7).'],
  ['Zonas seguras', 'Hospital, delegacias, DETRAN, prefeitura, fórum e Agência de Empregos: 50 m sem crime (2.9).'],
  ['Novatos', 'Quem tem menos de 10 h de cidade não pode ser recrutado por facção ilegal (3.6).'],
  ['Bugs', 'Achou um bug? Reporte por ticket e ganhe recompensa. Explorar dá punição (5.2).'],
  ['Dinheiro real', 'Vender dinheiro, itens ou contas do jogo por dinheiro real = ban permanente (5.4).'],
  ['Punições', 'Discordou de uma punição? Abra um ticket de revisão. Nunca em canal público (6.2).'],
  ['Golpes', 'A staff nunca pede senha, código de verificação ou Pix por mensagem.'],
  ['Primeiros passos', 'Comece pela Agência de Empregos no Centro: emprego livre, sem precisar de nada.'],
];

const tipText = document.getElementById('tip-text');
const tipLabel = document.getElementById('tip-label');
const dots = document.getElementById('tip-dots');
let tip = Math.floor(Math.random() * TIPS.length);
TIPS.forEach(() => dots.appendChild(document.createElement('span')));

function showTip(i) {
  tipText.classList.add('out');
  setTimeout(() => {
    tipLabel.textContent = TIPS[i][0];
    tipText.textContent = TIPS[i][1];
    [...dots.children].forEach((d, k) => d.classList.toggle('on', k === i));
    tipText.classList.remove('out');
  }, 450);
}
showTip(tip);
setInterval(() => { tip = (tip + 1) % TIPS.length; showTip(tip); }, 8000);

// ---------------------------------------------------------------- progresso real
const fill = document.getElementById('fill');
const pct = document.getElementById('pct');
const stage = document.getElementById('stage');
let shown = 0;
let target = 0;
const state = { init: { count: 1, done: 0 }, files: { count: 1, done: 0 }, map: 0 };

const STAGE_NAMES = {
  INIT_BEFORE_MAP_LOADED: 'Preparando o jogo',
  MAP: 'Carregando o mapa da cidade',
  INIT_AFTER_MAP_LOADED: 'Montando a cidade',
  INIT_SESSION: 'Entrando na sessão',
};

function setTarget(v) { target = Math.max(target, Math.min(1, v)); }
function tick() {
  shown += (target - shown) * 0.08;
  const p = Math.round(shown * 100);
  fill.style.width = `${p}%`;
  pct.textContent = `${p}%`;
  if (p >= 100) stage.textContent = 'Quase lá — abrindo a escolha de personagem…';
}
setInterval(tick, 50);

const handlers = {
  loadProgress: (d) => setTarget(d.loadFraction),
  startInitFunctionOrder: (d) => {
    state.init = { count: d.count || 1, done: 0 };
    if (STAGE_NAMES[d.type]) stage.textContent = `${STAGE_NAMES[d.type]}…`;
  },
  initFunctionInvoking: () => { state.init.done++; },
  startDataFileEntries: (d) => { state.files = { count: d.count || 1, done: 0 }; stage.textContent = 'Carregando arquivos da cidade…'; },
  onDataFileEntry: () => { state.files.done++; setTarget(0.1 + 0.4 * (state.files.done / state.files.count)); },
  performMapLoadFunction: () => { state.map++; stage.textContent = `${STAGE_NAMES.MAP}…`; },
  endInitFunction: (d) => { if (d.type === 'INIT_SESSION') setTarget(1); },
};
window.addEventListener('message', (e) => {
  const fn = e.data && handlers[e.data.eventName];
  if (fn) fn(e.data);
});

// Nome do jogador (o FiveM entrega na tela de carregamento)
const handover = window.nuiHandoverData || {};
if (handover.name) document.getElementById('player').textContent = ` · Bem-vindo(a), ${handover.name}`;

// ---------------------------------------------------------------- janelas acendendo
const win = document.getElementById('windows');
const NS = 'http://www.w3.org/2000/svg';
const rects = [];
for (let i = 0; i < 70; i++) {
  const r = document.createElementNS(NS, 'rect');
  r.setAttribute('x', String(40 + Math.random() * 1840));
  r.setAttribute('y', String(250 + Math.random() * 150));
  r.setAttribute('width', '5'); r.setAttribute('height', '8');
  win.appendChild(r); rects.push(r);
}
setInterval(() => { rects[Math.floor(Math.random() * rects.length)].classList.toggle('on'); }, 220);
rects.forEach((r) => { if (Math.random() < 0.35) r.classList.add('on'); });

// ---------------------------------------------------------------- garoa paulistana
const canvas = document.getElementById('rain');
const ctx = canvas.getContext('2d');
let drops = [];
function resize() {
  canvas.width = innerWidth; canvas.height = innerHeight;
  drops = Array.from({ length: Math.round(innerWidth / 9) }, () => ({
    x: Math.random() * innerWidth, y: Math.random() * innerHeight, l: 8 + Math.random() * 14, v: 7 + Math.random() * 7,
  }));
}
resize();
addEventListener('resize', resize);
function rain() {
  if (!document.hidden) {
    ctx.clearRect(0, 0, canvas.width, canvas.height);
    ctx.strokeStyle = 'rgba(200,210,255,.22)';
    ctx.lineWidth = 1;
    ctx.beginPath();
    for (const d of drops) {
      ctx.moveTo(d.x, d.y); ctx.lineTo(d.x - 2, d.y + d.l);
      d.y += d.v; d.x -= 0.6;
      if (d.y > canvas.height) { d.y = -d.l; d.x = Math.random() * canvas.width; }
    }
    ctx.stroke();
  }
  requestAnimationFrame(rain);
}
requestAnimationFrame(rain);
