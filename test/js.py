#!/usr/bin/env python3
"""Web-process memory and live JavaScript heap for a page under each setting.
Usage: test/js.py [--runs N] [--wait SECONDS] URL NAME=VAR:VALUE,... ...
Run test/scroll.py once first, which builds the headless browser it uses."""
import os, re, statistics, subprocess, sys, tempfile, time
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from record import measure, processes

root = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
stage = os.environ.get('STAGE', '4-games')
args, runs, wait = sys.argv[1:], 3, 45
while args[0].startswith('--'):
    if args[0] == '--runs': runs = int(args[1])
    else: wait = int(args[1])
    args = args[2:]
url, settings = args[0], []
for spec in args[1:]:
    name, _, pairs = spec.partition('=')
    settings.append((name, dict(p.split(':', 1) for p in pairs.split(',') if p)))

base = dict(os.environ, LD_LIBRARY_PATH=f'{root}/install/{stage}/lib', JSC_logGC='1',
            WEBKIT_GST_DISABLE_GL_SINK='1')
if os.path.exists('/dev/nvidiactl'):
    base['__EGL_VENDOR_LIBRARY_FILENAMES'] = '/usr/share/glvnd/egl_vendor.d/10_nvidia.json'

def largest_web_process(parent):
    table, family = processes(), {parent}
    for _ in range(6):
        family |= {p for p, (up, _) in table.items() if up in family}
    found = []
    for p in family:
        if table.get(p, (0, ''))[1] != 'WPEWebProcess': continue
        try: found.append(measure(p)[0])
        except OSError: pass
    return max(found, key=lambda kb: sum(kb.values()), default={})

def run(extra):
    with tempfile.TemporaryFile('w+', errors='replace') as log:
        p = subprocess.Popen([f'{root}/build/{stage}-scroll', url], env=dict(base, **extra),
                             stdout=subprocess.DEVNULL, stderr=log)
        time.sleep(wait)
        samples = []
        for _ in range(5):
            samples.append(largest_web_process(p.pid))
            time.sleep(1)
        p.kill()
        p.wait()
        time.sleep(1)
        log.seek(0)
        # Each JavaScript heap (page, workers) has its own address; keep its latest size.
        text = log.read()
        heaps = dict(re.findall(r'\[GC<(0x[0-9a-f]+)>: .*=> (\d+)kb, p=', text))
        pauses = [float(x) for x in re.findall(r'=> \d+kb, p=([\d.]+)ms', text)]
    middle = lambda f: statistics.median(f(s) for s in samples)
    return (middle(lambda s: sum(s.values())), middle(lambda s: s.get('webkit_heap', 0)),
            middle(lambda s: s.get('jit', 0)), sum(map(int, heaps.values())) / 1024, len(heaps), len(pauses), sum(pauses))

results = {name: [] for name, _ in settings}
for i in range(runs):  # alternate settings so that drift hits all of them
    for name, extra in settings:
        results[name].append(run(extra))
        print(f'run {i + 1} {name}: ' + ' '.join(f'{v:.0f}' for v in results[name][-1]), flush=True)
print(f'\n{"setting":14} {"total":>6} {"range":>10} {"heap":>6} {"jit":>5} {"JS live":>8} {"GCs":>5} {"pause ms":>9}')
for name, _ in settings:
    r = results[name]
    total = [x[0] for x in r]
    m = lambda i: statistics.median(x[i] for x in r)
    print(f'{name:14} {m(0):6.0f} {f"{min(total):.0f}-{max(total):.0f}":>10} {m(1):6.0f} {m(2):5.0f} {m(3):8.0f} {m(5):5.0f} {m(6):9.0f}')
