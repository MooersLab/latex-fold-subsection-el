;;; latex-fold-subsections-test.el --- Tests for latex-fold-subsections -*- lexical-binding: t; -*-

;; Copyright (C) 2026 Blaine Mooers

;; Author: Blaine Mooers <blaine-mooers@ou.edu>

;; This file is not part of GNU Emacs.

;; This program is free software: you can redistribute it and/or modify
;; it under the terms of the GNU General Public License as published by
;; the Free Software Foundation, either version 3 of the License, or
;; (at your option) any later version.

;;; Commentary:

;; ERT tests for latex-fold-subsections.el.  Run them with `make test'.

;;; Code:

(require 'cl-lib)
(require 'ert)
(require 'latex-fold-subsections)

(defconst latex-fold-subsections-test--document
  "\\documentclass{article}
\\begin{document}
Opening text.

\\section{Introduction}
Intro text.

\\subsection{Background}
Background text.

\\subsubsection{History}
History text.

\\subsubsection*{Scope}
Scope text.

\\subsection[Short]{Motivation}
Motivation text.

\\section{Methods}
\\subsection{Crystals}
Crystal text.
% \\section{Commented out}

\\section{Results}
Results text.

\\end{document}
"
  "Sample article used by the tests.")

(defmacro latex-fold-subsections-test--with-buffer (text &rest body)
  "Run BODY in a temporary buffer that holds TEXT."
  (declare (indent 1) (debug t))
  `(with-temp-buffer
     (insert ,text)
     (goto-char (point-min))
     ,@body))

(defun latex-fold-subsections-test--visible-lines ()
  "Return the non-blank lines of the buffer that are visible."
  (let (lines)
    (save-excursion
      (goto-char (point-min))
      (while (not (eobp))
        (unless (or (invisible-p (point))
                    (looking-at-p "[ \t]*$"))
          (push (buffer-substring-no-properties
                 (point) (line-end-position))
                lines))
        (forward-line 1)))
    (nreverse lines)))

(defun latex-fold-subsections-test--goto (string)
  "Move point to the start of the line that contains STRING."
  (goto-char (point-min))
  (search-forward string)
  (beginning-of-line))

;;; Heading recognition

(ert-deftest latex-fold-subsections-test-levels ()
  (latex-fold-subsections-test--with-buffer
      latex-fold-subsections-test--document
    (latex-fold-subsections-test--goto "\\section{Introduction}")
    (should (= 1 (latex-fold-subsections--level-at-point)))
    (latex-fold-subsections-test--goto "\\subsection{Background}")
    (should (= 2 (latex-fold-subsections--level-at-point)))
    (latex-fold-subsections-test--goto "\\subsubsection{History}")
    (should (= 3 (latex-fold-subsections--level-at-point)))
    (latex-fold-subsections-test--goto "Intro text.")
    (should-not (latex-fold-subsections--level-at-point))))

(ert-deftest latex-fold-subsections-test-starred-and-optional ()
  (latex-fold-subsections-test--with-buffer
      latex-fold-subsections-test--document
    (latex-fold-subsections-test--goto "\\subsubsection*{Scope}")
    (should (= 3 (latex-fold-subsections--level-at-point)))
    (latex-fold-subsections-test--goto "{Motivation}")
    (should (= 2 (latex-fold-subsections--level-at-point)))))

(ert-deftest latex-fold-subsections-test-commented-heading-ignored ()
  (latex-fold-subsections-test--with-buffer
      latex-fold-subsections-test--document
    (latex-fold-subsections-test--goto "Commented out")
    (should-not (latex-fold-subsections--level-at-point))))

(ert-deftest latex-fold-subsections-test-similar-macro-ignored ()
  (latex-fold-subsections-test--with-buffer "\\sectionmark{X}\n"
    (should-not (latex-fold-subsections--level-at-point))))

;;; The three depth commands

(ert-deftest latex-fold-subsections-test-sections ()
  (latex-fold-subsections-test--with-buffer
      latex-fold-subsections-test--document
    (latex-fold-subsections-sections)
    (should (equal (latex-fold-subsections-test--visible-lines)
                   '("\\documentclass{article}"
                     "\\begin{document}"
                     "Opening text."
                     "\\section{Introduction}"
                     "\\section{Methods}"
                     "\\section{Results}"
                     "\\end{document}")))
    (should (= 3 (length (latex-fold-subsections--overlays))))))

(ert-deftest latex-fold-subsections-test-subsections ()
  (latex-fold-subsections-test--with-buffer
      latex-fold-subsections-test--document
    (latex-fold-subsections-subsections)
    (should (equal (latex-fold-subsections-test--visible-lines)
                   '("\\documentclass{article}"
                     "\\begin{document}"
                     "Opening text."
                     "\\section{Introduction}"
                     "\\subsection{Background}"
                     "\\subsection[Short]{Motivation}"
                     "\\section{Methods}"
                     "\\subsection{Crystals}"
                     "\\section{Results}"
                     "\\end{document}")))))

(ert-deftest latex-fold-subsections-test-subsubsections ()
  (latex-fold-subsections-test--with-buffer
      latex-fold-subsections-test--document
    (latex-fold-subsections-subsubsections)
    (should (equal (latex-fold-subsections-test--visible-lines)
                   '("\\documentclass{article}"
                     "\\begin{document}"
                     "Opening text."
                     "\\section{Introduction}"
                     "\\subsection{Background}"
                     "\\subsubsection{History}"
                     "\\subsubsection*{Scope}"
                     "\\subsection[Short]{Motivation}"
                     "\\section{Methods}"
                     "\\subsection{Crystals}"
                     "\\section{Results}"
                     "\\end{document}")))))

(ert-deftest latex-fold-subsections-test-buffer-text-unchanged ()
  (latex-fold-subsections-test--with-buffer
      latex-fold-subsections-test--document
    (set-buffer-modified-p nil)
    (latex-fold-subsections-subsections)
    (should (equal (buffer-string) latex-fold-subsections-test--document))
    (should-not (buffer-modified-p (current-buffer)))))

(ert-deftest latex-fold-subsections-test-switching-depth-replaces-folds ()
  (latex-fold-subsections-test--with-buffer
      latex-fold-subsections-test--document
    (latex-fold-subsections-subsubsections)
    (latex-fold-subsections-sections)
    (should (= 3 (length (latex-fold-subsections--overlays))))
    (latex-fold-subsections-sections)
    (should (= 3 (length (latex-fold-subsections--overlays))))))

(ert-deftest latex-fold-subsections-test-chapter-stays-visible ()
  (latex-fold-subsections-test--with-buffer
      "\\chapter{One}\nA\n\\section{S1}\nB\n\\chapter{Two}\nC\n\\section{S2}\nD\n"
    (latex-fold-subsections-sections)
    (should (equal (latex-fold-subsections-test--visible-lines)
                   '("\\chapter{One}" "\\section{S1}"
                     "\\chapter{Two}" "\\section{S2}")))))

(ert-deftest latex-fold-subsections-test-no-end-document ()
  (latex-fold-subsections-test--with-buffer
      "\\section{A}\ntext\n\\section{B}\nlast line"
    (latex-fold-subsections-sections)
    (should (equal (latex-fold-subsections-test--visible-lines)
                   '("\\section{A}" "\\section{B}")))))

(ert-deftest latex-fold-subsections-test-adjacent-headings ()
  "A heading with no body gets no fold."
  (latex-fold-subsections-test--with-buffer
      "\\section{A}\n\\section{B}\ntext\n"
    (latex-fold-subsections-sections)
    (should (= 1 (length (latex-fold-subsections--overlays))))))

(ert-deftest latex-fold-subsections-test-no-headings ()
  (latex-fold-subsections-test--with-buffer "Just text.\nMore text.\n"
    (latex-fold-subsections-sections)
    (should-not (latex-fold-subsections--overlays))))

(ert-deftest latex-fold-subsections-test-empty-buffer ()
  (latex-fold-subsections-test--with-buffer ""
    (latex-fold-subsections-subsubsections)
    (should-not (latex-fold-subsections--overlays))))

(ert-deftest latex-fold-subsections-test-point-preserved ()
  (latex-fold-subsections-test--with-buffer
      latex-fold-subsections-test--document
    (latex-fold-subsections-test--goto "\\section{Methods}")
    (let ((origin (point)))
      (latex-fold-subsections-subsections)
      (should (= origin (point))))))

;;; Show all

(ert-deftest latex-fold-subsections-test-show-all ()
  (latex-fold-subsections-test--with-buffer
      latex-fold-subsections-test--document
    (latex-fold-subsections-subsubsections)
    (latex-fold-subsections-show-all)
    (should-not (latex-fold-subsections--overlays))
    (should-not (memq t (mapcar (lambda (pos) (invisible-p pos))
                                (number-sequence (point-min)
                                                 (1- (point-max))))))))

;;; Toggle

(ert-deftest latex-fold-subsections-test-toggle-folds-section ()
  (latex-fold-subsections-test--with-buffer
      latex-fold-subsections-test--document
    (latex-fold-subsections-test--goto "\\section{Introduction}")
    (latex-fold-subsections-toggle)
    (should (= 1 (length (latex-fold-subsections--overlays))))
    (let ((lines (latex-fold-subsections-test--visible-lines)))
      (should-not (member "\\subsection{Background}" lines))
      (should (member "\\section{Methods}" lines))
      (should (member "\\subsection{Crystals}" lines)))))

(ert-deftest latex-fold-subsections-test-toggle-twice-restores ()
  (latex-fold-subsections-test--with-buffer
      latex-fold-subsections-test--document
    (latex-fold-subsections-test--goto "\\subsection{Background}")
    (latex-fold-subsections-toggle)
    (should (= 1 (length (latex-fold-subsections--overlays))))
    (latex-fold-subsections-toggle)
    (should-not (latex-fold-subsections--overlays))))

(ert-deftest latex-fold-subsections-test-toggle-subsection-scope ()
  "Folding a subsection hides its subsubsections and nothing more."
  (latex-fold-subsections-test--with-buffer
      latex-fold-subsections-test--document
    (latex-fold-subsections-test--goto "\\subsection{Background}")
    (latex-fold-subsections-toggle)
    (let ((lines (latex-fold-subsections-test--visible-lines)))
      (should-not (member "\\subsubsection{History}" lines))
      (should-not (member "Scope text." lines))
      (should (member "\\subsection[Short]{Motivation}" lines))
      (should (member "Intro text." lines)))))

(ert-deftest latex-fold-subsections-test-toggle-from-body ()
  "From body text, toggle folds the nearest heading above point."
  (latex-fold-subsections-test--with-buffer
      latex-fold-subsections-test--document
    (latex-fold-subsections-test--goto "History text.")
    (latex-fold-subsections-toggle)
    (let ((lines (latex-fold-subsections-test--visible-lines)))
      (should-not (member "History text." lines))
      (should (member "\\subsubsection{History}" lines))
      (should (member "\\subsubsection*{Scope}" lines)))))

(ert-deftest latex-fold-subsections-test-toggle-opens-one-fold ()
  (latex-fold-subsections-test--with-buffer
      latex-fold-subsections-test--document
    (latex-fold-subsections-sections)
    (latex-fold-subsections-test--goto "\\section{Methods}")
    (latex-fold-subsections-toggle)
    (should (= 2 (length (latex-fold-subsections--overlays))))
    (should (member "Crystal text."
                    (latex-fold-subsections-test--visible-lines)))))

(ert-deftest latex-fold-subsections-test-toggle-without-heading ()
  (latex-fold-subsections-test--with-buffer "Just text.\n"
    (should-error (latex-fold-subsections-toggle) :type 'user-error)))

;;; Navigation

(ert-deftest latex-fold-subsections-test-next-heading ()
  (latex-fold-subsections-test--with-buffer
      latex-fold-subsections-test--document
    (latex-fold-subsections-next-heading)
    (should (looking-at-p "\\\\section{Introduction}"))
    (latex-fold-subsections-next-heading)
    (should (looking-at-p "\\\\subsection{Background}"))))

(ert-deftest latex-fold-subsections-test-next-heading-skips-hidden ()
  (latex-fold-subsections-test--with-buffer
      latex-fold-subsections-test--document
    (latex-fold-subsections-sections)
    (latex-fold-subsections-test--goto "\\section{Introduction}")
    (latex-fold-subsections-next-heading)
    (should (looking-at-p "\\\\section{Methods}"))))

(ert-deftest latex-fold-subsections-test-previous-heading ()
  (latex-fold-subsections-test--with-buffer
      latex-fold-subsections-test--document
    (latex-fold-subsections-sections)
    (latex-fold-subsections-test--goto "\\section{Results}")
    (latex-fold-subsections-previous-heading)
    (should (looking-at-p "\\\\section{Methods}"))))

(ert-deftest latex-fold-subsections-test-navigation-at-limits ()
  (latex-fold-subsections-test--with-buffer
      latex-fold-subsections-test--document
    (let ((origin (point)))
      (latex-fold-subsections-previous-heading)
      (should (= origin (point))))
    (goto-char (point-max))
    (let ((origin (point)))
      (latex-fold-subsections-next-heading)
      (should (= origin (point))))))

;;; Minor mode, keymaps, and customization

(ert-deftest latex-fold-subsections-test-mode-off-removes-folds ()
  (latex-fold-subsections-test--with-buffer
      latex-fold-subsections-test--document
    (latex-fold-subsections-mode 1)
    (latex-fold-subsections-subsections)
    (should (latex-fold-subsections--overlays))
    (latex-fold-subsections-mode -1)
    (should-not (latex-fold-subsections--overlays))
    (should-not (member '(latex-fold-subsections . t)
                        buffer-invisibility-spec))))

(ert-deftest latex-fold-subsections-test-invisibility-spec-added-once ()
  (latex-fold-subsections-test--with-buffer
      latex-fold-subsections-test--document
    (latex-fold-subsections-sections)
    (latex-fold-subsections-subsections)
    (should (= 1 (cl-count '(latex-fold-subsections . t)
                           buffer-invisibility-spec :test #'equal)))))

(ert-deftest latex-fold-subsections-test-mode-map-is-empty ()
  "The package must not claim any key by default."
  (should (equal latex-fold-subsections-mode-map (make-sparse-keymap))))

(ert-deftest latex-fold-subsections-test-command-map ()
  (should (eq (lookup-key latex-fold-subsections-command-map "1")
              #'latex-fold-subsections-sections))
  (should (eq (lookup-key latex-fold-subsections-command-map "2")
              #'latex-fold-subsections-subsections))
  (should (eq (lookup-key latex-fold-subsections-command-map "3")
              #'latex-fold-subsections-subsubsections))
  (should (eq (lookup-key latex-fold-subsections-command-map "a")
              #'latex-fold-subsections-show-all))
  (should (eq (lookup-key latex-fold-subsections-command-map "t")
              #'latex-fold-subsections-toggle)))

(ert-deftest latex-fold-subsections-test-custom-stop-regexp ()
  (latex-fold-subsections-test--with-buffer
      "\\section{A}\ntext\n\\bibliography{global}\n\\end{document}\n"
    (let ((latex-fold-subsections-stop-regexp "^\\\\bibliography"))
      (latex-fold-subsections-sections)
      (should (member "\\bibliography{global}"
                      (latex-fold-subsections-test--visible-lines))))))

(ert-deftest latex-fold-subsections-test-custom-levels ()
  (latex-fold-subsections-test--with-buffer
      "\\section{A}\ntext\n\\paragraph{P}\nmore\n"
    (let ((latex-fold-subsections-levels
           (append latex-fold-subsections-levels '(("paragraph" . 4)))))
      (latex-fold-subsections--fold-to-level 4)
      (should (equal (latex-fold-subsections-test--visible-lines)
                     '("\\section{A}" "\\paragraph{P}"))))))

(ert-deftest latex-fold-subsections-test-isearch-opens-fold ()
  (latex-fold-subsections-test--with-buffer
      latex-fold-subsections-test--document
    (latex-fold-subsections-sections)
    (let ((ov (car (latex-fold-subsections--overlays))))
      (funcall (overlay-get ov 'isearch-open-invisible) ov)
      (should (= 2 (length (latex-fold-subsections--overlays)))))))

;;; Characterization tests
;;
;; These tests pin behavior that the tests above do not reach, so that
;; a refactoring cannot change it unnoticed.

(defmacro latex-fold-subsections-test--last-message (&rest body)
  "Run BODY and return the text of the last message it displayed, or nil."
  (declare (indent 0) (debug t))
  (let ((text (make-symbol "text")))
    `(let ((,text nil))
       (cl-letf (((symbol-function 'message)
                  (lambda (format-string &rest args)
                    (setq ,text (apply #'format format-string args)))))
         ,@body)
       ,text)))

(ert-deftest latex-fold-subsections-test-fold-extent ()
  "A fold runs from the end of the heading line to the end of the body.
The newline before the next visible line stays outside the fold."
  (latex-fold-subsections-test--with-buffer
      "\\section{A}\ntext\n\\section{B}\n"
    (latex-fold-subsections-sections)
    (let ((ov (car (latex-fold-subsections--overlays))))
      (should (= 12 (overlay-start ov)))
      (should (= 17 (overlay-end ov))))))

(ert-deftest latex-fold-subsections-test-fold-count ()
  (latex-fold-subsections-test--with-buffer
      latex-fold-subsections-test--document
    (should (= 3 (latex-fold-subsections--fold-to-level 1)))
    (should (= 5 (latex-fold-subsections--fold-to-level 2)))
    (should (= 7 (latex-fold-subsections--fold-to-level 3)))))

(ert-deftest latex-fold-subsections-test-report-plural ()
  (latex-fold-subsections-test--with-buffer
      latex-fold-subsections-test--document
    (should (equal (latex-fold-subsections-test--last-message
                     (latex-fold-subsections-sections))
                   "Folded 3 blocks; headings are shown down to \\section"))
    (should (equal (latex-fold-subsections-test--last-message
                     (latex-fold-subsections-subsections))
                   "Folded 5 blocks; headings are shown down to \\subsection"))
    (should (equal (latex-fold-subsections-test--last-message
                     (latex-fold-subsections-subsubsections))
                   (concat "Folded 7 blocks; headings are shown down to "
                           "\\subsubsection")))))

(ert-deftest latex-fold-subsections-test-report-singular ()
  (latex-fold-subsections-test--with-buffer "\\section{A}\ntext\n"
    (should (equal (latex-fold-subsections-test--last-message
                     (latex-fold-subsections-sections))
                   "Folded 1 block; headings are shown down to \\section"))))

(ert-deftest latex-fold-subsections-test-part-stays-visible ()
  (latex-fold-subsections-test--with-buffer
      "\\part{One}\nA\n\\section{S1}\nB\n\\part{Two}\nC\n"
    (latex-fold-subsections-sections)
    (should (equal (latex-fold-subsections-test--visible-lines)
                   '("\\part{One}" "\\section{S1}" "\\part{Two}")))))

(ert-deftest latex-fold-subsections-test-indented-heading ()
  (latex-fold-subsections-test--with-buffer "  \t\\section {A}\n"
    (should (= 1 (latex-fold-subsections--level-at-point)))))

(ert-deftest latex-fold-subsections-test-toggle-inside-fold ()
  "With point inside a fold, toggle removes that fold."
  (latex-fold-subsections-test--with-buffer
      latex-fold-subsections-test--document
    (latex-fold-subsections-sections)
    (latex-fold-subsections-test--goto "Background text.")
    (should (invisible-p (point)))
    (latex-fold-subsections-toggle)
    (should (= 2 (length (latex-fold-subsections--overlays))))
    (should-not (invisible-p (point)))))

(ert-deftest latex-fold-subsections-test-toggle-preserves-point ()
  (latex-fold-subsections-test--with-buffer
      latex-fold-subsections-test--document
    (latex-fold-subsections-test--goto "History text.")
    (forward-char 3)
    (let ((origin (point)))
      (latex-fold-subsections-toggle)
      (should (= origin (point))))))

(ert-deftest latex-fold-subsections-test-next-heading-from-mid-line ()
  "From inside a heading line, the next heading is the one below."
  (latex-fold-subsections-test--with-buffer
      latex-fold-subsections-test--document
    (latex-fold-subsections-test--goto "\\section{Introduction}")
    (forward-char 4)
    (latex-fold-subsections-next-heading)
    (should (looking-at-p "\\\\subsection{Background}"))))

(ert-deftest latex-fold-subsections-test-previous-heading-from-mid-line ()
  "From inside a heading line, the previous heading is the one above."
  (latex-fold-subsections-test--with-buffer
      latex-fold-subsections-test--document
    (latex-fold-subsections-test--goto "\\subsection{Background}")
    (forward-char 4)
    (latex-fold-subsections-previous-heading)
    (should (looking-at-p "\\\\section{Introduction}"))))

(ert-deftest latex-fold-subsections-test-previous-heading-skips-hidden ()
  (latex-fold-subsections-test--with-buffer
      latex-fold-subsections-test--document
    (latex-fold-subsections-sections)
    (latex-fold-subsections-test--goto "\\section{Methods}")
    (latex-fold-subsections-previous-heading)
    (should (looking-at-p "\\\\section{Introduction}"))))

(ert-deftest latex-fold-subsections-test-navigation-messages ()
  (latex-fold-subsections-test--with-buffer
      latex-fold-subsections-test--document
    (should (equal (latex-fold-subsections-test--last-message
                     (latex-fold-subsections-previous-heading))
                   "No previous heading"))
    (goto-char (point-max))
    (should (equal (latex-fold-subsections-test--last-message
                     (latex-fold-subsections-next-heading))
                   "No next heading"))
    (latex-fold-subsections-test--goto "\\section{Methods}")
    (should-not (latex-fold-subsections-test--last-message
                  (latex-fold-subsections-next-heading)))))

(ert-deftest latex-fold-subsections-test-command-map-navigation-keys ()
  (should (eq (lookup-key latex-fold-subsections-command-map "n")
              #'latex-fold-subsections-next-heading))
  (should (eq (lookup-key latex-fold-subsections-command-map "p")
              #'latex-fold-subsections-previous-heading)))

(ert-deftest latex-fold-subsections-test-command-map-is-a-prefix-command ()
  "The symbol can be bound to a key because its function cell holds the map."
  (should (eq (symbol-function 'latex-fold-subsections-command-map)
              latex-fold-subsections-command-map)))

(ert-deftest latex-fold-subsections-test-folds-survive-narrowing ()
  "Folds outside a narrowed region are removed by show-all."
  (latex-fold-subsections-test--with-buffer
      latex-fold-subsections-test--document
    (latex-fold-subsections-sections)
    (latex-fold-subsections-test--goto "\\section{Results}")
    (narrow-to-region (point) (point-max))
    (latex-fold-subsections-show-all)
    (widen)
    (should-not (latex-fold-subsections--overlays))))

(ert-deftest latex-fold-subsections-test-existing-invisibility-spec-kept ()
  "Folding adds to a list-valued invisibility spec without replacing it."
  (latex-fold-subsections-test--with-buffer
      latex-fold-subsections-test--document
    (setq buffer-invisibility-spec '((outline . t)))
    (latex-fold-subsections-sections)
    (should (member '(outline . t) buffer-invisibility-spec))
    (should (member '(latex-fold-subsections . t) buffer-invisibility-spec))))

(provide 'latex-fold-subsections-test)

;;; latex-fold-subsections-test.el ends here
