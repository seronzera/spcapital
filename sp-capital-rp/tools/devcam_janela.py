"""Foto da janela do FiveM pelo Windows (funciona com DLSS ligado e com a janela atrás de outras).

Par do recurso spc_devcam no modo "janela": o jogo escreve em shots/agora.txt o nome do ponto que está na tela;
este script tira a foto da janela do jogo (PrintWindow com PW_RENDERFULLCONTENT) e salva shots/<ponto>.jpg.
Uso: python tools/devcam_janela.py <pasta_shots> [timeout_s]
Só Python + Pillow (sem instalar nada). Só lê a janela do jogo; não clica nem digita nada.
"""
import ctypes, ctypes.wintypes as W, os, sys, time
from PIL import Image

u32, g32 = ctypes.windll.user32, ctypes.windll.gdi32
try: ctypes.windll.shcore.SetProcessDpiAwareness(2)
except Exception: pass


def game_process(h):
    """Só janelas do próprio jogo: o título de outros programas (até desta conversa) pode conter "FiveM"."""
    pid = W.DWORD(); u32.GetWindowThreadProcessId(h, ctypes.byref(pid))
    k = ctypes.windll.kernel32.OpenProcess(0x1000, False, pid.value)
    if not k: return False
    buf = ctypes.create_unicode_buffer(520); n = W.DWORD(520)
    ok = ctypes.windll.kernel32.QueryFullProcessImageNameW(k, 0, buf, ctypes.byref(n)); ctypes.windll.kernel32.CloseHandle(k)
    nome = buf.value.lower().rsplit('\\', 1)[-1] if ok else ''
    return nome.startswith('fivem') or nome.startswith('gta5')


def find_window():
    found = []
    @ctypes.WINFUNCTYPE(ctypes.c_bool, W.HWND, W.LPARAM)
    def cb(h, _):
        n = u32.GetWindowTextLengthW(h)
        if n and u32.IsWindowVisible(h):
            b = ctypes.create_unicode_buffer(n + 1); u32.GetWindowTextW(h, b, n + 1)
            t = b.value
            if ('FiveM' in t or 'Grand Theft Auto' in t) and game_process(h):
                r = W.RECT(); u32.GetClientRect(h, ctypes.byref(r))
                found.append(('Grand Theft Auto' in t, r.right * r.bottom, h, t))
        return True
    u32.EnumWindows(cb, 0)
    found.sort(reverse=True)
    return found[0][1:] if found else None


def grab(h):
    r = W.RECT(); u32.GetClientRect(h, ctypes.byref(r)); w, hh = r.right, r.bottom
    if w < 100 or hh < 100: return None
    wdc = u32.GetDC(h); mdc = g32.CreateCompatibleDC(wdc); bmp = g32.CreateCompatibleBitmap(wdc, w, hh)
    g32.SelectObject(mdc, bmp)
    ok = u32.PrintWindow(h, mdc, 3)          # 1 = só a área cliente, 2 = PW_RENDERFULLCONTENT (DirectX)
    class BIH(ctypes.Structure):
        _fields_ = [('biSize', W.DWORD), ('biWidth', W.LONG), ('biHeight', W.LONG), ('biPlanes', W.WORD),
                    ('biBitCount', W.WORD), ('biCompression', W.DWORD), ('biSizeImage', W.DWORD),
                    ('biXPelsPerMeter', W.LONG), ('biYPelsPerMeter', W.LONG), ('biClrUsed', W.DWORD), ('biClrImportant', W.DWORD)]
    bi = BIH(ctypes.sizeof(BIH), w, -hh, 1, 32, 0, 0, 0, 0, 0, 0)
    buf = ctypes.create_string_buffer(w * hh * 4)
    g32.GetDIBits(mdc, bmp, 0, hh, buf, ctypes.byref(bi), 0)
    g32.DeleteObject(bmp); g32.DeleteDC(mdc); u32.ReleaseDC(h, wdc)
    if not ok: return None
    return Image.frombuffer('RGBA', (w, hh), buf, 'raw', 'BGRA', 0, 1).convert('RGB')


def main():
    SHOTS = sys.argv[1] if len(sys.argv) > 1 else '.'
    TIMEOUT = float(sys.argv[2]) if len(sys.argv) > 2 else 600
    agora = os.path.join(SHOTS, 'agora.txt')
    last, t_end, n = None, time.time() + TIMEOUT, 0
    win = find_window()
    print('JANELA', win[2] if win else 'não achei a janela do FiveM', flush=True)
    while time.time() < t_end:
        try: name = open(agora, encoding='utf-8').read().strip()
        except OSError: name = ''
        if name == 'fim' and last is not None: break
        if name and name != last and name != 'fim':
            last = name
            time.sleep(0.6)
            win = find_window() or win
            img = grab(win[1]) if win else None
            if img is None: print('FALHOU', name, flush=True); continue
            ex = img.getextrema(); dark = max(e[1] for e in ex) < 12
            if img.width > 1600: img = img.resize((1600, round(img.height * 1600 / img.width)), Image.LANCZOS)
            img.save(os.path.join(SHOTS, name + '.jpg'), quality=88); n += 1
            print('FOTO', name, img.size, 'PRETA' if dark else 'ok', flush=True)
        time.sleep(0.1)
    print('FIM', n, flush=True)


if __name__ == '__main__':
    main()
