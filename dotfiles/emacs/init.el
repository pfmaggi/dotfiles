;;; init.el --- Main Emacs configuration -*- lexical-binding: t; -*-

;; Keep custom-set-variables out of declarative init.el
(setq custom-file (locate-user-emacs-file "custom.el"))
(when (file-exists-p custom-file)
  (load custom-file 'noerror 'nomessage))

;; UTF-8 everywhere
(set-language-environment "UTF-8")
(prefer-coding-system 'utf-8)

;; Use English day/month names in Org/Denote timestamps regardless of OS LC_TIME
(setq system-time-locale "C")

;; Clean editing defaults
(setq-default indent-tabs-mode nil
              tab-width 4)
(setq make-backup-files nil
      auto-save-default nil
      ring-bell-function 'ignore
      use-short-answers t)

;; Built-in UI helpers
(load-theme 'modus-vivendi t)
(column-number-mode 1)
(global-display-line-numbers-mode 1)
(electric-pair-mode 1)
(show-paren-mode 1)
(recentf-mode 1)
(savehist-mode 1)
(setq which-key-idle-delay 0.5)
(which-key-mode 1)

;; Package archives
(require 'package)
(setq package-archives
      '(("melpa"  . "https://melpa.org/packages/")
        ("gnu"    . "https://elpa.gnu.org/packages/")
        ("nongnu" . "https://elpa.nongnu.org/nongnu/")))
(unless package--initialized
  (package-initialize))
(unless package-archive-contents
  (package-refresh-contents))

;; Built-in project management (default C-x p bindings)
(use-package project
  :ensure nil
  :custom
  (project-vc-extra-root-markers
   '("build.zig" "Cargo.toml" "pyproject.toml" "mise.toml" "package.json" "platformio.ini")))

;; Minibuffer completion & search (Vertico + Marginalia + Orderless + Consult)
(use-package vertico
  :ensure t
  :init
  (vertico-mode 1))

(use-package marginalia
  :ensure t
  :init
  (marginalia-mode 1))

(use-package orderless
  :ensure t
  :custom
  (completion-styles '(orderless basic))
  (completion-category-defaults nil)
  (completion-category-overrides
   '((file (styles partial-completion))
     (eglot (styles orderless))
     (eglot-capf (styles orderless)))))

(use-package consult
  :ensure t
  :bind (("C-x b"   . consult-buffer)
         ("C-x p b" . consult-project-buffer)
         ("M-y"     . consult-yank-pop)
         ("M-g g"   . consult-goto-line)
         ("M-g M-g" . consult-goto-line)
         ("M-g i"   . consult-imenu)
         ("M-s l"   . consult-line)
         ("M-s r"   . consult-ripgrep)
         ("M-s f"   . consult-fd))
  :custom
  (xref-show-xrefs-function #'consult-xref)
  (xref-show-definitions-function #'consult-xref))

;; In-buffer completion popup (Corfu + Cape)
(use-package corfu
  :ensure t
  :custom
  (corfu-auto t)
  (corfu-auto-delay 0.2)
  (corfu-auto-prefix 2)
  (corfu-cycle t)
  (corfu-preselect 'prompt)
  (tab-always-indent 'complete)
  :init
  (global-corfu-mode 1)
  (corfu-popupinfo-mode 1))

(use-package cape
  :ensure t
  :init
  (add-hook 'completion-at-point-functions #'cape-dabbrev)
  (add-hook 'completion-at-point-functions #'cape-file))

;; Git interface (Magit)
(use-package magit
  :ensure t
  :bind ("C-x g" . magit-status))

;; Ensure mise shims are visible to LSP subprocesses (without duplicating PATH)
(let ((mise-shims (expand-file-name "~/.local/share/mise/shims")))
  (when (file-directory-p mise-shims)
    (add-to-list 'exec-path mise-shims)
    (unless (member mise-shims (parse-colon-path (or (getenv "PATH") "")))
      (setenv "PATH" (concat mise-shims path-separator (getenv "PATH"))))))

;; Buffer-local mise tool versions & env vars (safe for a shared Emacs daemon)
(use-package mise
  :ensure t
  :config
  (global-mise-mode 1))

;; Buffer-local Python virtualenv detection for uv (.venv) before Eglot starts
(use-package pet
  :ensure t
  :init
  (add-hook 'python-base-mode-hook #'pet-mode -10))

;; Major modes not built into Emacs 32
(use-package zig-mode
  :ensure t)

;; Eglot global settings
(setq eglot-autoshutdown t
      eglot-confirm-server-initiated-hud nil)

;; Auto-attach Eglot to supported programming and text modes
(dolist (hook '(zig-mode-hook
                rust-mode-hook rust-ts-mode-hook
                python-mode-hook python-ts-mode-hook
                js-ts-mode-hook typescript-ts-mode-hook
                markdown-mode-hook))
  (add-hook hook #'eglot-ensure))

;; C/C++ LSP via clangd (only attach when clangd is installed on the host)
(defun my/eglot-ensure-clangd ()
  "Start Eglot in C/C++ buffers when clangd is available."
  (when (executable-find "clangd")
    (eglot-ensure)))

(dolist (hook '(c-mode-hook c++-mode-hook c-ts-mode-hook c++-ts-mode-hook))
  (add-hook hook #'my/eglot-ensure-clangd))

(with-eval-after-load 'eglot
  (add-to-list 'eglot-server-programs
               `((c-mode c++-mode c-ts-mode c++-ts-mode)
                 . ("env"
                    "-u" "C_INCLUDE_PATH"
                    "-u" "CPLUS_INCLUDE_PATH"
                    "-u" "OBJC_INCLUDE_PATH"
                    "-u" "OBJCPLUS_INCLUDE_PATH"
                    "-u" "LIBRARY_PATH"
                    "clangd"
                    "--background-index"
                    "--header-insertion=never"
                    "--clang-tidy=false"
                    ,(concat "--query-driver="
                             (expand-file-name "~/.platformio/packages/toolchain-*/bin/*")
                             ",/usr/bin/gcc*,/usr/bin/g++*")))))

;; PlatformIO helpers: pre-fill C-x p c and run upload + live serial monitor in a split term
(defconst my/pio-clean-env-prefix
  "env -u C_INCLUDE_PATH -u CPLUS_INCLUDE_PATH -u OBJC_INCLUDE_PATH -u OBJCPLUS_INCLUDE_PATH -u LIBRARY_PATH"
  "Clear Guix Home include/lib env vars so PlatformIO cross-compilers use their own sysroot.")

(defun my/pio-build-cmd (targets &optional port)
  "Build a shell command running PlatformIO TARGETS on PORT (or auto-detected Espressif USB-CDC)."
  (let ((port-setup
         (if (and port (not (string-empty-p port)))
             (format "PORT=%s" (shell-quote-argument port))
           (concat "PORT=$(ls /dev/serial/by-id/*Espressif* 2>/dev/null | head -n1)"
                   " && [ -n \"$PORT\" ] && PORT=$(readlink -f \"$PORT\")"))))
    (format "%s && %s pio run %s" port-setup my/pio-clean-env-prefix targets)))

(defun my/pio-setup-compile-command ()
  "Pre-fill buffer-local `compile-command' inside PlatformIO projects."
  (when (and default-directory
             (locate-dominating-file default-directory "platformio.ini"))
    (setq-local compile-command
                (my/pio-build-cmd "-t upload --upload-port \"$PORT\""))))

(dolist (hook '(c-mode-hook c++-mode-hook c-ts-mode-hook c++-ts-mode-hook conf-mode-hook))
  (add-hook hook #'my/pio-setup-compile-command))

(defun my/pio-upload-monitor (&optional port)
  "Save project files, then compile, flash, and monitor a PlatformIO project in a split term buffer.
With prefix argument, prompt for the serial PORT instead of auto-detecting Espressif USB-CDC."
  (interactive
   (list (when current-prefix-arg
           (read-string "Serial port (e.g. /dev/ttyACM3): "))))
  (require 'term)
  (let ((root (and default-directory
                   (locate-dominating-file default-directory "platformio.ini"))))
    (unless root
      (user-error "Not inside a PlatformIO project (no platformio.ini found)"))
    ;; Save modified buffers in this PlatformIO project before building
    (save-some-buffers nil (lambda ()
                             (and buffer-file-name
                                  (file-in-directory-p buffer-file-name root))))
    ;; Stop any existing *pio-monitor* process cleanly so the serial port is not busy
    (when-let* ((old (get-buffer "*pio-monitor*")))
      (when-let* ((proc (get-buffer-process old)))
        (set-process-query-on-exit-flag proc nil)
        (interrupt-process proc)
        (sit-for 0.3)
        (when (process-live-p proc)
          (delete-process proc)))
      (kill-buffer old))
    (let* ((default-directory root)
           (cmd (concat (my/pio-build-cmd
                         "-t upload -t monitor --upload-port \"$PORT\" --monitor-port \"$PORT\""
                         port)
                        "; status=$?; if [ $status -ne 0 ]; then echo \"[pio exited with status $status]\"; fi"))
           (buf (make-term "pio-monitor" "/bin/bash" nil "-c" cmd)))
      (with-current-buffer buf
        (term-char-mode))
      (pop-to-buffer buf))))

;; Install and configure SLY for Common Lisp / SBCL
(use-package sly
  :ensure t
  :config
  (setq inferior-lisp-program "sbcl"))

;; Bind SLY mode to lisp files
(add-hook 'lisp-mode-hook #'sly-mode)

;; Scheme (Guile default, Chicken also available) via Geiser
(use-package geiser
  :ensure t
  :custom
  (geiser-default-implementation 'guile)
  (geiser-active-implementations '(guile chicken)))

(use-package geiser-guile
  :ensure t
  :after geiser
  :custom
  (geiser-guile-binary "guile"))

(use-package geiser-chicken
  :ensure t
  :after geiser
  :custom
  (geiser-chicken-binary "csi"))

;; Org-mode & Org Babel (literate programming / SICP notebooks)
(use-package org
  :ensure nil
  :custom
  (org-directory (expand-file-name "~/Sources/writings/journal"))
  (org-src-fontify-natively t)
  (org-src-tab-acts-natively t)
  (org-edit-src-content-indentation 0)
  (org-babel-lisp-eval-fn #'sly-eval)
  (org-babel-python-command "python3")
  ;; Use system gcc/g++ without Guix include/lib vars so C/C++ blocks link cleanly
  (org-babel-C-compiler
   "env -u LIBRARY_PATH -u C_INCLUDE_PATH -u CPLUS_INCLUDE_PATH /usr/bin/gcc")
  (org-babel-C++-compiler
   "env -u LIBRARY_PATH -u C_INCLUDE_PATH -u CPLUS_INCLUDE_PATH /usr/bin/g++")
  :config
  (org-babel-do-load-languages
   'org-babel-load-languages
   '((emacs-lisp . t)
     (scheme     . t)
     (lisp       . t)
     (C          . t)
     (python     . t)
     (shell      . t)))
  ;; Launch SLY non-blockingly if a Common Lisp block runs before SLY is connected
  (advice-add 'org-babel-execute:lisp :before
              (lambda (&rest _)
                (require 'sly)
                (unless (sly-connected-p)
                  (save-window-excursion (sly))
                  (user-error "Starting SLY (SBCL)... re-run C-c C-c once connected")))))

;; Transparent GPG encryption (.org.gpg) via EasyPG with minibuffer passphrase prompt
(use-package epg
  :ensure nil
  :custom
  (epg-pinentry-mode 'loopback))

(use-package epa-file
  :ensure nil
  :custom
  (epa-file-cache-passphrase-for-symmetric-encryption t)
  :config
  (epa-file-enable))

;; Plain-text Zettelkasten / notes with Denote (installed from GNU ELPA)
(use-package denote
  :ensure t
  :hook (dired-mode . denote-dired-mode)
  :bind (("C-c n n" . denote)
         ("C-c n o" . denote-open-or-create)
         ("C-c n r" . denote-rename-file)
         ("C-c n l" . denote-link)
         ("C-c n b" . denote-backlinks)
         ("C-c n d" . denote-dired))
  :custom
  (denote-directory (expand-file-name "~/Sources/writings/journal/notes"))
  (denote-file-type 'org)
  (denote-known-keywords '("books" "c" "electronics" "embedded" "fp" "golang"
                           "hardware" "homelab" "learning" "lisp" "programming"
                           "projects" "quotes" "retrocomputing" "rust" "writing" "zig"))
  :config
  (denote-rename-buffer-mode 1))

;; Consult integration for Denote (live previews, ripgrep/fd search, consult-buffer sources)
(use-package consult-denote
  :ensure t
  :demand t
  :bind (("C-c n f" . consult-denote-find)
         ("C-c n g" . consult-denote-grep))
  :custom
  (consult-denote-find-command #'consult-fd)
  (consult-denote-grep-command #'consult-ripgrep)
  :config
  (consult-denote-mode 1))

;; Daily journaling with Denote + M-x calendar integration
(use-package denote-journal
  :ensure t
  :commands (denote-journal-new-entry
             denote-journal-new-or-existing-entry
             denote-journal-link-or-create-entry)
  :hook (calendar-mode . denote-journal-calendar-mode)
  :bind (("C-c n j" . denote-journal-new-or-existing-entry)
         ("C-c n J" . denote-journal-link-or-create-entry))
  :config
  (setq denote-journal-directory (expand-file-name "journal" denote-directory)
        denote-journal-keyword "journal"
        denote-journal-title-format 'day-date-month-year))

;; Flymake and Eglot diagnostics tuning
(with-eval-after-load 'flymake
  ;; Convenient keybindings under C-c ! prefix
  (define-key flymake-mode-map (kbd "C-c ! n") #'flymake-goto-next-error)
  (define-key flymake-mode-map (kbd "C-c ! p") #'flymake-goto-prev-error)
  (define-key flymake-mode-map (kbd "C-c ! l") #'flymake-show-buffer-diagnostics)
  (define-key flymake-mode-map (kbd "C-c ! s") #'flymake-show-project-diagnostics))

;; Ensure Eglot automatically activates Flymake in managed buffers
(add-hook 'eglot-managed-mode-hook
          (lambda ()
            (setq eldoc-documentation-strategy #'eldoc-documentation-compose-eagerly)))

;; German postfix input method (toggle anytime with C-\ : ae->ä, oe->ö, ue->ü, sz->ß)
(setq default-input-method "german-postfix")

;; Distraction-free 80-column soft-wrapped prose (Olivetti)
(use-package olivetti
  :ensure t
  :bind ("C-c o" . olivetti-mode)
  :custom
  (olivetti-body-width 80))

;; Markdown writing polish (soft-wrap at 80 cols via Olivetti, native code highlighting)
(defun my/markdown-mode-setup ()
  "Configure soft-wrapped 80-column distraction-free Markdown editing."
  (visual-line-mode 1)
  (olivetti-mode 1)
  (display-line-numbers-mode -1))

(use-package markdown-mode
  :ensure t
  :custom
  (markdown-command "pandoc --from=gfm --to=html5")
  (markdown-split-window-direction 'right)
  (markdown-xhtml-header-content
   "<style>body{max-width:46rem;margin:2rem auto;padding:0 1.25rem;font:16px/1.6 system-ui,sans-serif;color:#1f2328}pre,code{font-family:monospace;background:#f6f8fa;border-radius:4px}code{padding:0.15em 0.35em}pre{padding:0.9rem;overflow-x:auto}pre code{padding:0}table{border-collapse:collapse;width:100%}th,td{border:1px solid #d0d7de;padding:0.4rem 0.65rem;text-align:left}th{background:#f6f8fa}blockquote{border-left:3px solid #d0d7de;margin-left:0;padding-left:1rem;color:#57606a}</style>")
  (markdown-fontify-code-blocks-natively t)
  (markdown-header-scaling t)
  :hook
  (markdown-mode . my/markdown-mode-setup)
  :config
  ;; Keep live-preview HTML files in /tmp so they never pollute Git/Hugo repos
  (advice-add 'markdown-live-preview-get-filename :override
              (lambda ()
                (let ((dir (expand-file-name "emacs-markdown-preview" temporary-file-directory)))
                  (make-directory dir t)
                  (expand-file-name
                   (concat (file-name-base (or (buffer-file-name) (buffer-name))) ".html")
                   dir)))))

;; Modern asynchronous multi-language spell checking via enchant-2 / Hunspell (Jinx)
(use-package jinx
  :ensure t
  :hook ((text-mode . jinx-mode)
         (prog-mode . jinx-mode))
  :bind (("M-$"   . jinx-correct)
         ("C-M-$" . jinx-languages))
  :custom
  (jinx-languages "en_US")
  :config
  ;; Compile jinx-mod.so with system /usr/bin/gcc (Guix's gcc doesn't search /usr/lib)
  (advice-add 'jinx--load-module :around
              (lambda (fn &rest args)
                (let ((process-environment
                       (cons "CC=/usr/bin/gcc"
                             (seq-remove (lambda (e)
                                           (string-match-p
                                            "\\`\\(CC\\|LIBRARY_PATH\\|C_INCLUDE_PATH\\|CPLUS_INCLUDE_PATH\\)="
                                            e))
                                         process-environment))))
                  (apply fn args)))))

;; Quick language preset switcher for Jinx under C-c S (single or simultaneous multi-lang)
(defun my/switch-dictionary ()
  "Switch Jinx spell-check language(s) in the current buffer."
  (interactive)
  (let ((langs (completing-read
                "Jinx language(s): "
                '("en_US" "it_IT" "de_DE" "en_US de_DE" "en_US it_IT" "en_US it_IT de_DE")
                nil nil)))
    (jinx-languages langs)
    (message "Jinx languages set to: %s" langs)))

(global-set-key (kbd "C-c S") #'my/switch-dictionary)

;; Quick reload init file shortcut using explicit XDG path
(global-set-key (kbd "C-c r") (lambda () (interactive) (load (expand-file-name "~/.config/emacs/init.el"))))

;;; init.el ends here
