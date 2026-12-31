# The API: starting systems from a script

No-Stick can be driven by a program as well as a person. That makes a PC a test bench: a script, or an AI
assistant, can ask what the PC can start, send it into one of those systems for a job, and bring it home again.

**Status: preview.** Proven on one Windows PC, with round trips into the No-Stick OS and into a Windows disk file.

## On the machine

`api/nostick.py` needs only Python. Every answer is one line of JSON.

| Command | What it does |
|---|---|
| `status` | What the machine is running, whether No-Stick's menu is installed, any one-time choice waiting |
| `systems` | Everything the menu can start, each with its id |
| `next ID` | Start that system once at the next restart. Nothing restarts yet |
| `clear` | Forget a one-time choice |
| `go ID` | Start that system once, now: the machine restarts in five seconds |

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
