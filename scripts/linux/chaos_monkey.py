#!/usr/bin/env python3
"""Chaos Monkey for Fuchka Express.

Breaks one thing on the shop server, then asks Zabbix (JSON-RPC API) when the
problem was detected and when it was resolved, and reports:

  MTTD = problem start (Zabbix)  - chaos injected      (time to detect)
  MTTR = problem resolved        - chaos injected      (time to recover)

Usage:  python3 chaos_monkey.py <stop-backend|cpu-stress|fill-disk>
Env:    ZBX_TOKEN (required, Zabbix API token), ZBX_URL, ZBX_HOST,
        HEAL_DELAY (seconds the "on-call engineer" needs to react after the alert)
Only the Python standard library is used.
"""
import json
import os
import subprocess
import sys
import time
import urllib.request

ZBX_URL = os.environ.get("ZBX_URL", "http://192.168.56.10:8090/api_jsonrpc.php")
ZBX_TOKEN = os.environ.get("ZBX_TOKEN", "")
ZBX_HOST = os.environ.get("ZBX_HOST", "jubayer-shop")
HEAL_DELAY = int(os.environ.get("HEAL_DELAY", "30"))
DETECT_TIMEOUT = int(os.environ.get("DETECT_TIMEOUT", "900"))
RESOLVE_TIMEOUT = int(os.environ.get("RESOLVE_TIMEOUT", "900"))
POLL = 5

BACKEND = "tea-adda-backend-1"
FILL_FILE = os.path.expanduser("~/chaos-fill.img")
FILL_TARGET = 0.88  # fill / to 88 % (trigger fires above 85 %)

# Which Zabbix trigger should catch each kind of chaos (substring of the problem name)
SCENARIOS = {
    "stop-backend": "Tea Adda backend DOWN",
    "cpu-stress": "High CPU utilization",
    "fill-disk": "Space is critically low",
}

stress_proc = None


def log(msg):
    print(f"[{time.strftime('%H:%M:%S')}] {msg}", flush=True)


def hhmmss(ts):
    return time.strftime("%H:%M:%S", time.localtime(int(ts)))


def api(method, params):
    body = json.dumps({"jsonrpc": "2.0", "method": method, "params": params, "id": 1}).encode()
    req = urllib.request.Request(
        ZBX_URL,
        data=body,
        headers={"Content-Type": "application/json-rpc", "Authorization": f"Bearer {ZBX_TOKEN}"},
    )
    with urllib.request.urlopen(req, timeout=10) as resp:
        result = json.load(resp)
    if "error" in result:
        raise RuntimeError(f"Zabbix API error: {result['error']}")
    return result["result"]


def problems(hostid, name, since=None):
    params = {
        "output": ["eventid", "name", "clock", "r_eventid", "r_clock"],
        "hostids": [hostid],
        "search": {"name": name},
        "recent": True,  # also return problems that were resolved a moment ago
        "sortfield": ["eventid"],
        "sortorder": "DESC",
    }
    if since is not None:
        params["time_from"] = since
    return api("problem.get", params)


# ---------------------------------------------------------------- chaos actions
def inject(kind):
    global stress_proc
    if kind == "stop-backend":
        subprocess.run(["docker", "stop", BACKEND], check=True)
    elif kind == "cpu-stress":
        # nice 19 keeps the VM usable; --timeout is a safety net if the pipeline dies
        stress_proc = subprocess.Popen(
            ["nice", "-n", "19", "stress-ng", "--cpu", "0", "--cpu-load", "95", "--timeout", "20m", "--quiet"]
        )
    elif kind == "fill-disk":
        st = os.statvfs("/")
        total = st.f_blocks * st.f_frsize
        used = total - st.f_bfree * st.f_frsize
        avail = st.f_bavail * st.f_frsize
        need = int(FILL_TARGET * total - used)
        if need <= 0:
            raise RuntimeError("Disk is already above the target, refusing to fill more")
        if need > avail - 512 * 1024**2:
            raise RuntimeError("Not enough free space to fill safely")
        log(f"Filling / with {need / 1024**3:.1f} GiB -> {FILL_FILE}")
        subprocess.run(["fallocate", "-l", str(need), FILL_FILE], check=True)
    subprocess.run(["df", "-h", "/"])


def heal(kind):
    global stress_proc
    if kind == "stop-backend":
        subprocess.run(["docker", "start", BACKEND], check=False)
    elif kind == "cpu-stress":
        if stress_proc and stress_proc.poll() is None:
            stress_proc.terminate()
            stress_proc.wait(timeout=30)
        subprocess.run(["pkill", "-f", "stress-ng"], check=False)
    elif kind == "fill-disk":
        if os.path.exists(FILL_FILE):
            os.remove(FILL_FILE)
    subprocess.run(["df", "-h", "/"])


# ---------------------------------------------------------------- main
def main():
    if len(sys.argv) != 2 or sys.argv[1] not in SCENARIOS:
        sys.exit(f"usage: {sys.argv[0]} <{'|'.join(SCENARIOS)}>")
    if not ZBX_TOKEN:
        sys.exit("ZBX_TOKEN is not set")
    kind = sys.argv[1]
    trigger = SCENARIOS[kind]

    hosts = api("host.get", {"output": ["hostid"], "filter": {"host": [ZBX_HOST]}})
    if not hosts:
        sys.exit(f"Host {ZBX_HOST} not found in Zabbix")
    hostid = hosts[0]["hostid"]

    open_now = [p for p in problems(hostid, trigger) if p["r_eventid"] == "0"]
    if open_now:
        sys.exit(f"'{trigger}' is ALREADY open in Zabbix - fix it first, chaos needs a healthy start")

    log(f"Scenario: {kind}  |  expected Zabbix trigger: '{trigger}'")
    t0 = int(time.time())
    detected = resolved = None
    healed_at = None
    try:
        log(">>> INJECTING CHAOS")
        inject(kind)

        log("Waiting for Zabbix to notice ...")
        while time.time() - t0 < DETECT_TIMEOUT:
            found = problems(hostid, trigger, since=t0)
            if found:
                detected = found[0]
                break
            time.sleep(POLL)
        if not detected:
            raise RuntimeError(f"Zabbix did NOT detect '{trigger}' within {DETECT_TIMEOUT}s")
        log(f"DETECTED by Zabbix at {hhmmss(detected['clock'])}: {detected['name']}")

        log(f"On-call engineer reacts in {HEAL_DELAY}s (Telegram alert is on the phone) ...")
        time.sleep(HEAL_DELAY)
    finally:
        log(">>> HEALING")
        heal(kind)
        healed_at = int(time.time())

    log("Waiting for Zabbix to mark the problem RESOLVED ...")
    while time.time() - healed_at < RESOLVE_TIMEOUT:
        for p in problems(hostid, trigger, since=t0):
            if p["eventid"] == detected["eventid"] and p["r_eventid"] != "0":
                resolved = p
        if resolved:
            break
        time.sleep(POLL)
    if not resolved:
        raise RuntimeError(f"Problem not resolved within {RESOLVE_TIMEOUT}s after healing")

    mttd = int(detected["clock"]) - t0
    mttr = int(resolved["r_clock"]) - t0
    report = f"""# Chaos Monkey report - {kind}

| Step | Time |
|---|---|
| Chaos injected | {hhmmss(t0)} |
| Zabbix problem started (detected) | {hhmmss(detected['clock'])} |
| Fix applied (heal) | {hhmmss(healed_at)} |
| Zabbix problem resolved | {hhmmss(resolved['r_clock'])} |

- Trigger: **{detected['name']}** on `{ZBX_HOST}`
- **MTTD (time to detect): {mttd} s**
- **MTTR (time to recover): {mttr} s**  (includes {HEAL_DELAY} s simulated reaction time)
"""
    print("\n" + report, flush=True)
    with open("chaos-report.md", "w") as f:
        f.write(report)
    with open("chaos-result.txt", "w") as f:
        f.write(f"{kind}: MTTD {mttd}s / MTTR {mttr}s")


if __name__ == "__main__":
    main()
