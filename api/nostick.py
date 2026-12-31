#!/usr/bin/env python3
"""No-Stick's API: what a program (TopCat, an assistant, a test script) may ask of No-Stick on this machine.

    nostick.py status            what this machine is running, and whether No-Stick's menu is installed
    nostick.py systems           everything No-Stick's menu can start, with the id to ask for
    nostick.py next ID           start ID once at the next restart (nothing restarts yet)
    nostick.py clear             forget a one-time choice
    nostick.py go ID             start ID once: set it, then restart this machine in a few seconds
    nostick.py windows           (Windows PC) the Windows disk files the menu has lines for
    nostick.py fresh NAME [DISK] (Windows PC) a fresh Windows 11: a new copy of the template disk (or of DISK), added to the menu
    nostick.py unfresh NAME      (Windows PC) take that Windows out of the menus again (its disk file is kept)

Answers are JSON on one line. Works on a Windows PC with No-Stick's own menu (run it elevated) and on a Linux PC
where No-Stick sits behind the distro's GRUB menu (the changes need sudo without a password). Standard library only.
"""
import json, os, platform, re, subprocess, sys
from pathlib import Path

WIN = os.name == 'nt'
ENV_HEAD = "# GRUB Environment Block\n"

def out(d, code=0):
    print(json.dumps(d)); sys.exit(code)
def fail(msg): out({"ok": False, "error": msg}, 1)
def run(args, **kw):
    return subprocess.run(args, capture_output=True, text=True, **kw)

# ---------------------------------------------------------------- Windows: No-Stick's own menu on the boot partition
class Esp:
    """The boot partition, opened on a spare drive letter for as long as it is needed."""
    def __enter__(self):
        for l in "STUVWYZ":
            if not os.path.exists(l + ":\\"):
                run(["mountvol", l + ":", "/s"])
                if os.path.isdir(l + ":\\EFI"): self.l = l; return Path(l + ":\\EFI\\NoStick")
        fail("Could not open the boot partition. Run this from an administrator session.")
    def __exit__(self, *a): run(["mountvol", self.l + ":", "/d"])

def parse_menu(text):
    """Every line of a No-Stick menu: (path GRUB wants for it, id, title, submenu title or '')."""
    items, sub, subtitle = [], "", ""
    for line in text.splitlines():
        m = re.match(r'^(\s*)(menuentry|submenu) "([^"]*)" --id "([^"]*)"', line)
        if m:
            indent, kind, title, ident = m.groups()
            if kind == "submenu": sub, subtitle = ident, title.rstrip(" >").strip(); continue
            inside = sub if indent else ""
            items.append({"id": ident, "title": title, "group": subtitle if inside else "", "path": (inside + ">" if inside else "") + ident})
        elif line.startswith("}"): sub, subtitle = "", ""
    return items

def env_read(p):
    try: text = Path(p).read_text(errors="replace")
    except OSError: return {}
    return dict(l.split("=", 1) for l in text.splitlines() if "=" in l and not l.startswith("#"))
def env_write(p, values):
    body = ENV_HEAD + "".join(f"{k}={v}\n" for k, v in values.items() if v != "")
    if len(body) > 1024: fail("Too much to keep in the boot menu's memory block.")
    Path(p).write_bytes((body + "#" * (1024 - len(body))).encode("ascii"))

def win_systems():
    with Esp() as n:
        if not (n / "nostick.cfg").exists(): fail("No-Stick's menu is not installed on this PC.")
        return parse_menu((n / "nostick.cfg").read_text(errors="replace"))
def win_status():
    d = {"ok": True, "machine": platform.node(), "os": platform.platform(), "host": "windows"}
    with Esp() as n:
        d["installed"] = (n / "nostick.cfg").exists()
        d["next"] = env_read(n / "grubenv").get("next_entry", "")
    bus = run(["powershell", "-NoProfile", "-Command", "(Get-Disk | ? IsBoot | select -First 1).BusType"]).stdout.strip()
    d["running_from_disk_file"] = "Virtual" in bus
    return d
def win_next(ident):
    with Esp() as n:
        items = parse_menu((n / "nostick.cfg").read_text(errors="replace")) if (n / "nostick.cfg").exists() else []
        hit = [i for i in items if ident in (i["id"], i["path"])] if ident else [{"path": "", "title": ""}]
        if not hit: fail(f"'{ident}' is not in No-Stick's menu on this PC. Ask for 'systems' to see what is.")
        env = env_read(n / "grubenv"); env["next_entry"] = hit[0]["path"]
        env_write(n / "grubenv", env)
        return hit[0]

# ---------------------------------------------------------------- Linux: No-Stick behind the distro's GRUB menu
NS = Path.home() / ".no-stick"
def lin_systems():
    items = []
    for s in sorted(list(NS.glob("vhds/*.grub")) + list(NS.glob("isos/*.grub"))):
        m = re.search(r'^menuentry "(.*)" --id "([^"]*)"', s.read_text(errors="replace"), re.M)
        if m: items.append({"id": m.group(2), "title": m.group(1), "group": "", "path": m.group(2)})
    return items
def lin_status():
    once = run(["sudo", "-n", "grub-editenv", "/boot/grub/grubenv", "list"]).stdout
    m = re.search(r"^nostick_once=(.*)$", once, re.M)
    return {"ok": True, "machine": platform.node(), "os": platform.platform(), "host": "linux",
            "installed": os.path.exists("/etc/grub.d/40_nostick"), "next": m.group(1) if m else "",
            "running_from_disk_file": "vhdfile=" in Path("/proc/cmdline").read_text()}
def lin_next(ident):
    if ident and not [i for i in lin_systems() if i["id"] == ident]:
        fail(f"'{ident}' is not in No-Stick's menu on this PC. Ask for 'systems' to see what is.")
    if not os.path.exists("/etc/grub.d/40_nostick"): fail("No-Stick is not in this PC's boot menu yet (Install boot menu, in the app).")
    r = run(["sudo", "-n", "grub-editenv", "/boot/grub/grubenv", "set" if ident else "unset", f"nostick_once={ident}" if ident else "nostick_once"])
    if r.returncode: fail("This needs sudo without a password on this machine: " + r.stderr.strip()[:200])
    if ident:
        r = run(["sudo", "-n", "grub-reboot", "no-stick"])
        if r.returncode: fail("grub-reboot failed: " + r.stderr.strip()[:200])
    return {"path": ident, "title": ident}

def main():
    a = sys.argv[1:]
    cmd = a[0] if a else "status"
    systems, status, nxt = (win_systems, win_status, win_next) if WIN else (lin_systems, lin_status, lin_next)
    if cmd == "status": out(status())
    if cmd == "systems": out({"ok": True, "systems": systems()})
    if cmd == "clear": nxt(""); out({"ok": True, "next": ""})
    if cmd in ("next", "go"):
        if len(a) < 2: fail(f"{cmd} needs the id of a system (from 'systems').")
        hit = nxt(a[1])
        if cmd == "go":
            if WIN: run(["shutdown", "/r", "/t", "5", "/c", "No-Stick: starting " + hit["title"]])
            else: subprocess.Popen(["sudo", "-n", "sh", "-c", "sleep 5; systemctl reboot"], start_new_session=True)
        out({"ok": True, "next": hit["path"], "title": hit["title"], "restarting": cmd == "go"})
    if cmd in ("fresh", "unfresh", "windows"):
        # a fresh Windows 11 from a template disk, on a Windows PC: the work is done by windows/nostick-fresh.ps1
        if not WIN: fail("A fresh Windows is made on a Windows PC with No-Stick's menu installed.")
        script = os.path.join(os.environ.get("SystemDrive", "C:") + "\\", "NoStick", "nostick-fresh.ps1")
        if not os.path.exists(script): fail(script + " is missing.")
        mode = {"fresh": "new", "unfresh": "remove", "windows": "list"}[cmd]
        if mode != "list" and len(a) < 2: fail(f"{cmd} needs a short name.")
        extra = ["-Template", a[2]] if mode == "new" and len(a) > 2 else []      # another set-up disk to copy
        r = run(["powershell", "-NoProfile", "-ExecutionPolicy", "Bypass", "-File", script, mode] + a[1:2] + extra)
        line = (r.stdout.strip().splitlines() or [""])[-1]
        try: out(json.loads(line), r.returncode)
        except ValueError: fail((r.stdout + r.stderr).strip()[-300:] or "No answer from the Windows helper.")
    fail("Unknown command. One of: status, systems, next ID, clear, go ID, windows, fresh NAME, unfresh NAME.")

if __name__ == "__main__":
    main()
