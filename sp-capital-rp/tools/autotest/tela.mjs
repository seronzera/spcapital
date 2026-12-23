// Lê e usa as telas (NUI) do jogo pela porta de depuração do FiveM (127.0.0.1:13172, só neste PC).
// Uso: node tela.mjs lista | node tela.mjs js <recurso> "<código>" | node tela.mjs clicar <recurso> "<seletor ou texto=...>"
//      node tela.mjs escrever <recurso> "<seletor>" "<texto>" | node tela.mjs tecla <Tecla>
// Spec: docs/sp-capital-rp/specs/teste-automatico.md
const PORTA = 'http://127.0.0.1:13172';
const [acao, recurso, ...resto] = process.argv.slice(2);

async function abrir(alvo) {
  const ws = new WebSocket(alvo.webSocketDebuggerUrl);
  await new Promise((ok, erro) => { ws.onopen = ok; ws.onerror = () => erro(new Error('sem conexão com a tela')); });
  let n = 0; const espera = new Map(), contextos = [];
  ws.onmessage = (e) => {
    const m = JSON.parse(e.data);
    if (m.method === 'Runtime.executionContextCreated') contextos.push(m.params.context);
    if (m.id && espera.has(m.id)) { espera.get(m.id)(m); espera.delete(m.id); }
  };
  const cmd = (method, params = {}) => new Promise((ok, erro) => {
    const id = ++n; const t = setTimeout(() => erro(new Error(`${method}: sem resposta`)), 8000);
    espera.set(id, (m) => { clearTimeout(t); m.error ? erro(new Error(m.error.message)) : ok(m.result); });
    ws.send(JSON.stringify({ id, method, params }));
  });
  await cmd('Runtime.enable');
  const quadros = [];                               // cada recurso com tela é um iframe
  const andar = (t) => { quadros.push(t.frame); (t.childFrames ?? []).forEach(andar); };
  andar((await cmd('Page.getFrameTree')).frameTree);
  for (const c of contextos) c.quadro = quadros.find((q) => q.id === c.auxData?.frameId);
  return { cmd, contextos, fechar: () => ws.close() };
}

const alvos = await (await fetch(`${PORTA}/json`)).json();
const paginas = alvos.filter((a) => a.webSocketDebuggerUrl);
if (acao === 'lista') {
  for (const p of paginas) {
    console.log(`[${p.type}] ${p.title} ${p.url}`);
    const s = await abrir(p); await new Promise((r) => setTimeout(r, 150));
    for (const c of s.contextos) console.log('   ', c.quadro?.name, c.quadro?.url);
    s.fechar();
  }
  process.exit(0);
}

async function noRecurso(nome, fn) {
  for (const p of paginas) {
    const s = await abrir(p); await new Promise((r) => setTimeout(r, 100));
    const c = s.contextos.find((x) => x.auxData?.isDefault !== false && (x.quadro?.name === nome || new RegExp(`(cfx-nui-|//)${nome}/`).test(x.quadro?.url ?? '')));
    if (c) {
      const js = async (code) => {
        const r = await s.cmd('Runtime.evaluate', { expression: code, contextId: c?.id, awaitPromise: true, returnByValue: true, userGesture: true });
        if (r.exceptionDetails) throw new Error(r.exceptionDetails.exception?.description ?? r.exceptionDetails.text);
        return r.result.value;
      };
      const v = await fn(js, s.cmd); s.fechar(); return v;
    }
    s.fechar();
  }
  throw new Error(`tela do recurso ${nome} não encontrada`);
}

const achar = (alvo) => alvo.startsWith('texto=')
  ? `[...document.querySelectorAll('button,a,li,label,[role=button],[onclick],div,span')].filter(e=>e.offsetParent!==null&&e.innerText?.trim().toLowerCase().includes(${JSON.stringify(alvo.slice(6).toLowerCase())})).sort((a,b)=>a.innerText.length-b.innerText.length)[0]`
  : `document.querySelector(${JSON.stringify(alvo)})`;

try {
  let r;
  if (acao === 'js') r = await noRecurso(recurso, (js) => js(resto[0]));
  else if (acao === 'clicar') r = await noRecurso(recurso, (js) => js(`(()=>{const e=${achar(resto[0])}; if(!e) throw new Error('não achei: '+${JSON.stringify(resto[0])});
    const b=e.getBoundingClientRect(), o={bubbles:true,cancelable:true,view:window,button:0,clientX:b.x+b.width/2,clientY:b.y+b.height/2};
    if(e.disabled) throw new Error('botão desativado');
    for(const t of ['pointerdown','mousedown','pointerup','mouseup','click']) e.dispatchEvent(new (t[0]==='p'?PointerEvent:MouseEvent)(t,o)); return (e.innerText||e.tagName).slice(0,80)})()`));
  else if (acao === 'escrever') r = await noRecurso(recurso, (js) => js(`(()=>{const e=document.querySelector(${JSON.stringify(resto[0])}); if(!e) throw new Error('campo não encontrado');
    const p=e.tagName==='SELECT'?HTMLSelectElement:e.tagName==='TEXTAREA'?HTMLTextAreaElement:HTMLInputElement;
    Object.getOwnPropertyDescriptor(p.prototype,'value').set.call(e,${JSON.stringify(resto[1] ?? '')});
    e.dispatchEvent(new Event('input',{bubbles:true})); e.dispatchEvent(new Event('change',{bubbles:true})); return e.value})()`));
  else if (acao === 'tecla') {
    const s = await abrir(paginas[0]);
    for (const type of ['keyDown', 'keyUp']) await s.cmd('Input.dispatchKeyEvent', { type, key: recurso, code: recurso, windowsVirtualKeyCode: { Escape: 27, Enter: 13, Tab: 9 }[recurso] ?? 0 });
    s.fechar(); r = 'ok';
  } else throw new Error('ação desconhecida');
  console.log(typeof r === 'string' ? r : JSON.stringify(r, null, 1)); process.exit(0);
} catch (e) { console.error('ERRO', e.message); process.exit(1); }
