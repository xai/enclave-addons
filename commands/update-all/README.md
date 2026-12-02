# Update all tools

`enclave update-all` runs `enclave update` once per installed tool, so every
tool image gets the latest agent CLI.

`update-all` drives the host's `enclave update` in a loop rather than an agent,
so it handles its own arguments. Enclave's own `update` takes a tool list
but has no "all of them" — and no per-tool enablement either, since every
installed profile is selectable with `--tool` — so the list is whatever
`enclave tools list` reports:

```bash
enclave update-all -h                        # usage, and what it will build
enclave update-all --dry-run                 # the invocations, without building
enclave update-all --skip theia-next         # leave one out; repeatable
enclave update-all -- --slim                 # build flags for each update
```

Each tool gets its own invocation, so one failure does not cost the others
their refresh: the run ends with the tools that failed and a non-zero exit.
Image names are per project and per feature set, so run it from the project
whose images you want current and pass that project's build flags after `--`.

The list is every installed tool, not every tool you have used, so a profile
whose image was never built is built here from scratch — a first
`update-all` can spend a multi-gigabyte build on a tool you have never run.
`--skip` keeps those out, and `enclave update <tool>...` remains the way to
name a few.

It reads the tool list from `enclave tools list --json` when `python3` is on
`PATH` and falls back to parsing the plain `enclave tools` listing otherwise;
either way a failure to list is reported rather than treated as an empty set.
