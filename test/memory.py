#!/usr/bin/env python3
"""Web-process memory for each page under each setting.
Usage: test/memory.py [--runs N] [--wait SECONDS] NAME=VAR:VALUE,VAR:VALUE ... -- URL ...
Needs test/smoke.sh to have been run once for the stage (STAGE, default 4-games)."""
import os, re, statistics, subprocess, sys, tempfile, time

root = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
stage = os.environ.get('STAGE', '4-games')
args, runs, wait = sys.argv[1:], 3, 15
while args[0].startswith('--') and args[0] != '--':
    if args[0] == '--runs': runs = int(args[1])
    else: wait = int(args[1])
    args = args[2:]
split = args.index('--')
settings = []
for spec in args[:split]:
    name, _, pairs = spec.partition('=')
    settings.append((name, dict(p.split(':', 1) for p in pairs.split(',') if p)))

def tree(pid):
    found = {pid}
    for _ in range(6):
        for d in filter(str.isdigit, os.listdir('/proc')):
            try: parent = int(open(f'/proc/{d}/stat').read().rsplit(')', 1)[1].split()[1])
            except OSError: continue
            if parent in found: found.add(int(d))
    return found

def sample(pid):
    pss = private = 0
    for p in tree(pid):
        try:
            if open(f'/proc/{p}/comm').read().strip() != 'WPEWebProcess': continue
            r = dict(re.findall(r'^(\w+):\s+(\d+) kB', open(f'/proc/{p}/smaps_rollup').read(), re.M))
        except OSError: continue
        pss += int(r['Pss']) + int(r.get('SwapPss', 0))
        private += int(r['Private_Clean']) + int(r['Private_Dirty']) + int(r.get('SwapPss', 0))
    return pss / 1024, private / 1024

base = dict(os.environ, LD_LIBRARY_PATH=f'{root}/install/{stage}/lib', PAC_WAIT=str(wait + 3),
            WEBKIT_GST_DISABLE_GL_SINK='1')
nvidia = '/usr/share/glvnd/egl_vendor.d/10_nvidia.json'
if os.path.exists('/dev/nvidiactl'): base['__EGL_VENDOR_LIBRARY_FILENAMES'] = nvidia
shot = os.path.join(tempfile.mkdtemp(), 'shot.png')
for url in args[split + 1:]:
    results = {name: [] for name, _ in settings}
    for _ in range(runs):  # alternate settings so that drift hits all of them
        for name, extra in settings:
            p = subprocess.Popen([f'{root}/build/{stage}-smoke', url, shot], env=dict(base, **extra),
                                 stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
            time.sleep(wait)
            results[name].append(sample(p.pid))
            p.wait()
    print(url.rsplit('/', 1)[-1])
    for name, _ in settings:
        pss = [r[0] for r in results[name]]
        print(f'  {name:14} PSS {statistics.median(pss):5.0f} MB ({min(pss):.0f}-{max(pss):.0f})'
              f'  private {statistics.median(r[1] for r in results[name]):5.0f} MB', flush=True)
