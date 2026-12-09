#!/usr/bin/env python3
"""Act I — sample system resources every INTERVAL s for DURATION s into CSV.
usage: act1-monitor.py <out.csv> [duration=900] [interval=5]"""
import glob, os, subprocess, sys, time

out, dur, step = sys.argv[1], int(sys.argv[2]) if len(sys.argv) > 2 else 900, int(sys.argv[3]) if len(sys.argv) > 3 else 5
CLK = os.sysconf("SC_CLK_TCK")

def cpu_times():
    t = {}
    for line in open("/proc/stat"):
        if line.startswith("cpu"):
            f = line.split(); v = list(map(int, f[1:9]))
            t[f[0]] = (sum(v), v[3] + v[4])          # total, idle+iowait
    return t

def kodi_pid():
    r = subprocess.run(["pgrep", "-x", "kodi.bin"], capture_output=True, text=True).stdout.split()
    return r[0] if r else None

def proc_jiffies(pid):
    try:
        f = open(f"/proc/{pid}/stat").read().rsplit(")", 1)[1].split()
        return int(f[11]) + int(f[12])
    except Exception: return 0

def proc_rss_mb(pid):
    try:
        for l in open(f"/proc/{pid}/status"):
            if l.startswith("VmRSS"): return int(l.split()[1]) / 1024
    except Exception: pass
    return 0

def meminfo():
    m = {l.split(":")[0]: int(l.split()[1]) for l in open("/proc/meminfo")}
    return (m["MemTotal"] - m["MemAvailable"]) / 1024, m["MemAvailable"] / 1024

def temps():
    for d in glob.glob("/sys/class/hwmon/hwmon*"):
        if open(f"{d}/name").read().strip() == "coretemp":
            return int(open(f"{d}/temp1_input").read()) / 1000
    return 0

def freq_mhz():
    fs = [int(open(p).read()) for p in glob.glob("/sys/devices/system/cpu/cpu*/cpufreq/scaling_cur_freq")]
    return sum(fs) / len(fs) / 1000, max(fs) / 1000

def net_rx(): return int(open("/sys/class/net/enp1s0/statistics/rx_bytes").read())

with open(out, "w") as f:
    f.write("t,cpu_total,cpu0,cpu1,cpu2,cpu3,kodi_cpu,kodi_rss_mb,mem_used_mb,mem_avail_mb,temp_c,freq_avg_mhz,freq_max_mhz,net_mbps,load1\n")
    c0, n0, pid = cpu_times(), net_rx(), kodi_pid(); k0 = proc_jiffies(pid) if pid else 0; t0 = time.time(); start = t0
    while time.time() - start < dur:
        time.sleep(step)
        c1, n1, t1 = cpu_times(), net_rx(), time.time()
        p = kodi_pid(); k1 = proc_jiffies(p) if p else 0
        pct = {k: 100 * (1 - (c1[k][1] - c0[k][1]) / max(1, c1[k][0] - c0[k][0])) for k in c1}
        kodi_cpu = 100 * (k1 - k0) / CLK / (t1 - t0) if p and p == pid else 0   # % of one core
        used, avail = meminfo(); fa, fm = freq_mhz()
        f.write(f"{int(t1-start)},{pct['cpu']:.1f},{pct['cpu0']:.1f},{pct['cpu1']:.1f},{pct['cpu2']:.1f},{pct['cpu3']:.1f},"
                f"{kodi_cpu:.1f},{proc_rss_mb(p):.0f},{used:.0f},{avail:.0f},{temps():.0f},{fa:.0f},{fm:.0f},"
                f"{(n1-n0)*8/1e6/(t1-t0):.1f},{os.getloadavg()[0]:.2f}\n"); f.flush()
        c0, n0, k0, t0, pid = c1, n1, k1, t1, p
