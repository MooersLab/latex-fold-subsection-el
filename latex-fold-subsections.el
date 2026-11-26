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

(defvar latex-fold-subsections-mode)

;;; Internal functions

(defun latex-fold-subsections--heading-regexp ()
  "Return a regexp that matches a sectioning line.
The first match group holds the macro name without the backslash."
  (concat "^[ \t]*\\\\\\("
          (regexp-opt (mapcar #'car latex-fold-subsections-levels))
          "\\)\\*?[ \t]*[[{]"))

(defun latex-fold-subsections--level-at-point ()
  "Return the outline level of the heading on the current line, or nil."
  (save-excursion
    (beginning-of-line)
    (when (looking-at (latex-fold-subsections--heading-regexp))
      (cdr (assoc (match-string-no-properties 1)
                  latex-fold-subsections-levels)))))

(defun latex-fold-subsections--stop-position ()
  "Return the buffer position where folding must stop."
  (save-excursion
    (goto-char (point-min))
    (if (re-search-forward latex-fold-subsections-stop-regexp nil t)
        (line-beginning-position)
      (point-max))))

(defun latex-fold-subsections--body-end (level)
  "Return the end of the body of the heading on the current line.
The body ends before the next heading whose level is LEVEL or
higher in the hierarchy, or at the stop position."
  (save-excursion
    (let ((regexp (latex-fold-subsections--heading-regexp))
          (stop (latex-fold-subsections--stop-position))
          (found nil))
      (end-of-line)
      (while (and (not found) (re-search-forward regexp stop t))
        (when (<= (cdr (assoc (match-string-no-properties 1)
                              latex-fold-subsections-levels))
                  level)
          (setq found (line-beginning-position))))
      (let ((end (or found stop)))
        ;; Leave the newline before the next visible line in place.
        (if (and (> end (point-min))
                 (eq (char-before end) ?\n))
            (1- end)
          end)))))

(defun latex-fold-subsections--overlays (&optional beg end)
  "Return the fold overlays between BEG and END.
BEG and END default to the limits of the buffer."
  (let (result)
    (dolist (ov (overlays-in (or beg (point-min)) (or end (point-max))))
      (when (overlay-get ov 'latex-fold-subsections)
        (push ov result)))
    result))

(defun latex-fold-subsections--open (overlay)
  "Delete OVERLAY so that Isearch can reveal a match inside it."
  (delete-overlay overlay))

(defun latex-fold-subsections--hide (beg end)
  "Hide the text between BEG and END.  Return the new overlay or nil."
  (when (> end beg)
    (unless (and (listp buffer-invisibility-spec)
                 (member '(latex-fold-subsections . t)
                         buffer-invisibility-spec))
      (add-to-invisibility-spec '(latex-fold-subsections . t)))
    (let ((ov (make-overlay beg end nil t nil)))
      (overlay-put ov 'latex-fold-subsections t)
      (overlay-put ov 'invisible 'latex-fold-subsections)
      (overlay-put ov 'evaporate t)
      (overlay-put ov 'isearch-open-invisible
                   #'latex-fold-subsections--open)
      ov)))

(defun latex-fold-subsections--fold-heading (level)
  "Fold the body of the heading on the current line.
The fold reaches to the next heading at LEVEL or higher."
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
        (when (and (<= (latex-fold-subsections--level-at-point) level)
                   (latex-fold-subsections--fold-heading level))
          (setq count (1+ count)))
        (end-of-line)))
    count))

(defun latex-fold-subsections--remove-overlays ()
  "Delete every fold overlay in the buffer."
  (save-restriction
    (widen)
    (mapc #'delete-overlay (latex-fold-subsections--overlays))))

(defun latex-fold-subsections--report (count unit)
  "Report that COUNT folds were made at the depth named UNIT."
  (message "Folded %d block%s; headings are shown down to \\%s"
           count (if (= count 1) "" "s") unit))

;;; Commands

;;;###autoload
(defun latex-fold-subsections-sections ()
  "Fold the buffer so that only \\section headings remain visible.
\\part and \\chapter lines also remain visible.  The preamble and
any text before the first heading are left alone."
  (interactive)
  (latex-fold-subsections--report
   (latex-fold-subsections--fold-to-level 1) "section"))

;;;###autoload
(defun latex-fold-subsections-subsections ()
  "Fold the buffer so that headings down to \\subsection remain visible.
Body text is hidden, including the text between a \\section line
and its first \\subsection."
  (interactive)
  (latex-fold-subsections--report
   (latex-fold-subsections--fold-to-level 2) "subsection"))

;;;###autoload
(defun latex-fold-subsections-subsubsections ()
  "Fold the buffer so that headings down to \\subsubsection remain visible.
Body text is hidden at every level."
  (interactive)
  (latex-fold-subsections--report
   (latex-fold-subsections--fold-to-level 3) "subsubsection"))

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
  (let ((folds (or (latex-fold-subsections--overlays
                    (line-end-position) (1+ (line-end-position)))
                   (latex-fold-subsections--overlays
                    (point) (1+ (point))))))
    (if folds
        (mapc #'delete-overlay folds)
      (save-excursion
        (end-of-line)
        (if (re-search-backward (latex-fold-subsections--heading-regexp)
                                nil t)
            (latex-fold-subsections--fold-heading
             (latex-fold-subsections--level-at-point))
          (user-error "No sectioning command at or before point"))))))

(defun latex-fold-subsections-next-heading ()
  "Move point to the next visible sectioning line."
  (interactive)
  (let ((regexp (latex-fold-subsections--heading-regexp))
        (origin (point))
        (found nil))
    (end-of-line)
    (while (and (not found) (re-search-forward regexp nil t))
      (unless (invisible-p (line-beginning-position))
        (setq found (line-beginning-position))))
    (goto-char (or found origin))
    (unless found
      (message "No next heading"))))

(defun latex-fold-subsections-previous-heading ()
  "Move point to the previous visible sectioning line."
  (interactive)
  (let ((regexp (latex-fold-subsections--heading-regexp))
        (origin (point))
        (found nil))
    (beginning-of-line)
    (while (and (not found) (re-search-backward regexp nil t))
      (unless (invisible-p (point))
        (setq found (point))))
    (goto-char (or found origin))
    (unless found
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
    (remove-from-invisibility-spec '(latex-fold-subsections . t))))

(provide 'latex-fold-subsections)

;;; latex-fold-subsections.el ends here
