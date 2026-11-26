# Makefile for latex-fold-subsections

EMACS ?= emacs
PACKAGE = latex-fold-subsections
SRC = $(PACKAGE).el
TEST = $(PACKAGE)-test.el

.PHONY: all test compile checkdoc lint clean help

all: compile test

# Run the ERT test suite.
test:
	$(EMACS) -Q -batch -L . -l ert -l cl-lib -l $(TEST) \
		-f ert-run-tests-batch-and-exit

# Byte-compile with warnings treated as errors.
compile:
	$(EMACS) -Q -batch -L . \
		--eval '(setq byte-compile-error-on-warn t)' \
		-f batch-byte-compile $(SRC)

# Check the docstrings and the commentary.
checkdoc:
	$(EMACS) -Q -batch --eval '(checkdoc-file "$(SRC)")'

# Run package-lint. This target installs package-lint from MELPA when it is missing.
lint:
	$(EMACS) -Q -batch \
		--eval "(progn (require 'package) (add-to-list 'package-archives '(\"melpa\" . \"https://melpa.org/packages/\") t) (package-initialize) (unless (package-installed-p 'package-lint) (package-refresh-contents) (package-install 'package-lint)))" \
		-f package-lint-batch-and-exit $(SRC)

clean:
	rm -f *.elc

help:
	@echo "make test      Run the ERT tests"
	@echo "make compile   Byte-compile; warnings are errors"
	@echo "make checkdoc  Check the docstrings"
	@echo "make lint      Run package-lint"
	@echo "make clean     Remove the compiled files"
