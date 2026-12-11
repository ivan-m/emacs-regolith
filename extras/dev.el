;; -*- lexical-binding: t; -*-

;;; ░█▀▀░█▄█░█▀█░█▀▀░█▀▀░░░█▀▄░█▀▀░█▀▀░█▀█░█░░░▀█▀░▀█▀░█░█
;;; ░█▀▀░█░█░█▀█░█░░░▀▀█░░░█▀▄░█▀▀░█░█░█░█░█░░░░█░░░█░░█▀█
;;; ░▀▀▀░▀░▀░▀░▀░▀▀▀░▀▀▀░░░▀░▀░▀▀▀░▀▀▀░▀▀▀░▀▀▀░▀▀▀░░▀░░▀░▀
;;;
;;; Software development.

;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;
;;;
;;;   Basic/inbuilt values
;;;
;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;

(add-hook 'prog-mode-hook 'display-line-numbers-mode)

(add-hook 'after-save-hook 'executable-make-buffer-file-executable-if-script-p)

(use-package subword
  :ensure nil
  :commands subword-mode
  :delight subword-mode
  :hook
  ((prog-mode . subword-mode)))

(use-package auto-highlight-symbol
  :ensure t
  :custom
  (ahs-case-fold-search nil)
  ;; Allow trailing '
  (ahs-include "^[0-9A-Za-z/_.,:;*+=&%|$#@!^?-]+'?$")
  :delight auto-highlight-symbol-mode
  :config
  ;; Overlaps with a lot of the existing ones, but that's OK.
  ;;
  ;; text-mode is already there.
  (add-to-list 'ahs-modes 'prog-mode)
  ;; Should this only be enabled for prog-mode and not text-mode?
  (global-auto-highlight-symbol-mode 1))

(use-package hl-todo
  :ensure t
  :delight hl-todo-mode
  :hook
  ((prog-mode . hl-todo-mode)))

(use-package indent-bars
  :ensure t
  :custom
  (indent-bars-treesit-support t)
  ;; Avoid issues with trailing whitespaces being shown
  (indent-bars-display-on-blank-lines nil)
  :hook
  ((prog-mode . indent-bars-mode)))

;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;
;;;
;;;   Built-in config for developers
;;;
;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;

;; Don't actually want this installed, just as a nice place to
;; configure these settings.
(use-package treesit
  :ensure nil
  :custom
  (treesit-font-lock-level 4 "Recommended by nix-ts-mode")

  ;; Tell Emacs to prefer the treesitter mode
  ;; You'll want to run the command `M-x treesit-install-language-grammar' before editing.

  (major-mode-remap-alist
   '((yaml-mode . yaml-ts-mode)
     (bash-mode . bash-ts-mode)
     (js2-mode . js-ts-mode)
     (typescript-mode . typescript-ts-mode)
     (json-mode . json-ts-mode)
     (css-mode . css-ts-mode)
     (python-mode . python-ts-mode)
     (nix-mode . nix-ts-mode)))
  )

(use-package treesit-auto
  :ensure t
  :commands
  global-treesit-auto-mode
  :custom
  (treesit-auto-install 'prompt)
  :config
  (treesit-auto-add-to-auto-mode-alist 'all)
  (global-treesit-auto-mode +1))

;; See also https://karthinks.com/software/even-more-batteries-included-with-emacs/#compare-windows--m-x-compare-windows
(use-package ediff
  :ensure nil
  :custom
  (ediff-split-window-function 'split-window-horizontally)
  (ediff-window-setup-function 'ediff-setup-windows-plain))

(use-package prog-mode
  :ensure nil)
;; :hook
;; ;; Auto parenthesis matching
;; ((prog-mode . electric-pair-mode)))

(use-package rainbow-delimiters
  :ensure t
  :hook
  ((prog-mode . rainbow-delimiters-mode)))

(use-package project
  :ensure nil
  :custom
  ;; If within a git repo with submodules, treat the submodules as
  ;; part of the top-level project.  But once in the submodule, treat
  ;; it as its own project.
  (project-vc-merge-submodules t)

  ;; Optimize file search caching for large monorepos/submodule trees.
  (project-vc-extra-files-cache t)

  ;; Keep the known-projects list out of the top-level directory.
  (project-list-file (regolith/no-littering-var-file "projects"))

  ;; Default interactive modeline
  (project-mode-line 'non-remote)
  ;; requires Emacs 31 to function properly; with Emacs 30 it acts as 't'.

  :config
  ;; Don't know if we need to do this or if the vc backend is smart
  ;; enough.
  ;; (add-to-list 'project-vc-root-markers ".git")

  ;; Define an explicit git-grep variant
  (defun regolith/project-git-grep ()
    "Force project-find-regexp to use git grep, bypassing ripgrep."
    (interactive)
    (let ((xref-search-program 'grep))
      (call-interactively #'project-find-regexp)))

  :bind-keymap
  ;; I'm used to this keybinding with projectile, so keeping it.
  ;; (Inherits native keys: f, b, g, r)
  ("C-c p" . project-prefix-map)

  :bind
  ;; 6. Map the two different keys into your project-prefix-map
  (:map project-prefix-map
        ;; ("g" . project-find-regexp)      ; Default (Uses fast ripgrep if available)
        ("s" . eat-project)
        ("G" . regolith/project-git-grep)))    ; Explicit (Forces git grep)

(use-package xref
  :ensure nil
  :custom
  ;; Dynamic Search Engine Selection
  ;; Evaluates at loading phase to select ripgrep or fallback grep (which includes git grep).
  (xref-search-program (if (executable-find "rg") 'ripgrep 'grep))

  ;; Open search results inside the current window layout rather than
  ;; jumping your focus or popping up aggressive side panes.
  ;;
  ;; TODO: check if the original version was fine.
  ;; (xref-show-xrefs-function #'xref-show-definitions-buffer)

  ;; Instantly update the adjacent window with a temporary file preview
  ;; the moment your cursor travels up or down the static result list.
  ;;
  ;; Use n/p to traverse the list, not arrow keys (n/p are per-match,
  ;; arrows are per line).
  (xref-auto-jump-to-first-xref 'show)

  :init
  (defun regolith/xref-buffer-setup ()
    ;; Collapse multiple file headers via 'outline-minor-mode' (Emacs 29+)
    ;; This lets you press TAB on file names to collapse them like an Org file.
    (outline-minor-mode +1)

    ;; Help-quick style reminder bar injected into the top header line
    (setq header-line-format
          (propertize
           "  [n/p]: Next/Prev  │  [o]: Preview Match  │  [Enter]: Go to File  │  [r]: Replace  │  [g]: Refresh  │  [q]: Quit  "
           'face 'info-menu-header)))

  :hook
  (xref-after-update-hook . regolith/xref-buffer-setup)

  :bind
  ;; Declarative Xref Local Map Overrides
  (:map xref--xref-buffer-mode-map
        ("o" . xref-show-location-at-point)  ; Ergonomic one-key previewing
        ("TAB" . outline-cycle)              ; Overrides dangerous default to always fold text
        ("<tab>" . outline-cycle)))          ; Catch terminal/GUI variants to ensure folding

;; Not sure I like the behaviour of consult-ripgrep, etc. with the
;; live previews, so for now use the native project ones.
;; (use-package consult
;;   :ensure t ;; but should already have it
;;   :after project
;;   :init
;;   ;; 4. ISOLATE PREVIEWS TO THE OTHER WINDOW
;;   ;; This ensures that when consult-ripgrep previews files, it leaves your
;;   ;; original window alone and forces the candidate preview into the adjacent pane.
;;   (add-hook 'consult-preview-allowed-hooks
;;             (lambda ()
;;               (setq-local switch-to-buffer-obey-display-actions t)
;;               (setq-local display-buffer-overriding-action
;;                           '(display-buffer-use-some-window (inhibit-same-window . t)))))

;;   :bind
;;   (:map project-prefix-map
;;         ("f" . project-find-file)
;;         ("b" . consult-project-buffer)

;;         ;; 4. DYNAMIC FALLBACK SEARCH BINDING
;;         ;; Checks if ripgrep (rg) is installed on the system path.
;;         ;; If true, uses consult-ripgrep. If false, falls back to consult-git-grep.
;;         ("g" . (lambda ()
;;                  (interactive)
;;                  (if (executable-find "rg")
;;                      (call-interactively #'consult-ripgrep)
;;                    (call-interactively #'consult-git-grep))))))

(use-package imenu
  :ensure nil
  :custom
  (imenu-auto-rescan t)
  :config
  ;; from http://www.emacswiki.org/cgi-bin/wiki/ImenuMode
  (defun regolith/try-to-add-imenu ()
    (condition-case nil (imenu-add-menubar-index) (error nil)))
  :after consult
  :bind (("C-c i" . consult-imenu))
  :hook
  ((prog-mode . regolith/try-to-add-imenu)))

;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;
;;;
;;;   Version Control
;;;
;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;

;; Consider doing something with
;; https://karthinks.com/software/even-more-batteries-included-with-emacs/#highlight-buffer-changes--m-x-highlight-changes-mode
;; to see what isn't saved.

;; Magit: best Git client to ever exist
(use-package magit
  :ensure t

  :custom
  ;; We should only pick one of global and magit-specific auto revert.
  (magit-auto-revert-mode (not global-auto-revert-mode))
  (auto-revert-buffer-list-filter 'magit-auto-revert-repository-buffer-p)
  (magit-delete-by-moving-to-trash nil)
  (magit-diff-refine-hunk t)

  ;; Defaults seem to be from 'magit-module-sections-hook'
  (magit-section-initial-visibility-alist
   '((untracked . show)
     (unstaged . show)
     (staged . show)
     (stashes . show)
     (unpushed . show)
     (unpulled . show)))

  :config
  ;; Safely update specific values without overwriting the rest of the list
  (dolist (val '((magit-fetch "--prune" "--all")
                 (magit-cherry-pick "-x")
                 (magit-push "--follow-tags")))
    (setq transient-values (assq-delete-all (car val) transient-values))
    (push val transient-values))

  :bind (("C-x g" . magit-status)))

(use-package magit
  :ensure nil ;; Already installed
  :if (system-type-is-gnu)

  :init
  (defun regolith/magit-refresh-local-status-on-save ()
    "Refresh the `magit-status' buffer when a local file is saved.
This function safely ignores remote files handled via TRAMP to
prevent network latency issues."
    (when (and (fboundp 'magit-after-save-refresh-status)
               (not (file-remote-p (or buffer-file-name default-directory))))
      (magit-after-save-refresh-status)))

  :hook
  (after-save . regolith/magit-refresh-local-status-on-save))

(use-package git-gutter-fringe
  :ensure t
  :custom
  (git-gutter-fr:side 'right-fringe)
  :delight git-gutter-mode
  :config
  (global-git-gutter-mode 1))

;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;
;;;
;;;   Common file types
;;;
;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;

;; TODO: look at changing this to flymake
;;
;; See this for some ideas:
;; https://magnus.therning.org/2026-01-25-more-on-the-switch-to-eglot.html
(use-package flycheck
  :ensure t
  :custom
  ;; These help with responsiveness
  (flycheck-check-syntax-automatically '(save))
  (flycheck-display-errors-delay 0.3)
  :commands
  flycheck-mode)

(use-package flycheck-color-mode-line
  :ensure t
  :after flycheck
  :hook
  ((flycheck-mode . flycheck-color-mode-line-mode)))

(use-package csv-mode
  :ensure t
  :mode
  "\\.csv\'")

(use-package yaml-ts-mode
  :ensure nil
  :mode "\\.ya?ml\\'")
;; Don't know if I need this yet.
;; :hook
;; ((yaml-ts-mode . (lambda ()
;;                    (electric-indent-local-mode -1)))))

(use-package json-ts-mode
  :ensure nil
  :mode "\\.json\\'")

(use-package nix-ts-mode
  :ensure t
  :mode "\\.nix\\'")

;; Currently not on MELPA.
;; (use-package ivy-nixos-options
;;   :ensure t
;;   :commands ivy-nixos-options)

(use-package haskell-mode
  :ensure t
  :diminish
  haskell-doc-mode
  :custom
  (haskell-completing-read-function 'completing-read)
  :hook
  ((haskell-mode . haskell-decl-scan-mode)
   (haskell-mode . haskell-doc-mode))
  :config
  ;; Don't use interactive functionality
  (remove-hook 'haskell-mode-hook 'interactive-haskell-mode)
  ;; Remove the entire C-c prefix map so global and minor-mode (Eglot) keys shine through
  (keymap-unset haskell-mode-map "C-c" 'remove)
  :mode
  ("\\.hs\\'" . haskell-mode)
  ("\\.lhs\\'" . literate-haskell-mode))

;; Enable cabal-mode for .cabal files
(use-package cabal-mode
  :ensure t
  :mode "\\.cabal\\'")

(use-package dhall-mode
  :ensure t
  :mode "\\.dhall\\'")

(use-package pulse
  :ensure nil
  :config
  (defun regolith/pulse-entire-buffer ()
    "Highlight the current buffer to emphasise it."
    (with-current-buffer (current-buffer)
      (pulse-momentary-highlight-region (point-min) (point-max)))))

(use-package js
  :ensure nil
  :custom
  ;; Don't actually write JS code, so not sure if it's good to have
  ;; this hard-coded here... but I want it like this for restclient
  ;; and json.
  (js-indent-level 2))

(use-package restclient
  :ensure t
  :custom
  (restclient-enable-eval t)
  (restclient-results-in-view-mode nil)
  :mode
  ("\\.http\\'" . restclient-mode)
  ("\\.rest\\'" . restclient-mode)

  ;; Note: consider overriding 'restclient-content-type-modes' to have
  ;; 'application/JSON' map to 'json-ts-mode' as it supports comments
  ;; but also highlights keys differently from other Strings.
  ;;
  ;; However, it might have a performance impact.

  :config
  (defun regolith/restclient-mode-hook ()
    "Ensure we have nice indentation of JSON"
    ;; Does this need to require 'js' first?
    (setq-local indent-line-function 'js-indent-line))

  :hook
  ((restclient-mode . rainbow-delimiters-mode)
   (restclient-mode . regolith/restclient-mode-hook)
   (restclient-response-loaded . regolith/pulse-entire-buffer)))

(use-package restclient
  :ensure t
  :after
  tempel ;; Already after cape
  :hook
  ;; restclient is derived from fundamental, not prog-mode, so need to
  ;; add this again.
  (restclient-mode . tempel-setup-capf))

(use-package jq-mode
  :ensure t
  :mode
  "\\.jq$")

;; This requires restclient-results-in-view-mode to be nil, which is
;; the default in this config.
(use-package restclient-jq
  :ensure t
  :after
  restclient
  :demand t ;; Load as soon as restclient does
  :bind (:map restclient-mode-map
              ("C-c C-j" . restclient-jq-interactive-result)))

;; company-restclient is not amenable to wrapping by
;; cape-company-to-capf, so we create our own completion-at-point
;; function using cape.
;;
;; TODO: content type header values and variable names (latter
;; semi-covered by dabbrev).
(use-package know-your-http-well
  :ensure t
  :config
  (defun mantle/http--get-notes (cand alist)
    "Extract documentation list for CAND from ALIST using case-insensitive match."
    (cadr (assoc-string cand alist t)))

  (defun mantle/http--adjust-case (typed inserted)
    "Adjust INSERTED string to match the case style of TYPED."
    (cond
     ((string-equal typed (upcase typed))
      (upcase inserted))
     ((string-equal typed (capitalize typed))
      (capitalize inserted))
     (t (downcase inserted))))

  (defun mantle/http--make-completion-table (alist typed)
    "Return a completion table for ALIST with candidates formatted to match TYPED casing."
    (let ((cands (mapcar (lambda (key) (mantle/http--adjust-case typed key))
                         (mapcar #'car alist))))
      (lambda (string pred action)
        (let ((completion-ignore-case t))
          (if (eq action 'metadata)
              `(metadata
                (category . http-well)
                (annotation-function
                 . ,(lambda (cand)
                      (when-let ((notes (mantle/http--get-notes cand alist)))
                        (concat " — " (car notes))))))
            (complete-with-action action cands string pred))))))

  (defun mantle/http--make-capf (alist-var kind prefix-re interactive)
    "Return or invoke a Capf for ALIST-VAR with KIND annotation and PREFIX-RE filter."
    (let ((capf (lambda ()
                  (when (or (not prefix-re)
                            (looking-back prefix-re (line-beginning-position)))
                    (let* ((bounds (or (bounds-of-thing-at-point 'symbol)
                                       (cons (point) (point))))
                           (start (car bounds))
                           (end (cdr bounds))
                           (typed (buffer-substring-no-properties start end))
                           (alist (symbol-value alist-var)))
                      (list start end
                            (mantle/http--make-completion-table alist typed)
                            :exclusive 'no
                            :company-kind (lambda (_) kind)
                            :company-doc-buffer
                            (lambda (cand)
                              (when-let ((notes (mantle/http--get-notes cand alist)))
                                (with-current-buffer (get-buffer-create " *mantle/http-doc*")
                                  (erase-buffer)
                                  (insert (string-join notes "\n\n"))
                                  (current-buffer))))))))))
      (if interactive
          (cape-interactive capf)
        (funcall capf))))

  (defun mantle/http-headers-capf (&optional interactive)
    "Capf for HTTP headers."
    (interactive (list t))
    (mantle/http--make-capf 'http-headers 'property "^[a-zA-Z0-9-]*$" interactive))

  (defun mantle/http-methods-capf (&optional interactive)
    "Capf for HTTP methods."
    (interactive (list t))
    (mantle/http--make-capf 'http-methods 'function "^[a-zA-Z]*$" interactive))

  (defun mantle/http-status-capf (&optional interactive)
    "Capf for HTTP status codes."
    (interactive (list t))
    (mantle/http--make-capf 'http-status 'enum-member "^[0-9]*$" interactive))

  ;; Combined super Capf strictly for know-your-http-well
  (defalias 'mantle/http-super-capf
    (cape-capf-super
     #'mantle/http-headers-capf
     #'mantle/http-methods-capf
     #'mantle/http-status-capf))

  (defun mantle/http-setup-completion ()
    "Setup HTTP completion at point for restclient-mode buffers."
    (add-hook 'completion-at-point-functions
              #'mantle/http-super-capf nil t))

  ;; (0 -1) means append end of the 0th row
  (transient-append-suffix 'regolith/mantle '(0 -1)
    '["HTTP & Web"
      ("H" "HTTP Headers" mantle/http-headers-capf)
      ("M" "HTTP Methods" mantle/http-methods-capf)
      ("S" "HTTP Status Codes" mantle/http-status-capf)])

  :hook
  (restclient-mode . mantle/http-setup-completion))

;; See also the counsel-jq package; the restclient jq support is
;; probably similar enough I don't need it though.

;; jq-format might be useful with the reformatter package

(use-package goto-chg
  :ensure t
  :bind (("C->" . goto-last-change)
         ("C-<" . goto-last-change-reverse)))

;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;
;;;
;;;   Eglot, the built-in LSP client for Emacs
;;;
;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;

;; Helpful resources:
;;
;;  - https://www.masteringemacs.org/article/seamlessly-merge-multiple-documentation-sources-eldoc

(use-package eglot
  :ensure nil

  :custom
  (eglot-send-changes-idle-time 0.1)
  (eglot-extend-to-xref t)              ; activate Eglot in referenced non-project files
  (eglot-autoshutdown t)                ; automatically shutdown server when last buffer is closed

  :config
  (defvar-local regolith/eglot-disabled nil
    "Non-nil disables Eglot in this buffer.
For example, set ((nil . ((regolith/eglot-disabled . t)))) in
.dir-locals.el to disable Eglot throughout a directory.")
  (put 'regolith/eglot-disabled 'safe-local-variable #'booleanp)

  (defvar-local regolith/eglot-local-variables-ready nil
    "Non-nil after local variables have been applied in this buffer.")

  (defun regolith/eglot-server-available-p ()
    "Return non-nil if the configured Eglot server executable is available."
    ;; Use Eglot's private resolver to respect derived modes and contact functions.
    (when (cdr (eglot--lookup-mode major-mode))
      (let* ((contact
              (condition-case err
                  (nth 3 (eglot--guess-contact))
                (error
                 ;; `eglot-alternatives' signals an ordinary error when none
                 ;; of its programs exist, rather than returning nil.
                 (unless (and (eq (car err) 'error)
                              (stringp (cadr err))
                              (string-match-p
                               "\\`None of .* are valid executables\\'"
                               (cadr err)))
                   (message "Eglot server lookup failed: %s"
                            (error-message-string err)))
                 nil)))
             (program (and (consp contact)
                           (stringp (car contact))
                           ;; A host and port are not a program to execute.
                           (not (numberp (cadr contact)))
                           (car contact))))
        (and program (executable-find program (file-remote-p default-directory))))))

  (defun regolith/eglot-clear-ensure-pending ()
    "Allow another automatic Eglot startup attempt."
    (remove-hook 'post-command-hook #'regolith/eglot-clear-ensure-pending t))

  (defun regolith/eglot-ensure-if-available ()
    "Start Eglot after local variables and the buffer environment are ready."
    (when (and buffer-file-name
               regolith/eglot-local-variables-ready
               (not regolith/eglot-disabled)
               (not (memq #'regolith/eglot-clear-ensure-pending post-command-hook))
               (not (eglot-managed-p))
               (not (and (bound-and-true-p envrc-mode)
                         (or envrc--running
                             (memq envrc--status '(error denied)))))
               (regolith/eglot-server-available-p))
      (eglot-ensure)
      (add-hook 'post-command-hook #'regolith/eglot-clear-ensure-pending 'append t)))

  (defun regolith/eglot-after-local-variables ()
    "Try Eglot after directory and file local variables have been applied."
    (setq regolith/eglot-local-variables-ready t)
    (when (and regolith/eglot-disabled (eglot-managed-p))
      (eglot--signal-textDocument/didClose)
      (eglot--managed-mode -1))
    ;; Globalized envrc starts after local variables during mode setup.
    (unless (and (bound-and-true-p envrc-global-mode)
                 (not (bound-and-true-p envrc-mode)))
      (regolith/eglot-ensure-if-available)))

  ;; Eglot can attach an existing project server without calling `eglot-ensure'.
  ;;
  ;; This can occur when you start a server in a buffer, then it might
  ;; try to attach to other buffers in the same project even if we
  ;; didn't call `eglot-ensure' in those buffers.
  (defun regolith/eglot-activate-unless-disabled (activate &rest args)
    "Call ACTIVATE with ARGS unless Eglot is disabled in this buffer."
    (unless regolith/eglot-disabled
      (apply activate args)))
  (advice-add 'eglot--maybe-activate-editing-mode :around
              #'regolith/eglot-activate-unless-disabled)

  (defun regolith/eglot-setup ()
    "Arrange automatic Eglot startup for this programming buffer."
    (add-hook 'hack-local-variables-hook #'regolith/eglot-after-local-variables
              'append t)
    (add-hook 'after-change-major-mode-hook #'regolith/eglot-ensure-if-available
              'append t))
  (add-hook 'prog-mode-hook #'regolith/eglot-setup)

  (defun regolith/eglot-after-envrc-apply (buffer result)
    "Try Eglot in BUFFER after envrc finishes applying RESULT."
    (unless (eq result 'running)
      (when (buffer-live-p buffer)
        (with-current-buffer buffer
          (regolith/eglot-ensure-if-available)))))

  ;; Envrc has no environment-updated hook.  This relies on its private API;
  ;; https://blog.tjll.net/asynchronous-emacs-direnv-devshells/
  (with-eval-after-load 'envrc
    (advice-add 'envrc--apply :after #'regolith/eglot-after-envrc-apply))

  (fset #'jsonrpc--log-event #'ignore)  ; massive perf boost---don't log every event
  ;; Sometimes you need to tell Eglot where to find the language server
  ;; (add-to-list 'eglot-server-programs
  ;;              '(haskell-mode . ("haskell-language-server-wrapper" "--lsp")))
  )

;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;
;;;
;;;   Shells/terminals
;;;
;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;

(use-package eshell
  :init
  (defun bedrock/setup-eshell ()
    ;; Something funny is going on with how Eshell sets up its keymaps; this is
    ;; a work-around to make C-r bound in the keymap
    (keymap-set eshell-mode-map "C-r" 'consult-history))
  :hook ((eshell-mode . bedrock/setup-eshell)))

;; Eat: Emulate A Terminal
(use-package eat
  :ensure t
  :custom
  (eat-term-name "xterm")
  :config
  (eat-eshell-mode)                     ; use Eat to handle term codes in program output
  (eat-eshell-visual-command-mode))     ; commands like less will be handled by Eat

;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;
;;;
;;;   Code formatting
;;;
;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;

;; Async formatting run on after-save-hook.
(use-package apheleia
  :ensure t
  :if (system-type-is-gnu)
  :custom
  (apheleia-mode-lighter " ⌘")
  :config
  ;; nixfmt no longer accepts stdin by default
  (setf (alist-get 'nixfmt apheleia-formatters)
        '("nixfmt" "-"))
  ;; Allow overriding the formatters and mode-alist in local variables, so that
  ;; we can have project-specific formatters.
  (put 'apheleia-formatters 'safe-local-variable #'listp)
  (put 'apheleia-mode-alist 'safe-local-variable #'listp)
  (apheleia-global-mode +1))

;; How to configure a project-specific formatter for Haskell using apheleia:
;;
;; path/to/project/.dir-locals.el
;; ((haskell-ts-mode
;;   . ((apheleia-formatters
;;       . ((my-haskell-formatter
;;              ;; apheleia-from-project-root is a shell script that comes with aphelelia to help run everything from the specified path
;;           . ("apheleia-from-project-root" ".git" "bin/my-formatter.sh" filepath))))))
;;  ("src"
;;   . ((haskell-ts-mode
;;       . ((apheleia-formatter . my-haskell-formatter)))))
;;  ("upstream"
;;   . ((haskell-ts-mode
;;       . ((apheleia-mode . nil))))))

;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;
;;;
;;;   Direnv
;;;
;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;

(use-package envrc
  :ensure t
  :custom
  ;; Be asynchronous to avoid blocking Emacs when evaluating Nix
  ;; expressions in .envrc files.
  (envrc-async t)
  :bind
  (:map envrc-mode-map
        ("C-c e" . envrc-command-map))
  :hook
  ;; Ensure it evaluates last, so that it can pick up any changes made by other hooks.
  (after-init . envrc-global-mode))

;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;
;;;
;;;   AI
;;;
;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;

(use-package copilot
  :ensure t
  ;;:after
  ;;(embark project) ;; Internally depends upon project
  :defer 60 ;; Wait 60 seconds before starting copilot, to avoid it being too aggressive in some cases.
  :init
  (defun regolith/copilot-enable-maybe ()
    "Enable `copilot-mode' unless current buffer is `*scratch*'."
    (unless (string-equal (buffer-name) "*scratch*")
      (copilot-mode 1)))

  (defun regolith/copilot-nes-enable-maybe ()
    "Enable `copilot-nes-mode' unless current buffer is `*scratch*'."
    (unless (string-equal (buffer-name) "*scratch*")
      (copilot-nes-mode 1)))

  :delight
  copilot-mode
  copilot-nes-mode
  :custom
  ;; https://github.com/copilot-emacs/copilot.el/issues/473
  (copilot-chat-model "auto")

  (copilot-indent-offset-warning-disable t)
  (copilot-chat-enable-semantic-search t)

  ;; To change to GitHub enterprise:
  ;; (copilot-lsp-settings '(:github-enterprise (:uri "https://example2.ghe.com")))

  :bind
  (:map copilot-mode-map
        ("C-c c" . copilot-menu))

  :hook
  (prog-mode . regolith/copilot-enable-maybe)
  (prog-mode . regolith/copilot-nes-enable-maybe)

  :config
  (push 'embark--ignore-target
        (alist-get 'copilot-chat-send-region embark-target-injection-hooks))
  ;; This used to be embark-consult-search-map so we might want to change this
  (keymap-set embark-region-map "c" #'copilot-chat-send-region))
;; Run copilot-install-server if there are issues, but this doesn't use the system-installed one!

(use-package copilot-chat
  :ensure nil
  :after copilot
  :custom
  (copilot-chat-frontend 'markdown)
  ;; This is the default, just emphasising as 'org doesn't have good
  ;; syntax highlighting for code blocks.

  ;; Keep the package's status line.
  (copilot-chat-show-status-header t)

  :bind
  (:map copilot-chat-mode-map
        ("C-c c" . copilot-menu))
  :config
  (defface regolith/copilot-chat-you-face
    '((t :inherit (diff-removed bold) :height 1.15))
    "Face for `You:` prompt labels.")

  (defface regolith/copilot-chat-assistant-face
    '((t :inherit (diff-added bold) :height 1.15))
    "Face for `Copilot:` prompt labels.")
  (defun regolith/copilot-chat-speaker-highlighting ()
    "Emphasise speaker labels in `copilot-chat-mode`."
    (font-lock-add-keywords
     nil
     '(("^\\(You:\\)" 1 'regolith/copilot-chat-you-face prepend)
       ("^\\(Copilot:\\)" 1 'regolith/copilot-chat-assistant-face prepend))
     'append))

  :hook
  (copilot-chat-mode . regolith/copilot-chat-speaker-highlighting))

(use-package agent-shell
  :ensure t
  :demand t
  :after transient
  :init
  (require 'cl-lib)
  (defun regolith/agent-shell-new-with-purpose (start &rest args)
    "Prompt for a purpose before calling START to create a new agent shell.
An empty purpose keeps `agent-shell' buffer naming unchanged."
    (let ((purpose (read-string "Session purpose (RET for default): ")))
      (if (string-empty-p purpose)
          (apply start args)
        (let* ((original-format agent-shell-buffer-name-format)
               (agent-shell-buffer-name-format
                (lambda (agent-name _project-name)
                  (if (functionp original-format)
                      (funcall original-format agent-name purpose)
                    (let ((agent-shell-buffer-name-format original-format))
                      (agent-shell--format-buffer-name agent-name purpose))))))
          (apply start args)))))
  :custom
  ;; Only consider agents that we have installed, not the ones that
  ;; are available for download.
  (agent-shell-agent-configs
   (lambda ()
     (seq-filter
      (lambda (maker)
        (when-let* ((config (funcall maker))
                    (client-maker (map-elt config :client-maker))
                    (client (ignore-errors
                              (funcall client-maker (current-buffer))))
                    (command (map-elt client :command)))
          (executable-find command)))
      (agent-shell-default-agent-config-makers))))
  ;; Don't want downloads-shell or temp-shell
  (agent-shell-session-choices-function
   (lambda (choices)
     (seq-remove (lambda (choice)
                   (memq (cdr choice) '(:downloads-shell :temp-shell)))
                 choices)))
  (agent-shell-show-cost-indicator t)
  (agent-shell-show-usage-at-turn-end t)
  (agent-shell-show-welcome-message nil)
  :config
  (advice-add 'agent-shell-new-shell :around
              #'regolith/agent-shell-new-with-purpose)
  (transient-define-prefix regolith/agent-shell ()
    "Agent shell commands."
    [["Agent Shell"
      ("c" "Create new session" agent-shell-new-shell)]])
  :bind
  (("C-c s" . regolith/agent-shell)
   :map agent-shell-mode-map
   ;; * C-c C-v - Set model.
   ;; * C-c C-m - Set session mode.
   ;; * C-c C-t - Set thought level (reasoning effort).
   ;; * C-<tab> - Cycle session mode.
   ("RET" . newline)
   ("C-c C-c" . shell-maker-submit)
   ("C-c C-k" . agent-shell-interrupt)))

;; GitHub Copilot settings
(use-package agent-shell
  :ensure nil ;; Already installed
  :custom
  ;; Already using this in the copilot.el package, but we can also use
  ;; it here for agent-shell rather than the default 'copilot' cli
  ;; (which is useful in cases where API-based Copilot calls are
  ;; permitted but CLI is not, such as in some enterprise
  ;; environments).  Agent-shell still seems to want the 'copilot'
  ;; command installed though.
  (agent-shell-github-acp-command '("copilot-language-server" "--acp"))
  (agent-shell-github-default-model-id "auto"))

;; For Claude, this can be configured in '~/.claude/settings.json' and
;; thus doesn't need to be duplicated here.  Having the tooling
;; installed means that agent-shell will detect it and thus claude
;; will be available as a session choice.

(use-package agent-shell-consult
  :ensure t
  :after agent-shell
  :demand t
  :config
  (transient-append-suffix 'regolith/agent-shell "c"
    '("l" "List sessions" agent-shell-consult)))

(use-package agent-shell-attention
  :ensure t
  :after agent-shell
  :demand t
  :custom
  (agent-shell-attention-notify-function #'agent-shell-attention-notify-default)
  (agent-shell-attention-render-function
   #'agent-shell-attention-render-active)
  (agent-shell-attention-show-zeros t)
  :config
  (transient-append-suffix 'regolith/agent-shell "l"
    '("a" "Agent attention" agent-shell-attention-jump))
  (transient-append-suffix 'regolith/agent-shell "a"
    '("d" "Attention dashboard" agent-shell-attention-dashboard))
  (when (featurep 'sleek-modeline)
    (defun regolith/sleek-modeline-agent-shell-attention-segment ()
      "Return the agent-shell attention indicator for Sleek Modeline."
      (when agent-shell-attention-mode
        (agent-shell-attention--indicator)))
    (sleek-modeline-register-segment 'agent-shell-attention
                                     :fn 'regolith/sleek-modeline-agent-shell-attention-segment
                                     :side 'left
                                     :before 'project
                                     :separator t)
    (sleek-modeline-refresh))
  (agent-shell-attention-mode 1))
