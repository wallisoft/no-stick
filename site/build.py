#!/usr/bin/env python3
"""Build no-stick.uk as static pages.   build.py [--preview]   -> site/public/
Help pages come from ../docs/*.md. Flip RELEASED when a download really exists; until then its button says so."""
import sys, os, re, json, shutil, html, markdown
HERE = os.path.dirname(os.path.abspath(__file__)); DOCS = os.path.join(HERE, '..', 'docs'); OUT = os.path.join(HERE, 'public')
PREVIEW = '--preview' in sys.argv
BASE = 'https://no-stick.uk'
REPO = 'https://github.com/wallisoft/no-stick'
REL = REPO + '/releases/latest/download/'
def released(name):
    """The address of a file in the latest GitHub release, or '' when the release does not have it (yet)."""
    import urllib.request
    try:
        req = urllib.request.Request(REL + name, method='HEAD')
        with urllib.request.urlopen(req, timeout=15) as r: return REL + name if r.status == 200 else ''
    except Exception: return ''
RELEASED = {'store': '',                               # the Microsoft Store listing, when there is one
            'win': released('No-Stick-Setup.exe'),   # the Windows setup program (preview)
            'iso': released('nostick-os.iso')}         # the No-Stick OS image (preview)
INSTALL = 'curl -fsSL https://github.com/wallisoft/no-stick/releases/latest/download/install.sh | bash'
HELP = [('linux', 'Getting started on Linux', 'Install No-Stick on Ubuntu, Mint or Debian, add a distro, install it to a virtual disk and boot it on real hardware.'),
        ('windows', 'No-Stick on Windows 11', 'What No-Stick does on a Windows 11 PC today: its own boot menu, a second Windows in one file, and Linux from a file on the Windows drive.'),
        ('no-stick-os', 'The No-Stick OS', 'A small Debian-based live CD with no desktop: fix the boot menu, or open a shell and run system tools.'),
        ('boot-menu', 'The boot menu', 'What No-Stick puts in your boot menu on Linux and Windows, and how to reorder, rename, hide and repair it.'),
        ('secure-boot', 'Secure Boot and No-Stick', 'Why No-Stick needs Secure Boot off on a Windows PC, what that costs, and where the setting is on Dell, HP, Lenovo, ASUS, Acer, MSI and others.'),
        ('in-a-window', 'A system in a window', 'Open any Linux system in your library in a window on your desktop, or restart into it: the same disk file either way. Windows 11 can be installed and run in a window too.'),
        ('performance', 'How fast is a system in a file?', 'A system started from a disk file runs on real hardware, very similar to a full install. What is the same, what is a little slower, and the measurements.'),
        ('api', 'The API: starting systems from a script', 'Drive No-Stick from a script or an AI assistant: list what a PC can start, send it into a system once, and bring it home.'),
        ('undo', 'Removing No-Stick and getting back', 'How to remove No-Stick from Linux or Windows and get back to starting your usual system.'),
        ('faq', 'Questions', 'Short answers about what No-Stick is, what it changes, what it costs and where to report problems.')]
CSS = open(os.path.join(HERE, 'style.css')).read()

def page(path, title, desc, body, depth=0, ld=None):
    up = '../' * depth
    robots = '<meta name="robots" content="noindex">\n' if PREVIEW else ''
    canon = BASE + '/' + ('' if path == 'index.html' else path)
    ldtag = '<script type="application/ld+json">%s</script>\n' % json.dumps(ld) if ld else ''
    doc = f'''<!DOCTYPE html>
<html lang="en-GB">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
<title>{html.escape(title)}</title>
<meta name="description" content="{html.escape(desc)}">
{robots}<link rel="canonical" href="{canon}">
<meta property="og:type" content="website">
<meta property="og:title" content="{html.escape(title)}">
<meta property="og:description" content="{html.escape(desc)}">
<meta property="og:url" content="{canon}">
<meta property="og:image" content="{BASE}/screenshot.png">
<meta name="twitter:card" content="summary_large_image">
<link rel="icon" href="{up}favicon.ico">
<link rel="apple-touch-icon" href="{up}apple-touch-icon.png">
<link rel="stylesheet" href="{up}style.css">
{ldtag}</head>
<body>
<header><div class="wrap"><nav>
<a class="brand" href="{up}index.html"><img src="{up}nostick-128.png" alt="" width="30" height="30">No-Stick</a>
<a href="{up}index.html#what">What it does</a>
<a href="{up}help/index.html">Help</a>
<a href="{REPO}">GitHub</a>
<a class="btn" href="{up}download.html">Download</a>
</nav></div></header>
<main>
{body}
</main>
<footer><div class="wrap">No-Stick is free and open source, from <a href="https://wallisoft.co.uk">Wallisoft</a>. Built with <a href="https://visualised.io">Visualised</a>.
&nbsp;·&nbsp; <a href="{up}help/index.html">Help</a> &nbsp;·&nbsp; <a href="{REPO}">Source</a> &nbsp;·&nbsp; <a href="{REPO}/issues">Report a problem</a></div></footer>
<dialog id="soon"><h3>Coming soon</h3><p id="soontext"></p><button onclick="document.getElementById('soon').close()">Close</button></dialog>
<script>
function soon(t){{document.getElementById('soontext').textContent=t;document.getElementById('soon').showModal();return false;}}
function copyCmd(b){{navigator.clipboard.writeText(b.previousElementSibling.textContent).then(function(){{b.textContent='Copied';setTimeout(function(){{b.textContent='Copy';}},1500);}});}}
</script>
</body>
</html>
'''
    full = os.path.join(OUT, path); os.makedirs(os.path.dirname(full), exist_ok=True); open(full, 'w').write(doc)

def store_btn(cls):
    if RELEASED['store']: return f'<a class="{cls}" href="{RELEASED["store"]}">Get it from the Microsoft Store</a>'
    return f'''<a class="{cls}" href="#" onclick="return soon('No-Stick for Windows 11 is not in the Microsoft Store yet. It works on our test PC and the installer is being finished. The Help pages say what it does today.')">Microsoft Store</a>'''
def win_btn(cls):
    if RELEASED['win']: return f'<a class="{cls}" href="{RELEASED["win"]}">Download No-Stick Setup (preview)</a>'
    return f'''<a class="{cls}" href="#" onclick="return soon('The Windows 11 installer will be published with the next release. It has been tested on one PC so far.')">Installer (preview)</a>'''
def iso_btn(cls):
    if RELEASED['iso']: return f'<a class="{cls}" href="{RELEASED["iso"]}">Download the No-Stick OS image</a>'
    return f'''<a class="{cls}" href="#" onclick="return soon('The No-Stick OS image will be published with the next release. It needs No-Stick\\'s own boot menu to start it, which is still a preview.')">No-Stick OS image</a>'''
CODE = f'<div class="code"><code>{html.escape(INSTALL)}</code><button onclick="copyCmd(this)">Copy</button></div>'

os.path.isdir(OUT) and shutil.rmtree(OUT); os.makedirs(OUT)
open(os.path.join(OUT, 'style.css'), 'w').write(CSS)
for f in ('favicon.ico', 'apple-touch-icon.png', 'nostick-128.png', 'screenshot.png'): shutil.copy(os.path.join(HERE, 'old', f), OUT)

# ---- home
home = f'''<div class="hero"><div class="wrap">
<h1>Boot and install Linux and Windows.<br>No USB stick.</h1>
<p class="lead">Keep a library of ISOs and virtual disks on your hard drive and start any of them directly on real hardware. Each system is one file you can copy, back up or delete.</p>
<div class="cta"><a class="primary" href="download.html">Download for Linux</a>{store_btn("ghost")}<a class="ghost" href="help/index.html">Read the help</a></div>
<img class="shot" src="screenshot.png" alt="The No-Stick window: a library of three installed systems in disk files and four ISOs, with tabs for Partitions and the Boot menu" width="860">
</div></div>
<section><div class="wrap">
<h2>The best of both worlds</h2>
<p class="sub">A virtual machine is convenient but slow. A real install is fast but a commitment. No-Stick gives you a real install that lives in a file.</p>
<div class="steps">
<div class="step"><h3>Add a distro</h3><p>Download one from the list or point at an ISO you already have.</p></div>
<div class="step"><h3>Install to a virtual disk</h3><p>The distro's own installer runs where it can only see the new disk file, never your real drives.</p></div>
<div class="step"><h3>Boot it for real</h3><p>Restart, choose it from the menu, and it runs at full speed on your own hardware.</p></div>
</div></div></section>
<section class="alt" id="what"><div class="wrap">
<h2>What it does</h2>
<p class="sub">Proven on Linux today. The Windows 11 side and the No-Stick OS are previews.</p>
<div class="grid">
<div class="card"><h3>Try a distro live</h3><p>Restart straight into an ISO's live system without writing a stick or installing anything.</p></div>
<div class="card"><h3>Install to a VHD</h3><p>A whole system in one file. Back it up by copying it; remove it by deleting it.</p></div>
<div class="card"><h3>Dual-boot friendly</h3><p>One No-Stick entry is added to your boot menu. Your existing entries are never edited.</p></div>
<div class="card"><h3>Your boot menu, your rules</h3><p>Reorder, rename, hide, choose a default, set a timer, or boot something just once.</p></div>
<div class="card"><span class="tag preview">Preview</span><h3>Windows 11</h3><p>No-Stick's own menu ahead of Windows, a second Windows in one file, and Linux from a file on the Windows drive. <a href="help/windows.html">What works today</a></p></div>
<div class="card"><span class="tag preview">Preview</span><h3>The No-Stick OS</h3><p>No desktop: it starts from the menu in seconds and opens the No-Stick app. Fix the boot menu when nothing else will start, or open a shell and run system tools. <a href="help/no-stick-os.html">Read more</a></p></div>
<div class="card"><h3>Tested on real hardware</h3><p>Debian, Mint, Ubuntu and Fedora install and boot. <a href="help/linux.html">See the list</a></p></div>
<div class="card"><h3>Open source</h3><p>The whole app is readable files, including the script that runs as root. <a href="{REPO}">Read it first</a></p></div>
</div></div></section>
<section><div class="wrap">
<h2>It builds the system for you</h2>
<p class="sub">Other tools can start a disk file that you built yourself. No-Stick builds it.</p>
<div class="grid">
<div class="card"><h3>The installer runs shut away</h3><p>The distro's own installer runs in a throwaway virtual machine (QEMU) that can only see the new disk file. Your real drives are never offered to it.</p></div>
<div class="card"><h3>Then it runs for real</h3><p>No-Stick prepares the finished system to start on your actual hardware, at full speed, with no virtual machine in the way. <a href="help/performance.html">How fast?</a></p></div>
<div class="card"><h3>And it keeps working</h3><p>A small hook inside the installed system redoes that preparation after every kernel update. There is nothing to run again by hand.</p></div>
<div class="card"><h3>You never meet the plumbing</h3><p>No virtual machine to create, no script to run inside the new system, no file to rename. Pick a distro, press Install, tick it into the menu.</p></div>
</div>
<p class="note" style="margin-top:18px">Proven for Debian, Ubuntu, Mint and Fedora. The other distros in the list use the same method and are marked untested. <a href="help/faq.html">How this compares with Ventoy</a></p>
</div></section>
<section class="download alt"><div class="wrap">
<h2>Download No-Stick</h2>
<p class="sub" style="margin-left:auto;margin-right:auto">For Ubuntu, Mint, Debian and similar. Paste this into a terminal:</p>
{CODE}
<p class="note">Installing changes nothing about how your PC boots. <a href="download.html">All downloads</a></p>
</div></section>'''
ld = {'@context': 'https://schema.org', '@type': 'SoftwareApplication', 'name': 'No-Stick', 'operatingSystem': 'Linux', 'applicationCategory': 'UtilitiesApplication',
      'description': 'Boot and install Linux from ISOs and virtual disks on your hard drive, with no USB stick.', 'url': BASE + '/', 'offers': {'@type': 'Offer', 'price': '0', 'priceCurrency': 'GBP'},
      'author': {'@type': 'Organization', 'name': 'Wallisoft', 'url': 'https://wallisoft.co.uk'}}
page('index.html', 'No-Stick: boot and install Linux and Windows with no USB stick', 'Keep a library of Linux ISOs and virtual disks on your hard drive and boot or install any of them directly on real hardware. No USB stick, no virtual machine overhead. Free and open source.', home, ld=ld)

# ---- downloads
dl = f'''<section><div class="wrap">
<h1>Download No-Stick</h1>
<p class="sub">Three parts. The Linux app is the one that is released; the other two are previews and their buttons say so.</p>
<div class="dl">
<div class="card"><span class="tag ok">Released</span><h2>Linux app</h2><p>For Ubuntu, Mint, Debian and similar, with the GRUB boot menu. Installs into your home folder. Run the same command again to update.</p>
{CODE}<p class="note"><a href="help/linux.html">Getting started on Linux</a> &nbsp;·&nbsp; <a href="{REPO}/releases/latest">Release notes and files</a></p></div>
<div class="card"><span class="tag preview">Preview</span><h2>Windows 11</h2><p>No-Stick's own boot menu, a second Windows in one file, and Linux from a file on the Windows drive. Needs Secure Boot off.</p>
<p>{win_btn("btn2")} &nbsp; {store_btn("btn3")}</p><p class="note"><a href="help/windows.html">What works today</a> &nbsp;·&nbsp; <a href="help/secure-boot.html">About Secure Boot</a></p></div>
<div class="card"><span class="tag preview">Preview</span><h2>No-Stick OS image</h2><p>A small Debian-based live CD, about 870 MB, with no desktop. It starts from No-Stick's menu and opens the app: fix the boot menu, or open a shell and run system tools (it is Debian underneath, so apt works for the session). It carries its own version, separate from the app's.</p>
<p>{iso_btn("btn2")}</p><p class="note"><a href="help/no-stick-os.html">About the No-Stick OS</a></p></div>
</div>
<div class="warn" style="margin-left:0">No-Stick changes how a PC starts. Read <a href="help/undo.html">Removing No-Stick and getting back</a> before you begin, and keep a backup of anything you cannot afford to lose.</div>
</div></section>'''
page('download.html', 'Download No-Stick for Linux and Windows 11', 'Download No-Stick: the Linux app for Ubuntu, Mint and Debian, with the Windows 11 version and the No-Stick OS image in preview.', dl)

# ---- help
def md2html(name):
    src = open(os.path.join(DOCS, name + '.md')).read()
    return markdown.markdown(src, extensions=['tables', 'fenced_code'])
side = '<aside><strong>Help</strong>' + ''.join(f'<a href="{n}.html">{html.escape(t)}</a>' for n, t, _ in HELP) + '</aside>'
for n, t, d in HELP:
    body = f'<section><div class="wrap doc">{side}<article>{md2html(n)}<p class="note edit"><a href="{REPO}/blob/main/docs/{n}.md">Improve this page on GitHub</a></p></article></div></section>'
    page(f'help/{n}.html', f'{t} | No-Stick help', d, body, depth=1)
idx = '<h1>No-Stick help</h1><p class="sub">Every page here is a file in the repository, so anyone can correct or add to it.</p><div class="grid">' + \
      ''.join(f'<a class="card link" href="{n}.html"><h3>{html.escape(t)}</h3><p>{html.escape(d)}</p></a>' for n, t, d in HELP) + '</div>'
page('help/index.html', 'No-Stick help', 'Help for No-Stick: getting started on Linux, Windows 11, the No-Stick OS, the boot menu, Secure Boot, and how to remove it.', f'<section><div class="wrap">{idx}</div></section>', depth=1)
print('downloads:', {k: bool(v) for k, v in RELEASED.items()})
print('built', sum(len(f) for _, _, f in os.walk(OUT)), 'files', '(preview)' if PREVIEW else '')
