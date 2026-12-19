;;; latex-fold-subsections.el --- Fold LaTeX files by sectioning level -*- lexical-binding: t; -*-

;; Copyright (C) 2026 Blaine Mooers

;; Author: Blaine Mooers <blaine-mooers@ou.edu>
;; Maintainer: Blaine Mooers <blaine-mooers@ou.edu>
;; Version: 0.1.0
;; Package-Requires: ((emacs "25.1"))
;; Keywords: tex, convenience, outlines
;; URL: https://github.com/MooersLab/latex-fold-subsections

;; This file is not part of GNU Emacs.

;; This program is free software: you can redistribute it and/or modify
;; it under the terms of the GNU General Public License as published by
;; the Free Software Foundation, either version 3 of the License, or
;; (at your option) any later version.

;; This program is distributed in the hope that it will be useful,
;; but WITHOUT ANY WARRANTY; without even the implied warranty of
;; MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE.  See the
;; GNU General Public License for more details.

;; You should have received a copy of the GNU General Public License
;; along with this program.  If not, see <https://www.gnu.org/licenses/>.

;;; Commentary:

;; This package folds a LaTeX file to a chosen sectioning depth.  It
;; works like the table of contents of a book.  You choose how deep the
;; table of contents goes, and the body text between the headings is
;; hidden behind an ellipsis.
;;
;; Three commands set the depth:
;;
;;   `latex-fold-subsections-sections'
;;       Show headings down to \section.
;;   `latex-fold-subsections-subsections'
;;       Show headings down to \subsection.
;;   `latex-fold-subsections-subsubsections'
;;       Show headings down to \subsubsection.
;;
;; Supporting commands:
;;
;;   `latex-fold-subsections-show-all'   Remove every fold.
;;   `latex-fold-subsections-toggle'     Fold or unfold the unit at point.
;;   `latex-fold-subsections-next-heading'
;;   `latex-fold-subsections-previous-heading'
;;
;; The commands work in any buffer.  `latex-fold-subsections-mode' is a
;; small minor mode that removes the folds when it is turned off.  The
;; package binds no keys by default.  Bind the prefix keymap
;; `latex-fold-subsections-command-map' to a key of your choice:
;;
;;   (with-eval-after-load 'latex-fold-subsections
;;     (define-key latex-fold-subsections-mode-map (kbd "C-c f")
;;                 latex-fold-subsections-command-map))
;;   (add-hook 'LaTeX-mode-hook #'latex-fold-subsections-mode)
;;
;; The prefix map then gives 1, 2, and 3 for the three depths, a to
;; show all, t to toggle, and n and p to move between headings.
;;
;; Starred headings (\section*{...}) and headings with a short title
;; (\section[short]{long}) are recognized.  \part and \chapter lines
;; always remain visible, and folding stops at \end{document}.

;;; Code:

(defgroup latex-fold-subsections nil
  "Fold LaTeX files by sectioning level."
  :group 'tex
  :prefix "latex-fold-subsections-"
  :link '(url-link "https://github.com/MooersLab/latex-fold-subsections"))

(defcustom latex-fold-subsections-levels
  '(("part" . -1)
    ("chapter" . 0)
    ("section" . 1)
    ("subsection" . 2)
    ("subsubsection" . 3))
  "Alist that maps LaTeX sectioning macro names to outline levels.
Smaller numbers are higher in the document hierarchy.  The three
depth commands use levels 1, 2, and 3."
  :type '(alist :key-type string :value-type integer)
  :group 'latex-fold-subsections)

(defcustom latex-fold-subsections-stop-regexp
  "^[ \t]*\\\\end[ \t]*{document}"
  "Regexp that matches the line where folding must stop.
Text from this line to the end of the buffer is never hidden."
  :type 'regexp
  :group 'latex-fold-subsections)

(defconst latex-fold-subsections--invisibility-spec
  '(latex-fold-subsections . t)
  "Element of `buffer-invisibility-spec' that the folds rely on.
The cdr of t makes Emacs show an ellipsis in place of the hidden text.")

;;; Heading recognition

(defun latex-fold-subsections--heading-regexp ()
  "Return a regexp that matches a sectioning line.
The first match group holds the macro name without the backslash."
  (concat "^[ \t]*\\\\\\("
          (regexp-opt (mapcar #'car latex-fold-subsections-levels))
          "\\)\\*?[ \t]*[[{]"))

(defun latex-fold-subsections--matched-level ()
  "Return the outline level of the heading that was just matched.
Call this only after a successful match of the heading regexp,
before anything else changes the match data."
  (cdr (assoc (match-string-no-properties 1)
              latex-fold-subsections-levels)))

(defun latex-fold-subsections--level-at-point ()
  "Return the outline level of the heading on the current line, or nil."
  (save-excursion
    (beginning-of-line)
    (when (looking-at (latex-fold-subsections--heading-regexp))
      (latex-fold-subsections--matched-level))))

;;; Fold boundaries

(defun latex-fold-subsections--stop-position ()
  "Return the buffer position where folding must stop."
  (save-excursion
    (goto-char (point-min))
    (if (re-search-forward latex-fold-subsections-stop-regexp nil t)
        (line-beginning-position)
      (point-max))))

(defun latex-fold-subsections--before-newline (position)
  "Return POSITION moved back over the newline that precedes it, if any.
A fold that ends here leaves the next visible line on a line of its own."
  (if (and (> position (point-min))
           (eq (char-before position) ?\n))
      (1- position)
    position))

(defun latex-fold-subsections--body-end (level)
  "Return the end of the body of the heading on the current line.
The body ends before the next heading whose level is LEVEL or
higher in the hierarchy, or at the stop position."
  (save-excursion
    (let ((regexp (latex-fold-subsections--heading-regexp))
          (stop (latex-fold-subsections--stop-position))
          (next-heading nil))
      (end-of-line)
      (while (and (not next-heading) (re-search-forward regexp stop t))
        (when (<= (latex-fold-subsections--matched-level) level)
          (setq next-heading (line-beginning-position))))
      (latex-fold-subsections--before-newline (or next-heading stop)))))

;;; Fold overlays
;;
;; A fold is an overlay that carries the property
;; `latex-fold-subsections' and makes its text invisible.

(defun latex-fold-subsections--overlays (&optional beg end)
  "Return the fold overlays between BEG and END.
BEG and END default to the limits of the buffer."
  (let (result)
    (dolist (ov (overlays-in (or beg (point-min)) (or end (point-max))))
      (when (overlay-get ov 'latex-fold-subsections)
        (push ov result)))
    result))

(defun latex-fold-subsections--overlays-at (position)
  "Return the fold overlays that cover the character after POSITION."
  (latex-fold-subsections--overlays position (1+ position)))

(defun latex-fold-subsections--remove-overlays ()
  "Delete every fold overlay in the buffer."
  (save-restriction
    (widen)
    (mapc #'delete-overlay (latex-fold-subsections--overlays))))

(defun latex-fold-subsections--open (overlay)
  "Delete OVERLAY so that Isearch can reveal a match inside it."
  (delete-overlay overlay))

(defun latex-fold-subsections--ensure-invisibility-spec ()
  "Add the fold element to `buffer-invisibility-spec' unless it is there.
`add-to-invisibility-spec' does not check for duplicates, and the
spec is the symbol t rather than a list in a fresh buffer."
  (unless (and (listp buffer-invisibility-spec)
               (member latex-fold-subsections--invisibility-spec
                       buffer-invisibility-spec))
    (add-to-invisibility-spec latex-fold-subsections--invisibility-spec)))

(defun latex-fold-subsections--hide (beg end)
  "Hide the text between BEG and END.  Return the new overlay or nil."
  (when (> end beg)
    (latex-fold-subsections--ensure-invisibility-spec)
    (let ((ov (make-overlay beg end nil t nil)))
      (overlay-put ov 'latex-fold-subsections t)
      (overlay-put ov 'invisible 'latex-fold-subsections)
      (overlay-put ov 'evaporate t)
      (overlay-put ov 'isearch-open-invisible
                   #'latex-fold-subsections--open)
      ov)))

;;; Folding

(defun latex-fold-subsections--fold-heading (level)
  "Fold the body of the heading on the current line.
The fold reaches to the next heading at LEVEL or higher.
Return the new overlay, or nil when the heading has no body."
  (latex-fold-subsections--hide
   (line-end-position)
   (latex-fold-subsections--body-end level)))

(defun latex-fold-subsections--fold-to-level (level)
  "Show headings down to LEVEL and hide everything below them.
Return the number of folds made."
  (latex-fold-subsections--remove-overlays)
  (let ((regexp (latex-fold-subsections--heading-regexp))
        (stop (latex-fold-subsections--stop-position))
        (count 0))
    (save-excursion
      (goto-char (point-min))
      (while (re-search-forward regexp stop t)
        (when (and (<= (latex-fold-subsections--matched-level) level)
                   (latex-fold-subsections--fold-heading level))
          (setq count (1+ count)))
        (end-of-line)))
    count))

(defun latex-fold-subsections--fold-and-report (level macro-name)
  "Fold the buffer to LEVEL and report the number of folds made.
MACRO-NAME is the sectioning macro at LEVEL, without the backslash."
  (let ((count (latex-fold-subsections--fold-to-level level)))
    (message "Folded %d block%s; headings are shown down to \\%s"
             count (if (= count 1) "" "s") macro-name)))

;;; Navigation

(defun latex-fold-subsections--goto-visible-heading (search-function)
  "Move point to the nearest visible sectioning line.
SEARCH-FUNCTION is `re-search-forward' or `re-search-backward' and
sets the direction.  Return the new position.  When there is no
visible heading in that direction, return nil; point may then have
moved, so the caller must restore it."
  (let ((regexp (latex-fold-subsections--heading-regexp))
        (found nil))
    (while (and (not found) (funcall search-function regexp nil t))
      (unless (invisible-p (line-beginning-position))
        (setq found (line-beginning-position))))
    (when found
      (goto-char found))))

;;; Commands

;;;###autoload
(defun latex-fold-subsections-sections ()
  "Fold the buffer so that only \\section headings remain visible.
\\part and \\chapter lines also remain visible.  The preamble and
any text before the first heading are left alone."
  (interactive)
  (latex-fold-subsections--fold-and-report 1 "section"))

;;;###autoload
(defun latex-fold-subsections-subsections ()
  "Fold the buffer so that headings down to \\subsection remain visible.
Body text is hidden, including the text between a \\section line
and its first \\subsection."
  (interactive)
  (latex-fold-subsections--fold-and-report 2 "subsection"))

;;;###autoload
(defun latex-fold-subsections-subsubsections ()
  "Fold the buffer so that headings down to \\subsubsection remain visible.
Body text is hidden at every level."
  (interactive)
  (latex-fold-subsections--fold-and-report 3 "subsubsection"))

;;;###autoload
(defun latex-fold-subsections-show-all ()
  "Remove every fold in the buffer."
  (interactive)
  (latex-fold-subsections--remove-overlays)
  (when (called-interactively-p 'interactive)
    (message "All folds removed")))

;;;###autoload
(defun latex-fold-subsections-toggle ()
  "Fold or unfold the sectioning unit at point.
When point is on a folded heading or inside a fold, remove that
fold.  Otherwise, fold the body of the nearest heading at or
before point.  The fold reaches to the next heading of the same
or a higher level, so the nested headings are hidden too."
  (interactive)
  ;; The fold of a heading starts at the end of the heading line.
  (let ((folds (or (latex-fold-subsections--overlays-at (line-end-position))
                   (latex-fold-subsections--overlays-at (point)))))
    (if folds
        (mapc #'delete-overlay folds)
      (save-excursion
        (end-of-line)
        (unless (re-search-backward (latex-fold-subsections--heading-regexp)
                                    nil t)
          (user-error "No sectioning command at or before point"))
        (latex-fold-subsections--fold-heading
         (latex-fold-subsections--matched-level))))))

(defun latex-fold-subsections-next-heading ()
  "Move point to the next visible sectioning line."
  (interactive)
  (let ((origin (point)))
    ;; Start after the current line so that its own heading is skipped.
    (end-of-line)
    (unless (latex-fold-subsections--goto-visible-heading #'re-search-forward)
      (goto-char origin)
      (message "No next heading"))))

(defun latex-fold-subsections-previous-heading ()
  "Move point to the previous visible sectioning line."
  (interactive)
  (let ((origin (point)))
    ;; Start before the current line so that its own heading is skipped.
    (beginning-of-line)
    (unless (latex-fold-subsections--goto-visible-heading #'re-search-backward)
      (goto-char origin)
      (message "No previous heading"))))

;;; Keymaps and minor mode

(defvar latex-fold-subsections-command-map
  (let ((map (make-sparse-keymap)))
    (define-key map "1" #'latex-fold-subsections-sections)
    (define-key map "2" #'latex-fold-subsections-subsections)
    (define-key map "3" #'latex-fold-subsections-subsubsections)
    (define-key map "a" #'latex-fold-subsections-show-all)
    (define-key map "t" #'latex-fold-subsections-toggle)
    (define-key map "n" #'latex-fold-subsections-next-heading)
    (define-key map "p" #'latex-fold-subsections-previous-heading)
    map)
  "Prefix keymap for the commands of `latex-fold-subsections-mode'.
This keymap is not bound to any key by default.  Bind it to a
prefix key in `latex-fold-subsections-mode-map'.")
;; Make the symbol a prefix command as well, so that a key can be bound
;; to the quoted symbol and not only to the value of the variable.
(fset 'latex-fold-subsections-command-map latex-fold-subsections-command-map)

(defvar latex-fold-subsections-mode-map (make-sparse-keymap)
  "Keymap for `latex-fold-subsections-mode'.
This keymap is empty by default.")

;;;###autoload
(define-minor-mode latex-fold-subsections-mode
  "Minor mode to fold LaTeX files by sectioning level.
Turning the mode off removes every fold from the buffer.

\\{latex-fold-subsections-mode-map}"
  :lighter " LFold"
  :keymap latex-fold-subsections-mode-map
  (unless latex-fold-subsections-mode
    (latex-fold-subsections--remove-overlays)
    (remove-from-invisibility-spec
     latex-fold-subsections--invisibility-spec)))

(provide 'latex-fold-subsections)

;;; latex-fold-subsections.el ends here
