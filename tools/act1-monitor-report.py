#!/usr/bin/env python3
"""Act I — summarize a monitor run: act1-monitor-report.py <dir> [from_s] [to_s]"""
import csv, json, re, statistics as st, sys
d = sys.argv[1]; lo = int(sys.argv[2]) if len(sys.argv) > 2 else 0; hi = int(sys.argv[3]) if len(sys.argv) > 3 else 10**9

rows = [r for r in csv.DictReader(open(f"{d}/system.csv")) if lo <= int(r["t"]) <= hi]
def s(col, fmt="{:.0f}"):
    v = [float(r[col]) for r in rows]
    return f"avg {fmt.format(st.mean(v))}  max {fmt.format(max(v))}" if v else "n/a"
print(f"samples: {len(rows)}  window: {rows[0]['t'] if rows else '-'}–{rows[-1]['t'] if rows else '-'} s")
print(f"CPU total %        {s('cpu_total', '{:.1f}')}")
for c in range(4): print(f"  core {c} %         {s(f'cpu{c}', '{:.1f}')}")
print(f"Kodi CPU (% 1 core) {s('kodi_cpu', '{:.1f}')}")
print(f"Kodi RSS MB        {s('kodi_rss_mb')}")
print(f"RAM used MB        {s('mem_used_mb')}   (available min {min(float(r['mem_avail_mb']) for r in rows):.0f} MB)")
print(f"CPU temp °C        {s('temp_c')}")
print(f"CPU freq MHz       {s('freq_avg_mhz')}  (peak core {max(float(r['freq_max_mhz']) for r in rows):.0f})")
print(f"Network Mbit/s     {s('net_mbps', '{:.1f}')}")
print(f"load avg (1m)      {s('load1', '{:.2f}')}")

# intel_gpu_top -J output: a stream/array of JSON objects
txt = open(f"{d}/gpu.json").read()
objs = []
for m in re.finditer(r"\{", txt):
    pass
dec = json.JSONDecoder(); i = 0
while i < len(txt):
    j = txt.find("{", i)
    if j < 0: break
    try:
        o, end = dec.raw_decode(txt, j); objs.append(o); i = end
    except json.JSONDecodeError:
        break
t0 = 0; sel = []
for n, o in enumerate(objs):
    t = n * 5
    if lo <= t <= hi: sel.append(o)
if sel:
    def g(path):
        v = []
        for o in sel:
            x = o
            try:
                for k in path: x = x[k]
                v.append(float(x))
            except (KeyError, TypeError): pass
        return f"avg {st.mean(v):.1f}  max {max(v):.1f}" if v else "n/a"
    print(f"GPU samples: {len(sel)}")
    print(f"GPU freq MHz       {g(['frequency','actual'])}")
    for eng in sel[0].get("engines", {}):
        print(f"  {eng:<20} busy % {g(['engines', eng, 'busy'])}")
    print(f"GPU power W        {g(['power','GPU'])}")
    print(f"Package power W    {g(['power','Package'])}")
    print(f"RC6 (GPU idle) %   {g(['rc6','value'])}")
