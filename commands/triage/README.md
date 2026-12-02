# Triage

`enclave triage` collects the still-open review feedback for the current
branch, from its GitHub PR and the latest `.reviews/` round(s), verifies each
claim against the code, then fixes and commits the findings you select. It is
read-only on GitHub: it never pushes and never touches PR threads.

## Configuration

The command is a prompt around the shared library in `commands/host/lib/`,
which gives it a `-h` that reports its resolved configuration instead of
starting a session, lets it pin a tool and that tool's flags, and splices those
defaults ahead of anything you pass at the call site:

```bash
enclave triage -h                      # usage and resolved configuration
enclave triage -- --model sonnet       # tool flags, appended last, so they win
enclave triage --tool codex            # replaces the tool; drops its flags
ENCLAVE_CMD_TOOL=codex enclave triage  # same, as an env var
ENCLAVE_CMD_ARGS= enclave triage       # keep the tool's own defaults
```

The command picks no tool or model of its own, so it runs whatever
`enclave run` defaults to. To choose, copy
[`enclave-cmd.local.sh.example`](commands/host/lib/enclave-cmd.local.sh.example)
to `enclave-cmd.local.sh` in the enclave config root (`~/.config/enclave/` on
Linux, `~/Library/Application Support/org.eclipse.enclave/config/` on macOS)
and edit it:

```sh
enclave_cmd_tool=claude         # the default for every prompt command
enclave_cmd_args="--model sonnet"

enclave_cmd_tool_triage=claude  # and for this command in particular
enclave_cmd_args_triage="--model opus --effort high"
```

The file lives outside every extension, so installing, updating, or removing
the extension leaves it alone. Set `ENCLAVE_CMD_CONFIG` to keep it elsewhere.
