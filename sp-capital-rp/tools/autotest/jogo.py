"""Controle do servidor de teste: executa Lua no cliente/servidor e tira foto da janela do jogo.

Uso:  python jogo.py cliente "return GetEntityCoords(PlayerPedId())"
      python jogo.py servidor @roteiro.lua
      python jogo.py foto nome
Spec: docs/sp-capital-rp/specs/teste-automatico.md
"""
import importlib.util, json, os, pathlib, sys, time, uuid

FILA = pathlib.Path(os.environ.get('SPC_FILA', r'C:\SPCapital\server\data-teste\resources\[spc-dev]\spc_autotest\fila'))


def executar(lado, codigo, prazo=60):
    ident = uuid.uuid4().hex[:12]
    tmp = FILA / 'pedido.tmp'
    tmp.write_text(json.dumps({'id': ident, 'lado': lado, 'codigo': codigo}), encoding='utf-8')
    fim = time.time() + prazo
    while True:                                  # o servidor pode estar lendo o arquivo neste instante
        try: os.replace(tmp, FILA / 'pedido.json'); break
        except PermissionError:
            if time.time() > fim: raise
            time.sleep(0.02)
    while time.time() < fim:
        try:
            r = json.loads((FILA / 'resposta.json').read_text(encoding='utf-8'))
            if r.get('id') == ident: return r['ok'], r.get('valor')
        except (OSError, ValueError): pass
        time.sleep(0.05)
    return False, 'prazo_esgotado'


def foto(nome):
    spec = importlib.util.spec_from_file_location('janela', pathlib.Path(__file__).parents[1] / 'devcam_janela.py')
    j = importlib.util.module_from_spec(spec); spec.loader.exec_module(j)
    win = j.find_window()
    img = win and j.grab(win[1])
    if not img: return None
    if img.width > 1600: img = img.resize((1600, round(img.height * 1600 / img.width)))
    destino = FILA / f'{nome}.jpg'; img.save(destino, quality=85)
    return str(destino)


if __name__ == '__main__':
    sys.stdout.reconfigure(encoding='utf-8')
    acao, arg = sys.argv[1], sys.argv[2]
    if acao == 'foto':
        r = foto(arg); print(r or 'janela do jogo não encontrada'); sys.exit(0 if r else 1)
    codigo = pathlib.Path(arg[1:]).read_text(encoding='utf-8') if arg.startswith('@') else arg
    ok, v = executar(acao, codigo, float(sys.argv[3]) if len(sys.argv) > 3 else 60)
    print('OK' if ok else 'ERRO', json.dumps(v, ensure_ascii=False)); sys.exit(0 if ok else 1)
