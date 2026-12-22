;;; -*- lexical-binding: t; -*-

(global-display-line-numbers-mode 1)
(show-paren-mode 1)
(column-number-mode 1)
(recentf-mode 1)
(global-tab-line-mode 1)

(setq-default indent-tabs-mode nil
              tab-width 4
              truncate-lines t)

(setq inhibit-startup-screen t
      make-backup-files nil
      use-short-answers t
      create-lockfiles nil
      vc-follow-symlinks t
      truncate-partial-width-windows nil
      recentf-max-saved-items 100
      inferior-lisp-program "sbcl"
      c-basic-offset 4
      python-indent-offset 4
      lisp-body-indent 2)

(let ((auto-save-dir (expand-file-name "auto-save/" user-emacs-directory)))
  (make-directory auto-save-dir t)
  (setq auto-save-file-name-transforms
        `((".*" ,auto-save-dir t))))

(dolist (hook '(lisp-mode-hook emacs-lisp-mode-hook slime-repl-mode-hook))
  (add-hook hook
            (lambda ()
              (let ((st (make-syntax-table (syntax-table))))
                (dolist (ch '(?- ?_ ?* ?+ ?? ?! ?< ?> ?= ?/))
                  (modify-syntax-entry ch "w" st))
                (set-syntax-table st)))))
(dolist (hook '(c-mode-hook c++-mode-hook python-mode-hook))
  (add-hook hook
            (lambda ()
              (let ((st (make-syntax-table (syntax-table))))
                (modify-syntax-entry ?_ "w" st)
                (set-syntax-table st)))))

(defun my/find-window-owning-tab (target-buf)
  (let ((found-win nil))
    (walk-windows
     (lambda (win)
       (when (eq (window-buffer win) target-buf)
         (setq found-win win)))
     'no-minibuf t)
    (unless found-win
      (walk-windows
       (lambda (win)
         (when (and (not found-win)
                    (fboundp 'tab-line-tabs-window-buffers)
                    (memq target-buf (with-selected-window win
                                       (tab-line-tabs-window-buffers))))
           (setq found-win win)))
       'no-minibuf t))
    found-win))
(defun my/switch-buffer-respect-tabs (orig-fun buffer-or-name &rest args)
  (let* ((buf (and buffer-or-name (get-buffer buffer-or-name)))
         (owner-win (and buf (my/find-window-owning-tab buf))))
    (if owner-win
        (progn
          (select-frame-set-input-focus (window-frame owner-win))
          (select-window owner-win)
          (unless (eq (window-buffer owner-win) buf)
            (set-window-buffer owner-win buf)))
      (apply orig-fun buffer-or-name args))))
(advice-add 'switch-to-buffer :around #'my/switch-buffer-respect-tabs)
(advice-add 'pop-to-buffer-same-window :around #'my/switch-buffer-respect-tabs)

(setq tab-line-close-tab-function 'kill-buffer
      tab-line-new-button-show t)
(with-eval-after-load 'tab-line
  (if (display-graphic-p)
      (progn
        (set-face-attribute 'tab-line nil :height 1.05)
        (dolist (face '(tab-line-tab tab-line-tab-current tab-line-tab-inactive))
          (set-face-attribute face nil
                              :box '(:line-width (4 . 4) :style flat-button))))
    (setq tab-line-tab-name-format-function
          (lambda (tab tabs)
            (format " %s " (tab-line-tab-name-format-default tab tabs))))
    (set-face-attribute 'tab-line-tab-current nil :weight 'bold :inverse-video t)
    (set-face-attribute 'tab-line-tab-inactive nil :weight 'normal))

  (defun tab-line-new-tab (&optional _event)
    (interactive)
    (let ((buf (generate-new-buffer "untitled")))
      (switch-to-buffer buf)
      (text-mode))))

(load-theme 'modus-vivendi t)

;;; ============================================================================
(if (display-graphic-p)
    ;; GUI
    (progn
      (tool-bar-mode 1)
      (scroll-bar-mode 1)
      (setq select-enable-clipboard t
            package-enable-at-startup nil)
      (setq frame-title-format
            '((:eval (if (buffer-file-name)
                         (abbreviate-file-name (buffer-file-name))
                       "%b"))))
      (add-hook 'window-setup-hook
                (lambda ()
                  (set-frame-width (selected-frame) (round (* (frame-width) 1.5)))))
      )

  ;; TUI
  (xterm-mouse-mode 1)
  (menu-bar-mode -1)
  (which-key-mode 1)

  (require 'package)
  (add-to-list 'package-archives '("melpa" . "https://melpa.org") t)
  (package-initialize)
  (dolist (pkg '(evil slime vertico consult orderless gptel))
    (unless (package-installed-p pkg)
      (package-refresh-contents)
      (package-install pkg)))

  ;; ---------------------------------------------------------------------------
  (vertico-mode 1)
  (setq completion-styles '(orderless basic))

  ;; ---------------------------------------------------------------------------
  (require 'consult)
  (let ((global-ignore (expand-file-name "~/.ignore")))
    (setq consult-fd-args
          `("fd" "--full-path" "--color=never"
            "-H" "--no-require-git"
            "--ignore-file" ,global-ignore))
    (setq consult-ripgrep-args
          (concat "rg --null --line-buffered --color=never --max-columns=1000 "
                  "--path-separator / --smart-case --no-heading --with-filename "
                  "--line-number --search-zip --hidden --no-require-git "
                  "--ignore-file " (shell-quote-argument global-ignore))))

  (defun my/consult-fd (dir)
    (interactive "P")
    (consult-fd (if dir (read-directory-name "Search from: ") "~/")))

  (defun my/consult-ripgrep (dir)
    (interactive "P")
    (consult-ripgrep (if dir (read-directory-name "Search from: ") "~/")))

  ;; ---------------------------------------------------------------------------
  (defvar evil-mode-buffers nil)
  (setq-default evil-shift-width 4)
  (setq ;evil-want-integration t
        ;evil-want-keybinding nil
        evil-want-C-u-scroll t
        evil-undo-system 'undo-redo)

  (require 'evil)
  (evil-mode 1)
  (global-set-key (kbd "C-c v") #'evil-mode)

  (defvar my/evil-mode-line-button
    '(:eval
      (propertize "[VIM]"
                  'face (if (bound-and-true-p evil-mode)
                            '(:inherit mode-line-active :weight bold)
                          '(:inherit shadow :weight normal))
                  'help-echo "Vim (Evil) mode"
                  'local-map (let ((map (make-sparse-keymap)))
                               (define-key map [mode-line mouse-1] #'evil-mode)
                               map))))
  (add-to-list 'mode-line-misc-info my/evil-mode-line-button)

  (defun my/sync-clipboard-with-evil-state ()
    (if (bound-and-true-p evil-mode)
        (setq select-enable-clipboard nil
              interprogram-cut-function nil
              interprogram-paste-function nil)
      (setq select-enable-clipboard t
            interprogram-cut-function
            (lambda (text &optional _push)
              (with-temp-buffer
                (insert text)
                (call-process-region (point-min) (point-max) "/usr/bin/pbcopy")))
            interprogram-paste-function
            (lambda ()
              (let ((clip (shell-command-to-string "/usr/bin/pbpaste")))
                (unless (string= clip (car kill-ring))
                  clip))))))
  (my/sync-clipboard-with-evil-state)
  (add-hook 'evil-mode-hook #'my/sync-clipboard-with-evil-state)

  (evil-define-operator my/evil-yank-to-clipboard (beg end type register yank-handler)
    :move-point nil
    :repeat nil
    (interactive "<R><x><y>")
    (let ((text (buffer-substring-no-properties beg end)))
      (with-temp-buffer
        (insert text)
        (call-process-region (point-min) (point-max) "/usr/bin/pbcopy")))
    (message "Copied to system clipboard"))

  (defun my/evil-paste-from-clipboard ()
    (interactive)
    (insert (shell-command-to-string "/usr/bin/pbpaste")))

  (evil-set-leader '(normal visual) (kbd "SPC"))

  (evil-define-key '(normal visual) 'global
    (kbd "<leader> y") #'my/evil-yank-to-clipboard
    (kbd "<leader> p") #'my/evil-paste-from-clipboard
    )
  (evil-define-key 'normal 'global
    (kbd "C-g") #'evil-show-file-info
    (kbd "<leader> SPC") #'my/consult-fd
    (kbd "<leader>/") #'my/consult-ripgrep
    (kbd "<leader>h") #'consult-recent-file
    (kbd "<leader>b") #'consult-buffer
    (kbd "<leader>u") #'universal-argument
    )
  (evil-normalize-keymaps)

  ;; ---------------------------------------------------------------------------
  (require 'slime-autoloads)
  (slime-setup '(slime-fancy slime-asdf))

  (with-eval-after-load 'slime
    (setq slime-protocol-version 'ignore
          slime-net-coding-system 'utf-8-unix
          common-lisp-hyperspec-root
          (format "file://%s/Sourcery/quicklisp/dists/quicklisp/software/clhs-0.6.3/HyperSpec-7-0/HyperSpec/"
                  (getenv "HOME"))))

  (with-eval-after-load 'slime-repl
    (defun slime-repl-insert-banner ()
      (let* ((conn      (slime-current-connection))
             (net-proc  (and conn (or (process-get conn :slime-network-process) conn)))
             (contact   (and net-proc (process-contact net-proc t)))
             (host      (or (plist-get contact :host)
                            (and (consp contact) (car contact))
                            "unknown"))
             (remote    (plist-get contact :remote))
             (ip        (or (and remote (format-network-address remote t))
                            (let ((addrs (ignore-errors (network-lookup-address-info host 'ipv4))))
                              (and addrs (format-network-address (car addrs) t)))
                            "unknown"))
             (port      (or (and (fboundp 'slime-connection-port)
                                 (slime-connection-port conn))
                            (plist-get contact :service)
                            (and (consp contact) (cdr contact))
                            "unknown"))
             (lisp-name (slime-lisp-implementation-type))
             (lisp-ver  (slime-lisp-implementation-version))
             (pid       (slime-pid))
             (slime-ver (or (and (boundp 'slime-version) slime-version) "unknown"))
             (banner    (format "%s %s  Host: %s (%s)  Port: %s  Pid: %s\n; SLIME %s"
                                (or lisp-name "Lisp")
                                (or lisp-ver "")
                                host
                                ip
                                port
                                pid
                                slime-ver)))
        (when (zerop (buffer-size))
          (insert banner "\n")))))

  ;; ---------------------------------------------------------------------------
  (require 'gptel)
  (setq gptel-backend
        (gptel-make-openai "llama-cpp"
          :host "127.0.0.1:8081"
          :endpoint "/v1/chat/completions"
          :stream t
          :protocol "http"
          :key "no-key"
          :models '("local-model")))
  (setq gptel-model 'local-model
        gptel-use-context 'user))
;(global-set-key (kbd "C-c g") #'gptel)  
;(global-set-key (kbd "C-c r") #'gptel-rewrite)  
