#!/usr/bin/env python3
"""Memory of the web process while test/scroll.html scrolls through pictures.
Usage: test/scroll.py NAME=QUERY[;VAR:VALUE] ...
For example: test/scroll.py pictures= none=images=0 'low=;PAC_LIMIT:600'
Needs the pictures in build/images (0.jpg ... 299.jpg) and install/STAGE."""
import os, shlex, shutil, subprocess, sys, threading, time
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from record import graphics, measure, processes

root = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
stage = os.environ.get('STAGE', '4-games')
prefix = f'{root}/install/{stage}'
PHASES = ['down', 'idle-bottom', 'up', 'idle-top']

env = dict(os.environ, LD_LIBRARY_PATH=f'{prefix}/lib', PKG_CONFIG_PATH=f'{prefix}/lib/pkgconfig')
if os.path.exists('/dev/nvidiactl'):
    env['__EGL_VENDOR_LIBRARY_FILENAMES'] = '/usr/share/glvnd/egl_vendor.d/10_nvidia.json'
flags = subprocess.check_output(['pkg-config', '--cflags', '--libs', 'wpe-webkit-2.0', 'wpe-platform-headless-2.0'], env=env, text=True)
subprocess.run(['clang', '-o', f'{root}/build/{stage}-scroll', f'{root}/test/scroll.c'] + shlex.split(flags), check=True)
shutil.copy(f'{root}/test/scroll.html', f'{root}/build/images/')
server = subprocess.Popen([sys.executable, '-I', '-m', 'http.server', '8766', '--bind', '127.0.0.1', '--directory', f'{root}/build/images'],
                          stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)

def web_process(parent):
    table, family = processes(), {parent}
    for _ in range(6):
        family |= {p for p, (up, _) in table.items() if up in family}
    found = []
    for p in family:
        if table.get(p, (0, ''))[1] != 'WPEWebProcess': continue
        try: kb, _ = measure(p)
        except OSError: continue
        found.append((sum(kb.values()), kb.get('webkit_heap', 0), p))
    return max(found, default=None)

try:
    time.sleep(1)
    for spec in sys.argv[1:]:
        name, _, rest = spec.partition('=')
        query, _, extra = rest.partition(';')
        variables = dict(v.split(':', 1) for v in extra.split(',') if v)
        p = subprocess.Popen([f'{root}/build/{stage}-scroll', f'http://127.0.0.1:8766/scroll.html?{query}'],
                             env=dict(env, **variables), stdout=subprocess.PIPE, stderr=subprocess.DEVNULL, text=True)
        phase = ['loading']
        def follow():
            for line in p.stdout:
                phase[0] = line.split()[0]
                if ' ' in line.strip(): print(f'  ({line.strip()})', flush=True)
        reader = threading.Thread(target=follow, daemon=True)
        reader.start()
        print(name, flush=True)
        samples = []
        while p.poll() is None:
            found = web_process(p.pid)
            if found: samples.append((phase[0], found[0], found[1], graphics().get(found[2], 0)))
            time.sleep(1)
        print(f'  {"phase":12} {"total peak":>10} {"total end":>10} {"heap end":>9} {"graphics end":>13}')
        for wanted in ['loading'] + PHASES:
            part = [s for s in samples if s[0] == wanted]
            if part:
                print(f'  {wanted:12} {max(s[1] for s in part):10.0f} {part[-1][1]:10.0f} {part[-1][2]:9.0f} {part[-1][3]:13}', flush=True)
finally:
    server.terminate()
