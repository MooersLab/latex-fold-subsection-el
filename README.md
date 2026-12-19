![Version](https://img.shields.io/static/v1?label=latex-fold-subsections&message=0.1.0&color=brightcolor)
[![License: GPL v3](https://img.shields.io/badge/License-GPLv3-blue.svg)](https://www.gnu.org/licenses/gpl-3.0)
[![Emacs](https://img.shields.io/badge/Emacs-25.1+-purple.svg)](https://www.gnu.org/software/emacs/)

# Fold a LaTeX file to a chosen section depth in Emacs

The package works like a book's table of contents. 
You choose how deep the table of contents goes, and the body text between the headings is hidden behind an ellipsis. 
Nothing in the file is changed because the folds are overlays.
You can fold everything and open one section at a time.

![Animation of the three depth commands folding a LaTeX file to sections, subsections, and subsubsections, followed by the command that removes every fold](images/fold-depths.gif)

The animation uses the recommended `C-c f` prefix that is described under [Suggested keybindings](#suggested-keybindings).

Similar functionality already exists with the table of contents provided by RefTeX via `C-c =`.
However, my approach feels more like the org-mode approach and does not cede space to a table of contents.

## The three main commands

| Command | Headings that remain visible |
|---|---|
| `latex-fold-subsections-sections` | `\section` |
| `latex-fold-subsections-subsections` | `\section` and `\subsection` |
| `latex-fold-subsections-subsubsections` | `\section`, `\subsection`, and `\subsubsection` |

A file folded with `latex-fold-subsections-subsections` looks like this.

```latex
\documentclass{article}
\begin{document}

\section{Introduction}...
\subsection{Background}...
\subsection{Motivation}...
\section{Methods}
\subsection{Crystals}...
\section{Results}...
\end{document}
```

The screenshots show the same sample file without folds and at each of the three depths.

| Unfolded | `latex-fold-subsections-sections` |
|:---:|:---:|
| ![The sample LaTeX file with no folds](images/unfolded.png) | ![The sample file with headings shown down to section](images/sections.png) |
| **`latex-fold-subsections-subsections`** | **`latex-fold-subsections-subsubsections`** |
| ![The sample file with headings shown down to subsection](images/subsections.png) | ![The sample file with headings shown down to subsubsection](images/subsubsections.png) |

## Supporting commands

| Command | Action |
|---|---|
| `latex-fold-subsections-show-all` | Remove every fold. |
| `latex-fold-subsections-toggle` | Fold or unfold the sectioning unit at point. |
| `latex-fold-subsections-next-heading` | Move to the next visible heading. |
| `latex-fold-subsections-previous-heading` | Move to the previous visible heading. |
| `latex-fold-subsections-mode` | Minor mode that carries the keymap and removes the folds when it is turned off. |

The toggle command opens or closes one unit at a time, and the two navigation commands skip the headings that are hidden inside a fold.

![Animation of moving between visible headings and toggling the folds of one section and one subsection](images/toggle-and-navigate.gif)

## Behavior

- Starred headings such as `\section*{...}` and headings with a short title such as `\section[short]{long}` are recognized.
- `\part` and `\chapter` lines always remain visible.
- The preamble and any text before the first heading are never hidden.
- Folding stops at `\end{document}`.
- A commented heading such as `% \section{Old}` is ignored.
- Isearch opens a fold when it finds a match inside the fold.
- Running a depth command replaces the folds from the previous depth command.

## Requirements

Emacs 25.1 or later. The package has no other dependencies. 
It works with the built-in `latex-mode` and with AUCTeX.

## Installation

### With straight.el and use-package

```elisp
(use-package latex-fold-subsections
  :straight (latex-fold-subsections :type git :host github
                                    :repo "MooersLab/latex-fold-subsection-el")
  :hook (LaTeX-mode . latex-fold-subsections-mode)
  :bind-keymap ("C-c f" . latex-fold-subsections-command-map))
```

### Manually

Clone the repository and add the following lines to your `init.el`.

```elisp
(add-to-list 'load-path "~/6112MooersLabGitHubLabRepos/latex-fold-subsections")
(require 'latex-fold-subsections)
(add-hook 'LaTeX-mode-hook #'latex-fold-subsections-mode)
```

### From MELPA

The package is not on MELPA yet. This recipe is ready for a MELPA pull request.

```elisp
(latex-fold-subsections :fetcher github :repo "MooersLab/latex-fold-subsections")
```

## Suggested keybindings

The package binds no keys by default. 
This follows the MELPA convention that reserves `C-c` followed by a letter for the user. 
The package supplies a prefix keymap named `latex-fold-subsections-command-map` instead. 
You attach that keymap to one prefix key, and the seven commands follow from it.

### Recommended prefix: `C-c f`

The prefix `C-c f` (f for fold) was chosen after reading `~/.emacs.d/init.el` on 2026-11-26. The table lists the `C-c` prefixes that the init file already uses.

| Prefix | Used by |
|---|---|
| `C-c b` | `citar-insert-citation` |
| `C-c d` | `delete-trailing-whitespace` |
| `C-c e` | `ebib` |
| `C-c n` | `citar-open-notes` (`C-c n b`) and the org-roam note command (`C-c n l`) |
| `C-c o` | `citar-open` (`C-c o o`) |
| `C-c w` | `whisper-run`, `whisper-file`, `whisper-dvr`, and `writing-schedule-command-map` |
| `C-c s` | `beamer-section-fold-mode`, when that package is loaded |
| `C-c C-g` | `doi-add-bibtex-entry` in LaTeX buffers |
| `C-c C-<letter>`, `C-c [`, `C-c (`, `C-c )`, `C-c =` | AUCTeX and RefTeX |

`C-c f` is free in that file. It does not collide with `C-c s`, so this package and `beamer-section-fold` can be active in the same buffer.

One caveat applies. 
The init file also loads eight personal Elisp files with `load-file`, such as `mooerslab.el` and `private-homemade-functions.el`. 
Those files were not read. 
Run this check in a LaTeX buffer before you adopt the prefix.

```
C-h k C-c f
```

Emacs replies in the echo area with `C-c f is undefined` when the prefix is free. 
If the prefix is taken, `C-c l` and `C-c z` are the next best choices because they are also unused in `init.el`.

### Key sequences with the recommended prefix

| Keys | Command | Mnemonic |
|---|---|---|
| `C-c f 1` | `latex-fold-subsections-sections` | depth 1 |
| `C-c f 2` | `latex-fold-subsections-subsections` | depth 2 |
| `C-c f 3` | `latex-fold-subsections-subsubsections` | depth 3 |
| `C-c f a` | `latex-fold-subsections-show-all` | all |
| `C-c f t` | `latex-fold-subsections-toggle` | toggle |
| `C-c f n` | `latex-fold-subsections-next-heading` | next |
| `C-c f p` | `latex-fold-subsections-previous-heading` | previous |

### Configuration for a manual installation

These lines limit the prefix to buffers where the minor mode is on.

```elisp
(with-eval-after-load 'latex-fold-subsections
  (define-key latex-fold-subsections-mode-map (kbd "C-c f")
              latex-fold-subsections-command-map))
```

## Customization

| Variable | Purpose |
|---|---|
| `latex-fold-subsections-levels` | List that maps macro names to outline levels. Add `("paragraph" . 4)` to make `\paragraph` a recognized heading. |
| `latex-fold-subsections-stop-regexp` | Regexp for the line where folding stops. Set it to match `\bibliography` to keep the bibliography line visible. |

## Testing

The test suite has 49 ERT tests.

```bash
make test       # run the ERT tests
make compile    # byte-compile; warnings are errors
make checkdoc   # check the docstrings
make lint       # run package-lint
```

## Documentation

See `latex-fold-subsections-documentation.org` for the user manual.

## License

The source code is licensed under GPL-3.0-or-later. See `LICENSE`.

The images and GIF animations in the `images` folder are licensed under CC BY 4.0. See `images/LICENSE`.

## Author

Blaine Mooers, Department of Biochemistry and Physiology, University of Oklahoma Health Sciences Center. Email: blaine-mooers@ou.edu

## Update table

| Version | Changes                                                         | Date             |
|:--------|:----------------------------------------------------------------|:-----------------|
| 0.1.0   | Initiate project. Added badges, funding, and this update table. | 2026 November 26 |

## Sources of funding

- NIH: R01 CA242845
- NIH: R01 AI088011
- NIH: P30 CA225520 (PI: R. Mannel)
- NIH: P20 GM103640 and P30 GM145423 (PI: A. West)
