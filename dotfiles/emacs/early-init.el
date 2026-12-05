;;; early-init.el --- Early initialization -*- lexical-binding: t; -*-

;; 1. Maximize GC threshold during startup, then restore to 16MB post-init
(defvar default-gc-cons-threshold gc-cons-threshold)
(defvar default-file-name-handler-alist file-name-handler-alist)

(setq gc-cons-threshold most-positive-fixnum
      gc-cons-percentage 0.6
      file-name-handler-alist nil)

(add-hook 'emacs-startup-hook
          (lambda ()
            (setq gc-cons-threshold (* 16 1024 1024)
                  gc-cons-percentage 0.1
                  file-name-handler-alist default-file-name-handler-alist)))

;; 2. Native compilation settings (Emacs compiled with --with-native-compilation=aot)
(when (featurep 'native-compile)
  ;; Silence background async compiler warnings popup buffer
  (setq native-comp-async-report-warnings-errors 'silent
        native-comp-jit-compilation t))

;; 3. Disable UI chrome before frame allocation (prevents Wayland/Sway resize flash)
(push '(menu-bar-lines . 0) default-frame-alist)
(push '(tool-bar-lines . 0) default-frame-alist)
(push '(vertical-scroll-bars . nil) default-frame-alist)
(push '(horizontal-scroll-bars . nil) default-frame-alist)

;; Prevent frame resizing when font or UI elements load
(setq frame-inhibit-implied-resize t
      inhibit-startup-screen t
      inhibit-startup-message t
      inhibit-splash-screen t)

;; 4. Package management hygiene
;; Set to nil if you manage Elisp packages via straight.el, elpaca, or Guix;
;; keep t (or remove this line) if you rely on built-in package.el + use-package.
(setq package-enable-at-startup t)

;; Prefer newer .el files over stale .elc bytecode
(setq load-prefer-newer t)

;;; early-init.el ends here
