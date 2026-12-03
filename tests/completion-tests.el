;;; completion-tests.el --- Completion configuration tests -*- lexical-binding: t; -*-

(require 'ert)
(require 'cl-lib)
(require 'use-package)
(require 'consult)
(require 'hotfuzz)
(require 'vertico)
(require 'vertico-multiform)

(defconst regolith-test/completion-test-file (or load-file-name buffer-file-name))

;; Load only the relevant configuration, without initializing unrelated packages.
(let ((config (expand-file-name "../extras/completion.el"
                                (file-name-directory (or load-file-name buffer-file-name))))
      forms)
  (with-temp-buffer
    (insert-file-contents config)
    (goto-char (point-min))
    (while (not (eobp))
      (let ((next (condition-case nil (read (current-buffer))
                    (end-of-file nil))))
        (when (and (eq (car-safe next) 'use-package)
                   (memq (cadr next) '(hotfuzz vertico vertico-multiform)))
          (push next forms))))
    (unless (= (length forms) 3) (error "Completion configuration not found"))
    (let ((use-package-ensure-function #'ignore))
      (dolist (form (nreverse forms))
        (eval form t)))))

(defun regolith-test/completions (input table &optional predicate)
  "Return completions for INPUT using TABLE and PREDICATE."
  (let ((result (completion-all-completions input table predicate (length input)))
        candidates)
    (while (consp result)
      (push (consult--tofu-strip (substring-no-properties (car result))) candidates)
      (setq result (cdr result)))
    (nreverse candidates)))

(ert-deftest regolith-consult-line-matches-contiguous-words ()
  (with-temp-buffer
    (insert "copilot package\npackage supports copilot\nc-o-p-i-l-o-t\n")
    (goto-char (point-min))
    (let ((matches
           (catch 'matches
             (cl-letf (((symbol-function 'completing-read)
                        (lambda (_prompt table &optional predicate &rest _)
                          (throw 'matches
                                 (regolith-test/completions "copilot" table predicate)))))
               (consult-line)))))
      (should (member "copilot package" matches))
      (should (member "package supports copilot" matches))
      (should-not (member "c-o-p-i-l-o-t" matches)))))

(ert-deftest regolith-file-completion-keeps-flex-matching ()
  (let ((table (completion-table-with-metadata
                '("README.md" "history" ".dir-locals.el")
                '((category . file)))))
    (should (member "README.md" (regolith-test/completions "r" table)))
    (should (member "history" (regolith-test/completions "r" table)))
    (should (member ".dir-locals.el" (regolith-test/completions "rlo" table)))))

(defun regolith-test/consult-buffer-candidates (input buffers files &optional narrow highlight)
  "Return candidates for INPUT, BUFFERS and FILES, optionally NARROWed.
If HIGHLIGHT is non-nil, return candidates with Vertico's match faces."
  (let ((this-command 'consult-buffer)
        (consult--narrow narrow))
    (catch 'candidates
      (cl-letf (((symbol-function 'completing-read)
                 (lambda (_prompt table &optional predicate &rest _)
                   (with-temp-buffer
                     (let* ((minibuffer-completion-table table)
                            (minibuffer-completion-predicate predicate)
                            (minibuffer-completing-file-name nil)
                            (minibuffer-default nil)
                            (minibuffer--require-match nil)
                            (vertico--metadata (completion-metadata input table predicate))
                            (vertico--lock-candidate nil)
                            (vertico--lock-groups nil)
                            (vertico--index -1)
                            (vertico--candidates nil))
                       (cl-letf (((symbol-function 'minibuffer-contents-no-properties)
                                  (lambda () input)))
                         (let* ((state (vertico--compute (cons input (length input))))
                                (vertico--hilit (alist-get 'vertico--hilit state)))
                           (throw 'candidates
                                  (mapcar (lambda (candidate)
                                            (if highlight
                                                (vertico--hilit candidate)
                                              (consult--tofu-strip candidate)))
                                          (alist-get 'vertico--candidates state))))))))))
        (consult-buffer (list (list :name "Buffer" :category 'buffer :narrow ?b :items buffers)
                              (list :name "File" :category 'file :narrow ?f :items files)))))))

(ert-deftest regolith-consult-buffer-prefers-contiguous-matches ()
  (let ((candidates (regolith-test/consult-buffer-candidates
                     "dev" '("*envrc-direnv*" "*dev notes*" "dev-buffer")
                     '("~/code/extras/dev.el" "~/src/my-dev.el"))))
    (should (< (cl-position "~/code/extras/dev.el" candidates :test #'equal)
               (cl-position "*envrc-direnv*" candidates :test #'equal)))
    (should (member "*envrc-direnv*" candidates))))

(ert-deftest regolith-consult-buffer-prefers-file-extension ()
  (let ((candidates (regolith-test/consult-buffer-candidates
                     ".hs" nil '("~/.local/share/run_all.sh" "~/src/NTuples.hs"))))
    (should (equal (car candidates) "~/src/NTuples.hs"))
    (should (member "~/.local/share/run_all.sh" candidates))))

(ert-deftest regolith-consult-buffer-ranks-case-insensitively ()
  (should
   (equal (car (regolith-test/consult-buffer-candidates
                "dev" '("*envrc-direnv*") '("~/code/DEV.el")))
          "~/code/DEV.el")))

(ert-deftest regolith-consult-buffer-narrowing-remains-available ()
  (should
   (equal (regolith-test/consult-buffer-candidates
           "dev" '("dev-buffer") '("~/dev.el") ?f)
          '("~/dev.el"))))

(ert-deftest regolith-consult-buffer-highlights-literal-filename-match ()
  (let* ((candidate (car (regolith-test/consult-buffer-candidates
                          "dev" nil '("~/code/extras/dev.el") nil t)))
         (code-de (string-match "de" candidate))
         (dev (string-match "dev\\.el" candidate)))
    (should (get-text-property dev 'face candidate))
    (should (get-text-property (+ dev 1) 'face candidate))
    (should (get-text-property (+ dev 2) 'face candidate))
    (should-not (get-text-property code-de 'face candidate))))

(ert-deftest regolith-consult-buffer-native-module-with-debugging ()
  (skip-unless (featurep 'hotfuzz-module))
  ;; ERT's error handler otherwise prevents the debugger from being invoked.
  (with-temp-buffer
    (let ((status
           (call-process
            (expand-file-name invocation-name invocation-directory) nil t nil
            "--batch" "-L" (file-name-directory (symbol-file 'hotfuzz--filter-c))
            "-l" regolith-test/completion-test-file
            "--eval"
            (prin1-to-string
             '(let ((debug-on-error t) (debug-ignored-errors nil))
                (let ((files (cl-loop for i below 100
                                      collect (format "~/Projects/%s/intro-%04d.md"
                                                      (make-string (mod i 80) ?x) i))))
                  (regolith-test/consult-buffer-candidates
                   "d" '("*Messages*" "*scratch*") files)
                  (princ "COMPLETED\n")))))))
      (should (equal status 0))
      (should (string-match-p "^COMPLETED$" (buffer-string)))
      (should-not (string-match-p "^Debugger entered--Lisp error: (memory-buffer-too-small"
                                  (buffer-string))))))

(ert-deftest regolith-consult-buffer-matches-terms-in-order ()
  (let ((file "~/code/emacs/extras/dev.el"))
    (should (member file (regolith-test/consult-buffer-candidates
                          "emacs dev" nil (list file))))
    (should-not (member file (regolith-test/consult-buffer-candidates
                              "dev emacs" nil (list file))))))
