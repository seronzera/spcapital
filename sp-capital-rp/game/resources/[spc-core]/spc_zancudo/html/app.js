// Áudio do interrogatório (tela preta): sons sintetizados em tools/torture-audio. Sem legendas além de "(tortura)".
const loops = {};
const $ = (id) => document.getElementById(id);

function play(name, vol = 1, rate = 1) {
  const a = new Audio(`sounds/${name}.ogg`);
  a.volume = Math.max(0, Math.min(1, vol));
  a.playbackRate = rate;
  a.play().catch(() => {});
}

function loop(name, vol = 0.5) {
  if (loops[name]) { loops[name].volume = vol; return; }
  const a = new Audio(`sounds/${name}.ogg`);
  a.loop = true;
  a.volume = Math.max(0, Math.min(1, vol));
  a.play().catch(() => {});
  loops[name] = a;
}

function stop(name) {
  const a = loops[name];
  if (!a) return;
  a.pause();
  delete loops[name];
}

function stopAll() { Object.keys(loops).forEach(stop); }

let feedbackTimer;
window.addEventListener('message', ({ data: m }) => {
  switch (m?.t) {
    case 'play': return play(m.s, m.v, m.r);
    case 'loop': return loop(m.s, m.v);
    case 'stop': return stop(m.s);
    case 'stopAll': return stopAll();
    case 'caption': return $('caption').classList.toggle('on', !!m.on);
    case 'ransom':
      $('ransom').textContent = m.text || '';
      return $('ransom').classList.toggle('on', !!m.on);
    case 'feedback':
      $('feedback').textContent = m.text || '';
      $('feedback').classList.add('on');
      clearTimeout(feedbackTimer);
      feedbackTimer = setTimeout(() => $('feedback').classList.remove('on'), 4000);
      return;
  }
});

// Mensagens do Lua enviadas antes de a página carregar se perdem: avisamos "pronta" até o cliente responder.
(function ready() {
  fetch(`https://${GetParentResourceName()}/ready`, { method: 'POST', body: '{}' })
    .then((r) => r.json()).then((ok) => { if (!ok) setTimeout(ready, 1000); })
    .catch(() => setTimeout(ready, 1000));
})();
