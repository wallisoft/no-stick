# The API: starting systems from a script

No-Stick can be driven by a program as well as a person. That makes a PC a test bench: a script, or an AI
assistant, can ask what the PC can start, send it into one of those systems for a job, and bring it home again.

**Status: preview.** Proven on one Windows PC, with round trips into the No-Stick OS and into a Windows disk file. A fresh Windows was made, started, reached over SSH and brought home, all by script, in under three minutes.

## On the machine

`api/nostick.py` needs only Python. Every answer is one line of JSON.

| Command | What it does |
|---|---|
| `status` | What the machine is running, whether No-Stick's menu is installed, any one-time choice waiting |
| `systems` | Everything the menu can start, each with its id |
| `next ID` | Start that system once at the next restart. Nothing restarts yet |
| `clear` | Forget a one-time choice |
| `go ID` | Start that system once, now: the machine restarts in five seconds |

On a Windows PC there are three more, for a fresh Windows 11 to test in:

| Command | What it does |
|---|---|
| `windows` | The Windows disk files the menu has lines for |
| `fresh NAME [DISK]` | A new copy of your template disk file (or of DISK), with its own line in the boot menus. On the test PC: 34 seconds for a 32 GB disk, 48 for a 38 GB one |
| `unfresh NAME` | Take it out of the boot menus again. Its disk file is kept for you to delete |

The template is a Windows you set up once and copied; No-Stick supplies no copy of Windows. Set it up with a way
in (an SSH server that starts by itself, allowed on every network type) before you copy it, or a fresh Windows
made from it cannot be reached or brought home by a script.

A one-time choice is used once and clears itself. The restart after it goes back to the menu's usual default, so
a machine that is simply restarted comes home.

- **Windows PC:** run it from an administrator session.
- **Linux PC:** `next` and `go` need sudo without a password, and No-Stick in the boot menu.

## From another machine

Two small scripts wrap the round trip over SSH:

    api/visit.sh HOME ID THERE      send the machine into ID and wait until it answers as THERE
    api/home.sh  THERE HOME         restart it there and wait until its usual system answers

On the test PC a visit takes about 45 seconds from the command to the other system answering, and a full round
trip about two minutes.

## For TopCat and assistants

`api.vml` beside the app describes the same commands in the shape Visualised's tools read, with a level on each:
`status` and `systems` only look, `next` and `clear` change something harmless, and `go` needs a person's yes,
because the machine is out of reach until the other system answers.

## What to keep in mind

- The system you send a machine into needs its own way to be reached (SSH), or you cannot bring it home except
  by restarting it by hand.
- Never send away the machine your own tools are running on.
