# OpenCode web

`enclave opencode-web` serves OpenCode's web UI from a session and publishes
its port, on loopback unless you say otherwise.

`opencode-web` starts a server rather than a prompt, so unlike the prompt
commands it does not use the shared `enclave-cmd.sh` library, which ends its
invocation with a prompt and cannot express a published port, a forwarded
environment, or a tool subcommand. It does its own argument handling instead. It picks the first free port at or above 3000, uses it on
both sides so the URL OpenCode prints is the one that works here, and publishes
it:

```bash
enclave opencode-web -h                      # usage, and what the port exposes
enclave opencode-web                         # 127.0.0.1 only
enclave opencode-web --bind 0.0.0.0          # every interface; needs a password
enclave opencode-web -- --print-logs         # flags for `opencode serve`
```

Whoever reaches that port drives an agent that can write to your project, over
plain HTTP. Off loopback the command therefore refuses to start without
`OPENCODE_SERVER_PASSWORD` (forwarded with `--pass-env`, along with
`OPENCODE_SERVER_USERNAME` when set); on loopback it warns instead, since every
account on the host can still reach it. Enclave installs `opencode-ai`
unpinned, so before binding anywhere reachable, confirm that the version in
your image enforces that password: `enclave --tool opencode run -- serve
--help`. Note also that enclave's env store keeps `--pass-env` values on the
host and reuses them when the variable is unset later, so a rotated password
outlives the session that set it.
