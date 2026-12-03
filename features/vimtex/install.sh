#!/bin/bash
# Install the VimTeX plugin into the neovim feature's configuration
set -euo pipefail

# This feature layers on the neovim feature (priority 85) and on a TeX Live
# feature (texlive-debian 70, texlive-upstream 75); ours is 90, so it installs
# after all of them. Enclave has no dependency mechanism between features, so
# check for the pieces we build on explicitly.
if ! command -v nvim >/dev/null 2>&1 || [ ! -f "$HOME/.config/nvim/init.lua" ]; then
    echo "vimtex: the 'neovim' feature must be selected alongside this one" >&2
    echo "vimtex: (e.g. --features +neovim,+texlive-debian,+vimtex)" >&2
    exit 1
fi
if ! command -v latexmk >/dev/null 2>&1; then
    echo "vimtex: latexmk not found; select a TeX Live feature alongside this one" >&2
    echo "vimtex: (texlive-debian or texlive-upstream)" >&2
    exit 1
fi

mkdir -p "$HOME/.config/nvim/lua/plugins"

# lazy.nvim auto-imports every module under lua/plugins/, so a drop-in file
# is all it takes to extend the neovim feature's plugin set.
cat > "$HOME/.config/nvim/lua/plugins/vimtex.lua" <<'VIMTEX'
-- vimtex.lua — VimTeX for LaTeX projects. Compiles with latexmk inside the
-- container; PDFs are viewed on the host (see below).
return {
  {
    "lervag/vimtex",
    -- VimTeX loads itself by filetype and must not be lazy-loaded.
    lazy = false,
    init = function()
      -- The container has no display, so no viewer can open here. The
      -- project directory is shared with the host: open the PDF in a host
      -- viewer that reloads on change (zathura, evince, okular, ...).
      vim.g.vimtex_view_enabled = 0
      vim.g.vimtex_compiler_method = "latexmk"
      -- Show the quickfix window for errors, not for every warning.
      vim.g.vimtex_quickfix_open_on_warning = 0
    end,
  },
}
VIMTEX

# Pre-install the plugin at build time; the sandbox cannot reach github.com
# at runtime unless the session network policy allows it.
nvim --headless "+Lazy! sync" "+qa!" 2>&1

# `Lazy! sync` does not reliably fail the nvim exit code, so verify that the
# plugin actually landed (the spec sets failOnInstallError so this aborts the
# build).
if [ ! -d "$HOME/.local/share/nvim/lazy/vimtex" ]; then
    echo "vimtex: plugin missing after Lazy sync" >&2
    exit 1
fi

echo "vimtex plugin installed"
