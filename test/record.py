#!/usr/bin/env python3
"""Records the memory of a running pacweb while you browse.
Usage: test/record.py [LABEL]
Waits for pacweb, samples every 2 s until it is closed, then prints a summary.
Samples are saved in results/LABEL-TIME.csv. Values are PSS plus swapped, in MB."""
import collections, csv, os, re, subprocess, sys, time

root = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
KINDS = ['webkit_heap', 'jit', 'engine', 'nvidia', 'shared_buffers', 'libs_files', 'system_heap', 'other_anon']
HEADER = re.compile(r'^[0-9a-f]+-[0-9a-f]+ (\S+) \S+ \S+ \d+\s*(.*)$')

def processes():
    found = {}
    for d in filter(str.isdigit, os.listdir('/proc')):
        try:
            comm = open(f'/proc/{d}/comm').read().strip()
            parent = int(open(f'/proc/{d}/stat').read().rsplit(')', 1)[1].split()[1])
        except OSError: continue
        found[int(d)] = (parent, comm)
    return found

def kind(perms, name):
    anonymous = not name or name.startswith('[anon')
    if 'WKFastMalloc' in name: return 'webkit_heap'
    if anonymous and 'x' in perms: return 'jit'
    if 'libWPEWebKit' in name: return 'engine'
    if 'nvidia' in name: return 'nvidia'
    if name.startswith(('/memfd:', '/dev/shm', '/dmabuf', 'anon_inode:dmabuf')): return 'shared_buffers'
    if name == '[heap]': return 'system_heap'
    return 'other_anon' if anonymous or name.startswith('[') else 'libs_files'

def measure(pid):
    kb, swapped, current = collections.Counter(), 0, None
    with open(f'/proc/{pid}/smaps') as f:
        for line in f:
            header = HEADER.match(line)
            if header: current = kind(*header.groups())
            elif line.startswith('Pss:'): kb[current] += int(line.split()[1])
            elif line.startswith('SwapPss:'):
                kb[current] += int(line.split()[1])
                swapped += int(line.split()[1])
    return {k: v / 1024 for k, v in kb.items()}, swapped / 1024

def graphics():
    try: out = subprocess.run(['nvidia-smi', 'pmon', '-s', 'm', '-c', '1'], capture_output=True, text=True, timeout=5).stdout
    except (OSError, subprocess.TimeoutExpired): return {}
    rows = (line.split() for line in out.splitlines() if not line.startswith('#'))
    return {int(r[1]): int(r[3]) for r in rows if len(r) > 3 and r[1].isdigit() and r[3].isdigit()}

class JavaScriptHeaps:
    """Live JavaScript memory in MB, read from a log written with JSC_logGC=1."""
    def __init__(self, path):
        self.log = open(path, errors='replace') if path else None
        self.heaps, self.rest = {}, ''

    def live(self):
        if not self.log: return None
        lines = (self.rest + self.log.read()).split('\n')
        self.rest = lines.pop()
        for line in lines:
            found = re.search(r'\[GC<(0x[0-9a-f]+)>: .*=> (\d+)kb, p=', line)
            if found: self.heaps[found[1]] = int(found[2])
        return sum(self.heaps.values()) / 1024

def main():
    label = sys.argv[1] if len(sys.argv) > 1 else 'browse'
    os.makedirs(f'{root}/results', exist_ok=True)
    path = f'{root}/results/{label}-{time.strftime("%Y%m%d-%H%M%S")}.csv'
    deadline = time.time() + 3600
    pacweb = None
    while not pacweb and time.time() < deadline:
        pacweb = next((p for p, (_, c) in processes().items() if c == 'pacweb'), None)
        if not pacweb: time.sleep(1)
    samples, start = [], time.time()
    heaps, javascript = JavaScriptHeaps(os.environ.get('PAC_GC_LOG')), []
    with open(path, 'w', newline='') as out:
        writer = csv.writer(out)
        writer.writerow(['seconds', 'pid', 'process', 'total', 'swapped', 'gpu'] + KINDS + ['js_live_all'])
        while time.time() < deadline:
            table = processes()
            if pacweb not in table: break
            family = {pacweb}
            for _ in range(6):
                family |= {p for p, (parent, _) in table.items() if parent in family}
            gpu, now, sample = graphics(), time.time() - start, {}
            live = heaps.live()
            if live is not None: javascript.append(live)
            for pid in sorted(family):
                try: kb, swapped = measure(pid)
                except OSError: continue
                row = (table[pid][1], sum(kb.values()), swapped, gpu.get(pid, 0), kb)
                sample[pid] = row
                writer.writerow([f'{now:.0f}', pid, row[0], f'{row[1]:.0f}', f'{swapped:.0f}', row[3]]
                                + [f'{kb.get(k, 0):.0f}' for k in KINDS] + ['' if live is None else f'{live:.0f}'])
            out.flush()
            samples.append((now, sample))
            time.sleep(2)
    summary(path, samples)
    if javascript:
        print(f'live JavaScript, all processes: first {javascript[0]:.0f}, peak {max(javascript):.0f}, last {javascript[-1]:.0f} MB')

def summary(path, samples):
    if not samples: return print('pacweb was not seen')
    total = [sum(row[1] for row in s.values()) for _, s in samples]
    peak = total.index(max(total))
    print(f'{path}\n{len(samples)} samples over {samples[-1][0]:.0f} s')
    print(f'all processes: first {total[0]:.0f}, peak {total[peak]:.0f} (at {samples[peak][0]:.0f} s), last {total[-1]:.0f} MB')
    print('at the peak:')
    for pid, (name, mb, swapped, gpu, _) in sorted(samples[peak][1].items(), key=lambda i: -i[1][1]):
        if mb >= 5: print(f'  {name:18} {pid:7} {mb:5.0f} MB (swapped {swapped:.0f}), graphics memory {gpu} MB')
    # The web process that grew largest is the one being scrolled.
    main_pid = max(((row[1], pid) for _, s in samples for pid, row in s.items() if row[0] == 'WPEWebProcess'),
                   default=(0, None))[1]
    series = [(t, s[main_pid]) for t, s in samples if main_pid in s]
    if not series: return
    high = max(series, key=lambda i: i[1][1])
    print(f'largest web process {main_pid}:  {"first":>6} {"peak":>6} {"last":>6}')
    for k in KINDS:
        print(f'  {k:28} {series[0][1][4].get(k, 0):6.0f} {high[1][4].get(k, 0):6.0f} {series[-1][1][4].get(k, 0):6.0f}')
    print(f'  {"total":28} {series[0][1][1]:6.0f} {high[1][1]:6.0f} {series[-1][1][1]:6.0f}')
    print(f'  {"graphics memory (not in total)":28} {series[0][1][3]:6.0f} {max(r[3] for _, r in series):6.0f} {series[-1][1][3]:6.0f}')

if __name__ == '__main__':
    main()
