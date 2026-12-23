"""Tecla de verdade na janela do jogo (para o que não dá para simular por dentro).
Uso: python teclado.py "DOWN*3,RIGHT,ENTER" [--forcar]
Só aperta se ninguém mexeu no teclado/mouse nos últimos 20 s, e só com o jogo na frente. Spec: specs/teste-automatico.md §4
"""
import ctypes, ctypes.wintypes as W, importlib.util, pathlib, sys, time
u32, k32 = ctypes.windll.user32, ctypes.windll.kernel32
SCAN = {'UP': 0xE048, 'DOWN': 0xE050, 'LEFT': 0xE04B, 'RIGHT': 0xE04D, 'ENTER': 0x1C, 'ESC': 0x01, 'TAB': 0x0F, 'BACK': 0x0E, 'SPACE': 0x39,
        'ALT': 0x38, 'CTRL': 0x1D, 'SHIFT': 0x2A, 'CAPS': 0x3A,
        **{c: s for c, s in zip('QWERTYUIOP', range(0x10, 0x1A))}, **{c: s for c, s in zip('ASDFGHJKL', range(0x1E, 0x27))},
        **{c: s for c, s in zip('ZXCVBNM', range(0x2C, 0x33))}, **{f'F{i}': 0x3A + i for i in range(1, 11)}, **{str(i): 1 + i for i in range(1, 10)}}


class KI(ctypes.Structure):
    _fields_ = [('wVk', W.WORD), ('wScan', W.WORD), ('dwFlags', W.DWORD), ('time', W.DWORD), ('extra', ctypes.c_size_t)]


class INP(ctypes.Structure):
    class U(ctypes.Union):
        _fields_ = [('ki', KI), ('pad', ctypes.c_byte * 32)]
    _fields_ = [('type', W.DWORD), ('u', U)]


def enviar(scan, solta):
    i = INP(1); i.u.ki = KI(0, scan & 0xFF, 0x8 | (0x1 if scan > 0xFF else 0) | (0x2 if solta else 0), 0, 0)
    u32.SendInput(1, ctypes.byref(i), ctypes.sizeof(INP))


def parado():
    class L(ctypes.Structure): _fields_ = [('cb', W.UINT), ('t', W.DWORD)]
    l = L(8); u32.GetLastInputInfo(ctypes.byref(l)); return (k32.GetTickCount() - l.t) / 1000


spec = importlib.util.spec_from_file_location('janela', pathlib.Path(__file__).parents[1] / 'devcam_janela.py')
j = importlib.util.module_from_spec(spec); spec.loader.exec_module(j)
if '--forcar' not in sys.argv and parado() < 20: sys.exit(f'PC em uso (parado há {parado():.0f}s): não apertei nada')
win = j.find_window()
if not win: sys.exit('janela do jogo não encontrada')
h = win[1]; antes = u32.GetForegroundWindow()
eu, dono = k32.GetCurrentThreadId(), u32.GetWindowThreadProcessId(antes, None)
u32.AttachThreadInput(eu, dono, True); u32.SetForegroundWindow(h); u32.AttachThreadInput(eu, dono, False); time.sleep(0.5)
for parte in sys.argv[1].split(','):
    nome, _, vezes = parte.strip().upper().partition('*')
    for _ in range(int(vezes or 1)):
        if u32.GetForegroundWindow() != h: sys.exit('o jogo saiu da frente: parei')
        enviar(SCAN[nome], False); time.sleep(0.06); enviar(SCAN[nome], True); time.sleep(0.12)
print('ok')
