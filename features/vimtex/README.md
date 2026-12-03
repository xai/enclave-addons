# vimtex

[VimTeX](https://github.com/lervag/vimtex) for the [neovim](../neovim/)
feature, for LaTeX projects that also select one of the TeX Live features
([texlive-debian](../texlive-debian/) or
[texlive-upstream](../texlive-upstream/)).

## Behaviour

- Drops `lua/plugins/vimtex.lua` into the neovim feature's config and bakes
  the plugin into the image at build time (`Lazy! sync`; the sandbox has no
  github.com access at runtime).
- Compiles with `latexmk` inside the container: `<localleader>ll` toggles
  continuous compilation, `<localleader>le` shows errors. The neovim feature
  maps `<localleader>` to space.
- Disables VimTeX's viewer (`g:vimtex_view_enabled = 0`): the container has
  no display. The project directory is shared with the host, so open the PDF
  there in a viewer that reloads on change (zathura, evince, okular, ...).
  Forward and inverse search between editor and viewer are not available
  across that boundary.

## Enablement

Per project or per run, together with `neovim` and a TeX Live feature. If
`neovim` is already in your global config, a project needs only:

```json
{ "features": ["+texlive-debian", "+vimtex"] }
```

in `~/.config/enclave/projects/<hash>/config.json`, or for a single run:

```bash
enclave --features +texlive-debian,+vimtex --rebuild
```

Never in the global `features` array: without a TeX Live feature in the same
image, `install.sh` fails the build (`failOnInstallError: true`), and so it
does without `neovim`. The repo installer respects that
(`x-install-mode: per-run` in the spec): it copies the extension but never
adds it to the global config, not even when called with `--enable`.
