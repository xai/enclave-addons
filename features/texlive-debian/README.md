# TeX Live (Debian)

Installs TeX Live from the Debian repositories, sized for scientific writing
in the math/CS domain: beamer, TikZ, biblatex/biber, latexmk, and the
IEEE/ACM publisher classes.

The TeX Live version is whatever the Debian release ships (Debian 13
"trixie": TeX Live 2024). If you need the current release or a pinned year,
use [texlive-upstream](../texlive-upstream/) instead — or alongside.

## What it does

Installs apt packages at image build time (roughly 4 GB in the image):

- `texlive-latex-recommended` — LaTeX core plus beamer, booktabs, caption, ...
- `texlive-latex-extra` — cleveref, enumitem, todonotes, minted, ...
- `texlive-science` — algorithm2e, algorithmicx, siunitx, ...
- `texlive-pictures` — pgf/TikZ, pgfplots
- `texlive-publishers` — IEEEtran, acmart, and other publisher classes
- `texlive-bibtex-extra` + `biber` — biblatex with its backend
- `texlive-luatex`, `texlive-xetex` — lualatex/xelatex engines
- `texlive-fonts-recommended`, `texlive-fonts-extra`, `lmodern`, `cm-super` —
  fonts, including the libertine/inconsolata families acmart requires
  (`texlive-fonts-extra` is the largest chunk; drop it from `spec.yaml` if
  you don't build ACM papers)
- `latexmk`, `ghostscript`, `python3-pygments` (for minted), and
  `poppler-utils` (pdftoppm, so agents can render pages of the built PDF to
  images and inspect their own output)
- `fontconfig` — `fc-list`/`fc-match`, to find the system font names
  `fontspec` expects under xelatex/lualatex
- `librsvg2-bin` and `imagemagick` — figure preparation: `rsvg-convert`
  turns SVG into PDF, ImageMagick resizes, crops and compares raster images
  (see [Figures](#figures))

## Figures

- SVG: convert once with `rsvg-convert -f pdf -o fig.pdf fig.svg` and include
  the PDF with `\includegraphics`. The `svg` package's `\includesvg` shells
  out to Inkscape, which is not installed: it is a GTK desktop application
  that would add several hundred MB for that one command.
- PDF to image: render with `pdftoppm -png -r 150 slides.pdf page`, then use
  ImageMagick on the PNGs. Debian's ImageMagick security policy blocks the
  Ghostscript-backed formats (PDF, PS, EPS), so pointing ImageMagick at the
  PDF directly fails.
- pdfpc: the presenter console is an interactive GUI with nothing to display
  on in the container; run it on the host. The `.pdfpc` notes file it reads
  is written by the LaTeX build (the `pdfpc` package), not by the viewer.

## Notes

- Debian's TeX Live does not support `tlmgr`; additional packages come from
  apt (add them to `spec.yaml` and rebuild). A missing one-off `.sty` can
  also be vendored into the project directory — TeX searches the current
  directory first.
- Language support beyond English (e.g. `texlive-lang-german`) is not
  included; add the `texlive-lang-*` package you need to `spec.yaml`.
- Coexists with [texlive-upstream](../texlive-upstream/); when both are
  installed the upstream binaries win on `PATH`. See
  [coexistence](../texlive-upstream/README.md#coexistence-with-texlive-debian).

## Configuration

The feature is opt-in (`defaultEnabled: false`), and installing it does not
activate it: `./install.sh texlive-debian` only copies it onto your machine.
Select it per session with `enclave --features "+texlive-debian"`, or make it
permanent by adding `"+texlive-debian"` to the `features` array in your global
config (`./install.sh --enable texlive-debian` writes that entry for you) or in
`~/.config/enclave/projects/<hash>/config.json` for one project only. See the
[repository README](../../README.md).
