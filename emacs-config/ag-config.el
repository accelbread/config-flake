;;; ag-config.el --- Personal Emacs config -*- lexical-binding: t; -*-

;; Copyright (C) Archit Gupta <archit@accelbread.com>
;; SPDX-License-Identifier: GPL-3.0-or-later
;; Version: 0
;; Package-Requires: ((emacs "31.1") agent-shell cape cargo clang-format cmake-mode consult corfu dape devdocs eat eglot eglot-x envrc fish-completion flymake-vale gcmh geiser-guile git-modes haskell-mode hl-todo inheritenv jinx kind-icon magit magit-todos marginalia markdown-mode meow meow-term nael nix-mode orderless pdf-tools rainbow-delimiters rainbow-mode reformatter rg rmsbolt scad-mode svg-lib typst-ts-mode vertico virtual-comment vundo yasnippet zig-ts-mode)

;;; Commentary:

;; Personal Emacs config package.

;;; Code:


;;; Run this file at init

;;;###autoload (when init-file-user
;;;###autoload   (add-hook 'after-init-hook
;;;###autoload             (lambda () (require 'ag-config))
;;;###autoload             -100))


;;; Error if this file is executed while byte-compiling

(when (bound-and-true-p byte-compile-current-file)
  (error "`personal-config' must not be loaded while byte-compiling"))


;;; Temporarily disable GC

(setopt gc-cons-threshold most-positive-fixnum)


;;; Config utils

(defun y-or-n-p-always-y-wrapper (orig-fun &rest args)
  "Call ORIG-FUN with ARGS, automatically using `y' for `y-or-n-p' questions."
  (cl-letf (((symbol-function #'y-or-n-p) #'always))
    (apply orig-fun args)))

(defmacro push-default (newelt var)
  "Add NEWELT to the list stored in the default value of VAR."
  `(setq-default ,var (cons ,newelt (default-value ,var))))

(defmacro completion-pred (&rest body)
  "Return completion-predicate with BODY in correct buffer."
  `(lambda (_sym buffer) (with-current-buffer buffer ,@body)))

(defun hide-minor-mode (mode &optional value)
  "Remove display for minor mode MODE from the mode line or set to VALUE."
  (setf (alist-get mode minor-mode-alist) (list value)))

(defun set-header-fixed-pitch ()
  "Set the header-line face to use fixed-pitch in the current buffer."
  (face-remap-add-relative 'header-line '(:inherit (fixed-pitch))))

(defvar after-frame-hook nil
  "Hook for execution after first frame in daemon mode.")

(defun run-after-frame-hook ()
  "Run and clean up `after-frame-hook'."
  (remove-hook 'server-after-make-frame-hook #'run-after-frame-hook)
  (run-hooks 'after-frame-hook)
  (setq after-frame-hook nil))

(add-hook 'server-after-make-frame-hook #'run-after-frame-hook)

(defmacro after-frame (&rest body)
  "Run BODY now if not daemon and after first frame if daemon."
  `(if (daemonp)
       (add-hook 'after-frame-hook (lambda () ,@body))
     (progn ,@body)))

(defun ag-realize-face (face)
  "Recursively initialize FACE and its inherited faces."
  (face-spec-set face nil t)
  (let ((inherit (face-attribute face :inherit)))
    (when (listp inherit) (mapc #'ag-realize-face inherit))))

(defun disable-nobreak-display ()
  "Turn off special display of non-ASCII space/hyphen characters."
  (interactive)
  (setq-local nobreak-char-display nil))

;; This is set by Nix
(defvar hermetic-executable-paths nil
  "Alist mapping lsp program names to absolute paths.")

(defun get-hermetic-executable (program &optional error)
  "Get path to hermetic binary for PROGRAM.
When no hermetic path is configured, if ERROR is nil, returns PROGRAM else
returns nil."
  (alist-get program hermetic-executable-paths
             (unless error program) nil #'equal))


;;; Hide UI elements

(setopt menu-bar-mode nil
        tool-bar-mode nil
        scroll-bar-mode nil)


;;; Theme

(load-theme 'gnome t)

(ag-realize-face 'flyspell-incorrect)

(custom-theme-set-faces
 'user
 '(vundo-highlight ((t (:inherit (minibuffer-prompt)))))
 '(jinx-misspelled ((t (:inherit (flyspell-incorrect)))))
 '(jinx-save ((t (:inherit (font-lock-builtin-face)))))
 ;; 6-point in-gamut OKLCH optimum: L=.736545, C=.146286
 '(rainbow-delimiters-depth-1-face ((t (:foreground "#A898FE"))))
 '(rainbow-delimiters-depth-2-face ((t (:foreground "#00B9F3"))))
 '(rainbow-delimiters-depth-3-face ((t (:foreground "#00C69A"))))
 '(rainbow-delimiters-depth-4-face ((t (:foreground "#B0B02C"))))
 '(rainbow-delimiters-depth-5-face ((t (:foreground "#F18B4D"))))
 '(rainbow-delimiters-depth-6-face ((t (:foreground "#EC80B7"))))
 '(rainbow-delimiters-base-error-face ((t (:inherit (error))))))

(eval-when-compile (require 'orderless))

(setopt rainbow-delimiters-max-face-count 6)
(setq orderless-match-faces [rainbow-delimiters-depth-1-face
                             rainbow-delimiters-depth-2-face
                             rainbow-delimiters-depth-3-face
                             rainbow-delimiters-depth-4-face
                             rainbow-delimiters-depth-5-face
                             rainbow-delimiters-depth-6-face])


;;; Maximize initial frame

(after-frame
 (toggle-frame-maximized))


;;; Networking

(setopt network-security-level 'high
        gnutls-verify-error t
        gnutls-min-prime-bits 3072
        gnutls-algorithm-priority "@SYSTEM:-VERS-ALL:+VERS-TLS1.3"
        auth-sources '("~/.authinfo.gpg"))


;;; Configure packages

(eval-when-compile (require 'package))

(with-eval-after-load 'package
  (add-to-list 'package-archives '("melpa" . "https://melpa.org/packages/") t))

(setopt package-selected-packages
        (eval-when-compile
          (require 'lisp-mnt)
          (delq 'emacs
                (mapcar #'car (lm-package-requires (macroexp-file-name)))))
        package-native-compile t)


;;; Hide welcome messages

(setopt inhibit-startup-screen t
        initial-scratch-message nil
        server-client-instructions nil)


;; Don't use X resources

(setq inhibit-x-resources t)


;;; Reduce confirmations

(setopt use-short-answers t
        confirm-kill-processes nil
        kill-buffer-query-functions nil
        auth-source-save-behavior nil
        enable-local-variables :safe
        disabled-command-function nil)

(global-set-key (kbd "C-x k") 'kill-current-buffer)

(defun autosave-git-buffer ()
  "If current buffer is tracked by git, don't confirm when saving it."
  (if-let* ((file (buffer-file-name))
            ((vc-git-registered file)))
      (setq-local buffer-save-without-query t)))

(add-hook 'after-change-major-mode-hook #'autosave-git-buffer)


;;; Handle trusting projects

(ag-trust-mode)


;;; Disable use of dialog boxes

(setopt use-dialog-box nil
        use-file-dialog nil)


;;; Prevent misc file creation

(setopt auto-save-file-name-transforms
        `((".*" ,(file-name-concat user-emacs-directory "auto-save/") t))
        make-backup-files nil
        create-lockfiles nil
        custom-file null-device)

(unless (file-directory-p (file-name-concat user-emacs-directory "auto-save/"))
  (mkdir (file-name-concat user-emacs-directory "auto-save/")))


;;; Prevent input method from consuming keys

(setq pgtk-use-im-context-on-new-connection nil)


;;; Prevent loop when printing recursive structures

(setq print-circle t)


;;; Save minibuffer history

(when (daemonp)
  (savehist-mode))


;;; Undo

(eval-when-compile (require 'vundo))

(setopt undo-limit (* 4 1024 1024)
        undo-strong-limit (* 6 1024 1024)
        kill-ring-max 512
        kill-do-not-save-duplicates t)

(with-eval-after-load 'vundo
  (setopt vundo-glyph-alist vundo-unicode-symbols))


;;; Update files modified on disk

(setopt global-auto-revert-non-file-buffers t)

(global-auto-revert-mode)


;;; Scrolling

(setopt scroll-conservatively 101
        scroll-margin 0
        next-screen-context-lines 3
        pixel-scroll-precision-large-scroll-height 10.0
        pixel-scroll-precision-interpolate-page t)

(pixel-scroll-precision-mode)


;;; Default to utf-8

(set-default-coding-systems 'utf-8)


;;; Formatting

(setopt fill-column 80
        indent-tabs-mode nil
        tab-always-indent nil
        require-final-newline t
        sentence-end-double-space nil)

(add-hook 'text-mode-hook #'auto-fill-mode)

(hide-minor-mode 'auto-fill-function " ↩️")

(editorconfig-mode)


;;; Misc UI

(setopt frame-inhibit-implied-resize t
        frame-resize-pixelwise t
        window-resize-pixelwise t
        window-combination-resize t
        whitespace-style '(face trailing tab-mark tabs missing-newline-at-eof)
        whitespace-global-modes '(prog-mode text-mode conf-mode)
        global-display-fill-column-indicator-modes '(prog-mode text-mode)
        resize-mini-windows t
        suggest-key-bindings nil
        truncate-partial-width-windows 83
        mouse-drag-and-drop-region t
        mouse-yank-at-point t
        isearch-lazy-count t
        custom-raised-buttons t
        view-read-only t)

(eval-when-compile (require 'display-fill-column-indicator))

(setq-default display-fill-column-indicator-character ?\s)

(defvar-local fill-column-indicator-stipple-cookie nil
  "Cookie for the buffer-local fill-column indicator face remapping.")
(defvar-local fill-column-indicator-stipple-geometry nil
  "Cached window widths and stipple offsets for the current buffer.")

(defun set-fill-column-indicator-stipple (&rest _)
  "Draw the `fill-column' indicator as a gapless one-pixel rule."
  (let ((geometry
         (when display-fill-column-indicator-mode
           (mapcar
            (lambda (window)
              (with-selected-window window
                (let* ((cell-width (window-font-width window))
                       (x-origin (- (car (window-inside-pixel-edges window))
                                    (* (window-hscroll window)
                                       (frame-char-width (window-frame window)))))
                       (offset (mod (+ x-origin (/ cell-width 2)) cell-width)))
                  (list window cell-width offset))))
            (get-buffer-window-list nil nil t)))))
    (unless (equal geometry fill-column-indicator-stipple-geometry)
      (setq fill-column-indicator-stipple-geometry geometry)
      (when fill-column-indicator-stipple-cookie
        (face-remap-remove-relative fill-column-indicator-stipple-cookie))
      (setq fill-column-indicator-stipple-cookie
            (when geometry
              (apply
               #'face-remap-add-relative 'fill-column-indicator
               (mapcar
                (lambda (entry)
                  (pcase-let* ((`(,window ,cell-width ,offset) entry)
                               (bits (make-string (ceiling cell-width 8) 0)))
                    (aset bits (/ offset 8) (ash 1 (% offset 8)))
                    (set-window-parameter
                     window 'fill-column-indicator-stipple-window window)
                    `(:filtered
                      (:window fill-column-indicator-stipple-window ,window)
                      (:stipple (,cell-width 1 ,(string-to-unibyte bits))))))
                geometry)))))))
(add-hook 'display-fill-column-indicator-mode-hook
          #'set-fill-column-indicator-stipple)
(add-hook 'pre-redisplay-functions #'set-fill-column-indicator-stipple)

(blink-cursor-mode -1)
(window-divider-mode)
(fringe-mode 10)
(global-whitespace-mode)
(global-display-fill-column-indicator-mode)
(global-visual-wrap-prefix-mode)
(global-word-wrap-whitespace-mode)
(global-prettify-symbols-mode)
(global-hl-todo-mode)
(context-menu-mode)
(mouse-shift-adjust-mode)
(global-xref-mouse-mode)
(repeat-mode)
(delete-selection-mode)

(add-hook 'prog-mode-hook #'rainbow-delimiters-mode)

(hide-minor-mode 'abbrev-mode)
(hide-minor-mode 'whitespace-mode)

(with-eval-after-load 'face-remap
  (hide-minor-mode 'buffer-face-mode))

(with-eval-after-load 'hideshow
  (hide-minor-mode 'hs-minor-mode))

(keymap-set key-translation-map "<Multi_key>" iso-transl-ctl-x-8-map)


;;; Window layout

(defun my-split-window-sensibly (&optional window)
  "Split WINDOW, preferring horizontal splits."
  (let ((window (or window (selected-window))))
    (or (and (window-splittable-p window t)
             (with-selected-window window (split-window-right)))
        (split-window-sensibly window))))

(setopt split-window-preferred-function #'my-split-window-sensibly)


;;; Emoji

(after-frame (set-fontset-font t 'emoji "Noto Color Emoji"))

(create-fontset-from-fontset-spec
 (font-xlfd-name (font-spec :registry "fontset-monochromeemoji")))

(set-fontset-font "fontset-monochromeemoji" 'emoji "Noto Emoji")

(defface monochrome-emoji nil
  "Face which uses the monochromeemoji fontset."
  :group 'custom)

(after-frame
 (set-face-attribute 'monochrome-emoji nil :fontset "fontset-monochromeemoji"))

(defvar-local monochrome-emoji-remapping nil
  "Holds cookie for monochrome emoji face remapping entry.")

(define-minor-mode monochrome-emoji-mode
  "Minor mode for monochrome emoji."
  :lighter ""
  (when monochrome-emoji-remapping
    (face-remap-remove-relative monochrome-emoji-remapping))
  (setq monochrome-emoji-remapping
        (and monochrome-emoji-mode
             (face-remap-add-relative 'default 'monochrome-emoji))))

(add-hook 'prog-mode-hook #'monochrome-emoji-mode)


;;; Mode line

(setopt mode-line-compact 'long)

(defmacro window-font-dim-override (face &rest body)
  "Execute BODY with FACE as default for height/width calculation."
  (declare (indent 1))
  `(cl-letf* ((orig-window-font-width (symbol-function 'window-font-width))
              (orig-window-font-height (symbol-function 'window-font-height))
              ((symbol-function 'window-font-width)
               (lambda ()
                 (funcall orig-window-font-width nil ,face)))
              ((symbol-function 'window-font-height)
               (lambda ()
                 (funcall orig-window-font-height nil ,face))))
     ,@body))

(setopt mode-line-format
        `("%e "
          (:propertize " " display (space :width (8)))
          (:eval (when (window-dedicated-p) "📌"))
          (buffer-file-name
           (:eval (pcase (list buffer-read-only (when (buffer-modified-p) t))
                    ('(nil nil) "✨")
                    ('(nil t) "🖋️")
                    ('(t nil) "🔒")
                    ('(t t) "🔏"))))
          (:eval (when (file-remote-p default-directory) "✈️"))
          (server-buffer-clients "🚨")
          (:eval (when (buffer-narrowed-p) "🔎"))
          " "
          (:propertize
           ((:eval (propertize
                    " %l "
                    'display
                    (window-font-dim-override 'mode-line
                      (svg-lib-progress-bar
                       (/ (float (point)) (point-max))
                       nil :width 3 :height 0.48 :stroke 1 :padding 2
                       :radius 1))
                    'keymap
                    (let ((map (make-sparse-keymap)))
                      (define-key
                       map [mode-line down-mouse-1]
                       (lambda (event)
                         (interactive "e")
                         (let ((pos (event-start event)))
                           (set-window-point
                            (posn-window pos)
                            (round (/ (* (float (point-max))
                                         (- (car (posn-object-x-y pos))
                                            3))
                                      (- (car (posn-object-width-height pos))
                                         6)))))))
                      map)))
            "  " (:propertize "%12b" face mode-line-buffer-id)
            (:propertize
             (:eval (unless (memq buffer-file-coding-system
                                  '(utf-8-unix prefer-utf-8-unix))
                      (let ((base (coding-system-base
                                   buffer-file-coding-system))
                            (eol (coding-system-eol-type
                                  buffer-file-coding-system)))
                        (if (memq base '(utf-8 prefer-utf-8 undecided))
                            (pcase eol (1 "  dos") (2 "  mac"))
                          `("  " ,(symbol-name
                                   (if (eq eol 0) base
                                     buffer-file-coding-system)))))))
             face italic)
            (flymake-mode (:eval (when (length> (flymake-diagnostics) 0)
                                   (list "  "
                                         flymake-mode-line-error-counter
                                         flymake-mode-line-warning-counter
                                         flymake-mode-line-note-counter))))
            "  " mode-name mode-line-process
            (:eval (when (eq major-mode 'term-mode)
                     (list (term-line-ending-mode-line)
                           (when term-enable-local-echo " echo"))))
            " " minor-mode-alist
            "  " mode-line-misc-info)
           face monochrome-emoji)
          mode-line-format-right-align
          (:propertize " " display (space :width (8)))))


;;; Font lock

(defun ag--font-lock-clear-display (beg end)
  "Clear display props matching `ag-manage-display' props between BEG and END."
  (with-silent-modifications
    (while (< beg end)
      (let ((next (next-property-change beg nil end)))
        (when (get-text-property beg 'ag-manage-display)
          (remove-text-properties beg next '(display nil ag-manage-display nil)))
        (setq beg next)))))

(defun ag-clear-managed-display-props ()
  "Make font-lock clear display props with matching `ag-manage-display' props."
  (add-function :before (local 'font-lock-unfontify-region-function)
                #'ag--font-lock-clear-display))


;;; Display page breaks as lines

(defun display-page-breaks-as-lines ()
  "Configure font-lock to display lines with only a page break as a line."
  (when font-lock-defaults
    (ag-clear-managed-display-props)
    (font-lock-add-keywords
     nil
     '(("^\f$"
        0
        (prog1 'shadow
          (with-silent-modifications
            (add-text-properties (match-beginning 0) (match-end 0)
                                 `( display ,(make-string fill-column ?─)
                                    ag-manage-display t))))
        t)))))


;;; Inline annotations

(setopt virtual-comment-default-file
        (file-name-concat user-emacs-directory "evc"))

(with-eval-after-load 'virtual-comment
  (hide-minor-mode 'virtual-comment-mode " 📝"))

(defun enable-evc-if-exists ()
  "Enable `evc' in project if its been used before."
  (when (and buffer-file-name
             (locate-dominating-file default-directory ".evc"))
    (virtual-comment-mode)))

(add-hook 'after-change-major-mode-hook #'enable-evc-if-exists)


;;; Performance

(setopt bidi-paragraph-direction 'left-to-right
        bidi-inhibit-bpa t
        auto-window-vscroll nil
        fast-but-imprecise-scrolling t
        redisplay-skip-fontification-on-input t
        auto-mode-case-fold nil
        pgtk-wait-for-event-timeout 0.001
        read-process-output-max (* 1024 1024)
        process-adaptive-read-buffering nil
        command-line-ns-option-alist nil
        remote-file-name-inhibit-cache 60)

(global-so-long-mode)


;;; Meow

(require 'meow)

(setopt meow-cheatsheet-layout meow-cheatsheet-layout-qwerty
        meow-cursor-type-motion meow-cursor-type-insert
        meow-expand-hint-counts '((word . 10)
                                  (line . 0)
                                  (block . 0)
                                  (find . 10)
                                  (till . 10)))

(dolist (m '(meow-normal-mode
             meow-insert-mode
             meow-beacon-mode
             meow-keypad-mode
             meow-motion-mode))
  (hide-minor-mode m))

(defun meow-toggle-normal ()
  "Switch between normal and motion modes."
  (interactive)
  (if (meow-normal-mode-p)
      (meow-motion-mode)
    (meow-normal-mode)))

(defun meow-delete/kill ()
  "Kill if region active, else delete."
  (interactive)
  (if (use-region-p)
      (meow-kill)
    (meow-delete)))

(defun meow-backspace/clipboard-kill ()
  "Kill to clipboard if region active, else backwards delete."
  (interactive)
  (if (use-region-p)
      (meow-clipboard-kill)
    (meow-backspace)))

(defun meow-undo-only ()
  "Cancel current selection then call `undo-only'."
  (interactive)
  (when (region-active-p)
    (meow--cancel-selection))
  (undo-only))

(defvar window-traverse-map
  (let ((map (make-sparse-keymap)))
    (define-key map "h" #'windmove-left)
    (define-key map "j" #'windmove-down)
    (define-key map "k" #'windmove-up)
    (define-key map "l" #'windmove-right)
    (define-key map "s" #'other-window)
    map)
  "Keymap for moving between windows.")

(defun window-traverse ()
  "Activate window movement keymap."
  (interactive)
  (set-transient-map window-traverse-map t))

(defvar-local meow-motion-next-function #'meow-next
  "Function to use for next in motion mode.")

(defvar-local meow-motion-prev-function #'meow-prev
  "Function to use for prev in motion mode.")

(defun meow-motion-next-command ()
  "Call the command stored in `meow-motion-next-function'."
  (interactive) (call-interactively meow-motion-next-function))

(defun meow-motion-prev-command ()
  "Call the command stored in `meow-motion-prev-function'."
  (interactive) (call-interactively meow-motion-prev-function))

(meow-motion-define-key
 '("j" . meow-motion-next-command)
 '("k" . meow-motion-prev-command)
 '("<escape>" . ignore))

(meow-leader-define-key
 '("1" . meow-digit-argument)
 '("2" . meow-digit-argument)
 '("3" . meow-digit-argument)
 '("4" . meow-digit-argument)
 '("5" . meow-digit-argument)
 '("6" . meow-digit-argument)
 '("7" . meow-digit-argument)
 '("8" . meow-digit-argument)
 '("9" . meow-digit-argument)
 '("0" . meow-digit-argument)
 '("-" . negative-argument)
 '("/" . meow-keypad-describe-key)
 '("?" . meow-cheatsheet)
 '("r" . rg-menu)
 '("n" . meow-toggle-normal)
 '("w" . window-traverse)
 '("i" . buffer-stats))

(meow-normal-define-key
 '("0" . meow-expand-0)
 '("1" . meow-expand-1)
 '("2" . meow-expand-2)
 '("3" . meow-expand-3)
 '("4" . meow-expand-4)
 '("5" . meow-expand-5)
 '("6" . meow-expand-6)
 '("7" . meow-expand-7)
 '("8" . meow-expand-8)
 '("9" . meow-expand-9)
 '("-" . negative-argument)
 '(";" . meow-reverse)
 '(":" . execute-extended-command)
 '("." . meow-bounds-of-thing)
 '("," . meow-inner-of-thing)
 '("<" . meow-beginning-of-thing)
 '(">" . meow-end-of-thing)
 '("[" . beginning-of-defun)
 '("]" . end-of-defun)
 '("?" . which-key-show-top-level)
 '("a" . meow-append)
 '("A" . meow-open-below)
 '("b" . meow-back-word)
 '("B" . meow-back-symbol)
 '("c" . meow-change)
 '("C" . meow-replace)
 '("d" . meow-delete/kill)
 '("D" . meow-backspace/clipboard-kill)
 '("e" . meow-next-word)
 '("E" . meow-next-symbol)
 '("f" . meow-find)
 '("g" . meow-cancel-selection)
 '("G" . meow-grab)
 '("h" . meow-left)
 '("H" . meow-left-expand)
 '("i" . meow-insert)
 '("I" . meow-open-above)
 '("j" . meow-next)
 '("J" . meow-next-expand)
 '("k" . meow-prev)
 '("K" . meow-prev-expand)
 '("l" . meow-right)
 '("L" . meow-right-expand)
 '("m" . meow-join)
 '("o" . meow-block)
 '("O" . meow-to-block)
 '("p" . meow-yank)
 '("P" . meow-clipboard-yank)
 '("q" . meow-quit)
 '("r" . query-replace-regexp)
 '("R" . replace-regexp)
 '("s" . meow-swap-grab)
 '("S" . meow-sync-grab)
 '("t" . meow-till)
 '("u" . meow-undo-only)
 '("U" . undo-redo)
 '("v" . meow-visit)
 '("V" . meow-search)
 '("w" . meow-mark-word)
 '("W" . meow-mark-symbol)
 '("x" . meow-line)
 '("X" . meow-goto-line)
 '("y" . meow-save)
 '("Y" . meow-clipboard-save)
 '("z" . meow-pop-selection)
 '("<escape>" . ignore))

(setopt meow-char-thing-table '((?\( . round) (?\) . round)
                                (?\[ . square) (?\] . square)
                                (?\{ . curly) (?\} . curly)
                                (?x . line)
                                (?v . visual-line)
                                (?f . defun)
                                (?\" . string)
                                (?e . symbol)
                                (?w . window)
                                (?b . buffer)
                                (?p . paragraph)
                                (?. . sentence))
        meow-thing-selection-directions '((inner . backward)
                                          (bounds . forward)
                                          (beginning . backward)
                                          (end . forward)))

(pcase-dolist (`(,k ,v) '((minibufferp meow--update-cursor-insert)
                          (meow--cursor-null-p ignore)))
  (setf (alist-get k meow-update-cursor-functions-alist) v))

(meow-global-mode)

(defvar meow-previous-selected-buffer nil
  "Last known selected buffer for deactivating insert mode.")

(defun meow-leave-insert-on-deselect (&rest _)
  "If active buffer has changed, deactivate insert mode in previous buffer."
  (unless (or (minibufferp)
              (eq meow-previous-selected-buffer (current-buffer)))
    (when (buffer-live-p meow-previous-selected-buffer)
      (with-current-buffer meow-previous-selected-buffer
        (meow-insert-exit)))
    (setq meow-previous-selected-buffer (current-buffer))))

(push #'meow-leave-insert-on-deselect window-state-change-functions)

(advice-add #'meow-clipboard-yank :around
            (lambda (orig-fun &rest args)
              "Make meow use keyboard command for yank for clipboard as well."
              (cl-letf* (((symbol-function #'real-yank) (symbol-function #'yank))
                         ((symbol-function #'yank)
                          (lambda ()
                            (cl-letf (((symbol-function #'yank)
                                       (symbol-function #'real-yank)))
                              (meow--execute-kbd-macro meow--kbd-yank)))))
                (apply orig-fun args)))
            '((name . meow-use-C-y-for-clipboard-yank)))


;;; Completion

(require 'corfu)
(require 'kind-icon)
(eval-when-compile (require 'dabbrev))

(defun my-cape-dabbrev-buffers ()
  "Adapter for `cape-dabbrev-buffer-function' from dabbrev config."
  (cons (current-buffer)
        (funcall dabbrev-select-buffers-function)))

(defun my-capf-min-prefix (capf length)
  "Create capf from CAPF with empty table for under LENGTH prefix."
  (lambda ()
    (pcase (funcall capf)
      (`(,beg ,end ,table . ,plist)
       (let ((beg-marker (copy-marker beg))
             (end-marker (copy-marker end t)))
         `( ,beg ,end
            ,(lambda (string predicate action)
               (when (>= (- end-marker beg-marker) length)
                 (complete-with-action action table string predicate)))
            ,@plist))))))

(defalias 'my-cape-dabbrev
  (my-capf-min-prefix #'cape-dabbrev 3))

(setopt read-extended-command-predicate #'command-completion-default-include-p
        completion-styles '(orderless basic)
        completion-category-defaults nil
        completion-in-region-function #'consult-completion-in-region
        orderless-component-separator #'orderless-escapable-split
        completion-at-point-functions (list #'cape-file
                                            (cape-capf-super #'my-cape-dabbrev
                                                             #'cape-dict))
        dabbrev-case-replace nil
        dabbrev-ignored-buffer-regexps '("\\` ")
        dabbrev-friend-buffer-function #'always
        cape-dabbrev-buffer-function #'my-cape-dabbrev-buffers
        cape-dict-file (lambda () (or (getenv "WORDLIST") "/usr/share/dict/words"))
        corfu-auto t
        corfu-auto-prefix 1
        corfu-popupinfo-delay '(0.5 . 0)
        corfu-popupinfo-hide nil
        corfu-margin-formatters '(kind-icon-margin-formatter)
        kind-icon-default-face 'corfu-default
        kind-icon-blend-background t
        kind-icon-blend-frac 0.0
        kind-icon-default-style
        (plist-put kind-icon-default-style ':height 0.75))

(vertico-mode)
(marginalia-mode)
(global-corfu-mode)
(corfu-popupinfo-mode)

(define-key corfu-map (kbd "RET") nil)
(define-key corfu-map (kbd "S-SPC") #'corfu-insert-separator)
(define-key corfu-map (kbd "M-p") #'corfu-popupinfo-scroll-down)
(define-key corfu-map (kbd "M-n") #'corfu-popupinfo-scroll-up)

(defun cleanup-corfu ()
  "Close corfu popup if it is active."
  (when corfu-mode (corfu-quit)))

(add-hook 'meow-insert-exit-hook #'cleanup-corfu)


;;; Spell checking

(setopt jinx-camel-modes t)

(defvar-keymap my-jinx-overlay-map
  :doc "Custom keymap for spell checker errors."
  "TAB" #'jinx-correct)

(defun my-jinx-context-menu (menu click)
  "Add Jinx spelling corrections at CLICK to context MENU."
  (when-let* ((last-input-event click)
              (submenu (jinx--correct-menu)))
    (define-key-after menu [jinx-separator] menu-bar-separator)
    (define-key-after menu [jinx] `(menu-item "Spelling" ,submenu)))
  menu)

(with-eval-after-load 'jinx
  (hide-minor-mode 'jinx-mode)
  (put 'jinx-overlay 'keymap my-jinx-overlay-map)
  (put 'jinx-overlay 'context-menu-functions '(my-jinx-context-menu)))

(global-jinx-mode)


;;; Tramp

(eval-when-compile (require 'tramp))

(setopt remote-file-name-inhibit-locks t
        tramp-use-scp-direct-remote-copying t
        tramp-show-ad-hoc-proxies t
        tramp-propagate-emacsclient-tramp t
        tramp-histfile-override t)

(with-eval-after-load 'tramp
  (tramp-enable-method "run0")
  (setopt tramp-default-method-alist `((,tramp-local-host-regexp nil "run0"))
          tramp-default-method "ssh")
  (add-to-list 'tramp-remote-path 'tramp-own-remote-path)
  (with-eval-after-load 'compile
    (remove-hook 'compilation-mode-hook
                 #'tramp-compile-disable-ssh-controlmaster-options)))


;;; Shell

(eval-when-compile (require 'comint))

(setopt comint-terminfo-terminal "dumb-emacs-ansi"
        comint-prompt-read-only t
        comint-pager "cat"
        shell-highlight-undef-enable t)

(with-eval-after-load 'comint
  (define-key comint-mode-map
              [remap beginning-of-defun] #'comint-previous-prompt)
  (define-key comint-mode-map
              [remap end-of-defun] #'comint-next-prompt))

(defun set-ls-colors ()
  "Set LS_COLORS based off of eshell-ls colors."
  (let (ls-colors)
    (pcase-dolist (`(,entry ,face)
                   '(("di" eshell-ls-directory)   ; Directory
                     ("ex" eshell-ls-executable)  ; Executable
                     ("ln" eshell-ls-symlink)     ; Symlink
                     ("mi" eshell-ls-missing)     ; Missing file
                     ("pi" eshell-ls-special)     ; Named pipe
                     ("bd" eshell-ls-special)     ; Block device
                     ("cd" eshell-ls-special)     ; Char device
                     ("so" eshell-ls-special)))   ; Socket
      (ag-realize-face face)
      (let* ((face-color (face-attribute face :foreground nil t))
             (r (substring face-color 1 3))
             (g (substring face-color 3 5))
             (b (substring face-color 5 7)))
        ;; Convert to base 10
        (setq r (number-to-string (string-to-number r 16)))
        (setq g (number-to-string (string-to-number g 16)))
        (setq b (number-to-string (string-to-number b 16)))
        (setq ls-colors (concat ls-colors entry "=38;2;" r ";" g ";" b ":"))))
    (setenv "LS_COLORS" ls-colors)))

(after-frame (set-ls-colors))

(advice-add #'pcomplete-completions-at-point :around #'cape-wrap-silent)

(defun comint-disable-echo ()
  "Set `comint-process-echoes' to t in current buffer."
  (interactive)
  (setq comint-process-echoes t))

(add-hook 'comint-mode-hook #'disable-nobreak-display)


;;; Eshell

(eval-when-compile (require 'eat)
                   (require 'em-hist))

(setopt eshell-modules-list '( eshell-basic eshell-cmpl eshell-dirs eshell-glob
                               eshell-hist eshell-ls eshell-pred eshell-prompt
                               eshell-term)
        eshell-error-if-no-glob t
        eshell-glob-include-dot-dot nil
        eshell-glob-chars-list '(?\] ?\[ ?*)
        eshell-ask-to-save-last-dir nil
        eshell-buffer-maximum-lines 10000
        eshell-history-size 2048
        eshell-hist-ignoredups t
        eshell-hist-move-to-end nil
        eshell-save-history-on-exit nil
        eshell-input-filter #'eshell-input-filter-initial-space
        eshell-cd-on-directory nil
        eshell-plain-echo-behavior t
        eshell-glob-show-progress t
        eshell-ls-archive-regexp "\\`\\'"
        eshell-ls-backup-regexp "\\`\\'"
        eshell-ls-clutter-regexp "\\`\\'"
        eshell-ls-product-regexp "\\`\\'"
        fish-completion-command (get-hermetic-executable "fish"))

(with-eval-after-load 'eshell
  (eat-eshell-mode))

(with-eval-after-load 'esh-cmd
  (dolist (v '(eshell-last-commmand-name
               eshell-last-command-status
               eshell-last-command-result))
    (make-variable-buffer-local v))
  (push #'always eshell-complex-commands))

(with-eval-after-load 'em-term
  (setopt eshell-visual-commands nil))

(with-eval-after-load 'em-tramp
  (require 'tramp))

(with-eval-after-load 'esh-mode
  (push #'eshell-truncate-buffer eshell-output-filter-functions)
  (define-key eshell-mode-map
              [remap beginning-of-defun] #'eshell-previous-prompt)
  (define-key eshell-mode-map
              [remap end-of-defun] #'eshell-next-prompt))

(with-eval-after-load 'esh-var
  (nconc eshell-variable-aliases-list
         `(("/" ,(lambda () (concat (file-remote-p default-directory) "/"))
            nil t)
           ("TERM" ,(lambda () "dumb-emacs-ansi") t t))))

(add-hook 'eshell-before-prompt-hook #'eshell-begin-on-new-line)

(defun my-eshell-init ()
  "Function to run in new eshell buffers."
  (remove-hook 'eshell-exit-hook #'eshell-write-history t)
  (fish-completion-mode)
  (setq-local completion-at-point-functions '(cape-file
                                              pcomplete-completions-at-point
                                              my-cape-dabbrev)
              mode-line-process
              '(" " (:eval (abbreviate-file-name default-directory)))
              completion-ignored-extensions nil
              eat-term-scrollback-size nil)
  (abbrev-mode)
  (disable-nobreak-display)
  (buffer-disable-undo))

(add-hook 'eshell-mode-hook #'my-eshell-init)

(defun my-eshell-prompt ()
  "Eshell prompt with last error code and `#' to indicate remote directory."
  (concat (unless (eshell-exit-success-p)
            (propertize
             (number-to-string eshell-last-command-status) 'face 'error))
          (if (file-remote-p default-directory) "# " "$ ")))

(setopt eshell-prompt-function #'my-eshell-prompt
        eshell-prompt-regexp "^[0-9]*[$#] ")

(defun my-eshell-save-history (input)
  "Write INPUT to eshell history file."
  (let ((inhibit-message t)
        (message-log-max nil))
    (write-region (concat input "\n") nil eshell-history-file-name t)))

(advice-add #'eshell-put-history :after #'my-eshell-save-history)

(defface eshell-input nil
  "Face used for eshell input commands."
  :group 'custom)

(defun my-eshell-highlight-last-input ()
  "Highlight last eshell command."
  (let ((ov (make-overlay eshell-last-input-start (1- eshell-last-input-end))))
    (overlay-put ov 'face 'eshell-input)))

(add-hook 'eshell-pre-command-hook #'my-eshell-highlight-last-input)

(define-abbrev-table 'eshell-mode-abbrev-table
  (mapcar
   (lambda (a) `(,@a nil :system t))
   '(("gitcl" "git clone --filter=blob:none")
     ("gitsub" "git submodule update --init --recursive --filter=blob:none"))))

(advice-add #'eat--eshell-local-mode :after
            (lambda (&rest _)
              "Remove eat-eshell's terminfo path override."
              (setq eshell-variable-aliases-list
                    (delete '("TERMINFO" eat-term-terminfo-directory t)
                            eshell-variable-aliases-list)))
            '((name . eat-eshell-remove-terminfo-override)))

(advice-add #'eat-eshell-emacs-mode :around
            (lambda (orig-fun &rest args)
              "Only run if eat terminal is active."
              (when eat-terminal
                (apply orig-fun args)))
            '((name . eat-eshell-only-when-active)))

(advice-add #'eat-eshell-emacs-mode :around
            (lambda (orig-fun &rest args)
              "Prevent setting buffer-read-only."
              (let ((buffer-read-only buffer-read-only))
                (apply orig-fun args)))
            '((name . eat-eshell-prevent-read-only)))

(with-eval-after-load 'eat
  (setq eat-eshell-emacs-mode-map
        (let ((map (make-sparse-keymap)))
          (define-key map [remap eshell-toggle-direct-send]
                      #'eat-eshell-char-mode)
          (define-key map [remap undo] #'undefined)
          (define-key map [remap insert-char] #'eat-input-char)
          (define-key map [remap mouse-yank-primary] #'eat-mouse-yank-primary)
          (define-key map [remap mouse-yank-secondary]
                      #'eat-mouse-yank-secondary)
          (define-key map [remap quoted-insert] #'eat-quoted-input)
          (define-key map [remap yank] #'eat-yank)
          (define-key map [remap yank-pop] #'eat-yank-from-kill-ring)
          (define-key map [xterm-paste] #'eat-xterm-paste)
          map)
        eat-eshell-char-mode-map
        (let ((map (eat-term-make-keymap
                    #'eat-self-input
                    '(:ascii :arrow :navigation :function)
                    '([?\C-c]))))
          (define-key map [?\C-c ?\C-c] #'eat-self-input)
          (define-key map [?\C-c ?\e] #'eat-self-input)
          (define-key map [remap mouse-yank-primary] #'eat-mouse-yank-primary)
          (define-key map [remap mouse-yank-secondary]
                      #'eat-mouse-yank-secondary)
          (define-key map [xterm-paste] #'eat-xterm-paste)
          map))
  (setcdr (assoc 'eat--eshell-process-running-mode minor-mode-map-alist)
          eat-eshell-emacs-mode-map)
  (setcdr (assoc 'eat--eshell-char-mode minor-mode-map-alist)
          eat-eshell-char-mode-map))

(defun meow-eat-eshell-setup-hooks ()
  "Ensure non-char-mode keybindings outside of insert mode."
  (add-hook 'meow-insert-enter-hook #'eat-eshell-char-mode nil t)
  (add-hook 'meow-insert-exit-hook #'eat-eshell-emacs-mode nil t))

(add-hook 'eat-eshell-mode-hook #'meow-eat-eshell-setup-hooks)


;;; Direnv

(eval-when-compile (require 'envrc))

(setopt envrc-direnv-executable (get-hermetic-executable "direnv"))

(defun ag--envrc-lighter ()
  "Generate custom `envrc-mode' lighter."
  (if envrc--running "🛠️"
    (pcase envrc--status
      ('error "🔥")
      ('denied "⛔")
      ('on "🏕️"))))

(setopt envrc-lighter '(" " (:eval (ag--envrc-lighter))))

(push `(,(rx bos "*envrc*" eos) always) display-buffer-alist)

(envrc-global-mode)

(defun envrc-refresh-dir-wrapper (orig-fun verb)
  "Refresh the cached env directory before calling ORIG-FUN with VERB."
  (unless envrc--env-dir
    (setq-local envrc--env-dir (envrc--find-env-dir)))
  (funcall orig-fun verb))

(advice-add #'envrc--run-direnv :around #'envrc-refresh-dir-wrapper)

(defun eshell-update-direnv ()
  "Update direnv state when switching eshell directory."
  (when envrc-mode (envrc-mode -1))
  (and (not (file-remote-p default-directory))
       (locate-dominating-file default-directory ".envrc")
       (envrc-mode)))

(add-hook 'eshell-directory-change-hook #'eshell-update-direnv)


;;; Term

(eval-when-compile (require 'term))

(with-eval-after-load 'term
  (set-keymap-parent term-raw-escape-map nil))

(add-hook 'term-mode-hook #'disable-nobreak-display)

(meow-term-enable)

(defvar-local term-enable-local-echo nil
  "Whether to emulate echo for inferiors without built-in echo.")

(defun term-toggle-local-echo ()
  "Toggle emulating echo for inferiors without built-in echo."
  (declare (modes term-mode))
  (interactive)
  (setq-local term-enable-local-echo (not term-enable-local-echo)))

(defvar-local term-line-ending "\n"
  "Line ending to use for sending to process in `term-mode'.")

(defun term-line-ending-sender (proc string)
  "Function to send PROC input STRING and line ending."
  (when term-enable-local-echo
    (term-emulate-terminal proc (concat string "\r\n")))
  (term-send-string proc (concat string term-line-ending)))

(setq term-input-sender #'term-line-ending-sender)

(with-eval-after-load 'term
  (define-key term-raw-map (kbd "RET")
              (lambda ()
                "Send line ending to the buffer's current process."
                (interactive)
                (term-send-raw-string term-line-ending))))

(defun term-line-ending-send-lf ()
  "Send `\\n' as line termination."
  (declare (modes term-mode))
  (interactive)
  (setq term-line-ending "\n"))

(defun term-line-ending-send-cr ()
  "Send `\\r' as line termination."
  (declare (modes term-mode))
  (interactive)
  (setq term-line-ending "\r"))

(defun term-line-ending-send-crlf ()
  "Send `\\r\\n' as line termination."
  (declare (modes term-mode))
  (interactive)
  (setq term-line-ending "\r\n"))

(defun term-line-ending-mode-line ()
  "Get mode line string for term line ending."
  (pcase term-line-ending
    ("\n" " LF")
    ("\r" " CR")
    ("\r\n" " CRLF")))

(put 'serial-term 'interactive-form
     '(interactive
       (list (read-file-name
              "Serial port: " "/dev/" "" t nil
              (lambda (file)
                (let* ((attr (file-attributes file 'string))
                       (type (string-to-char (file-attribute-modes attr)))
                       (group (file-attribute-group-id attr)))
                  (and (= type ?c)
                       (string= group "dialout")))))
             (let ((speed (completing-read
                           "Speed: "
                           '("nil" "115200" "9600" "1200" "2400" "4800" "19200"
                             "38400" "57600"))))
               (if (string= speed "nil") nil (string-to-number speed)))
             (not current-prefix-arg))))


;;; Eat

(setopt eat-term-scrollback-size (* 2 1024 1024)
        eat-very-visible-cursor-type '(t nil nil)
        eat-very-visible-vertical-bar-cursor-type '(bar nil nil)
        eat-very-visible-horizontal-bar-cursor-type '(hbar nil nil))

(cl-flet
    ((eat-pixel-scroll-sync (orig-fun windows)
       "Support `pixel-scroll-precision-mode' for Eat scroll synchronization.
Calls ORIG-FUN, then bottom-aligns the followed Eat WINDOWS."
       (let ((inhibit-redisplay t))
         (funcall orig-fun windows)
         (dolist (window windows)
           (when (and (windowp window) ; skip 'buffer symbol
                      (window-live-p window)
                      (bound-and-true-p pixel-scroll-precision-mode))
             (with-selected-window window
               (when-let* ((pixel-height (window-body-height nil t))
                           (screen-lines (window-screen-lines))
                           (_ (> screen-lines 0))
                           (line-height (round (/ pixel-height screen-lines)))
                           (_ (> line-height 0))
                           (remainder (mod pixel-height line-height))
                           (_ (> remainder 0))
                           (previous-start
                            (save-excursion
                              (goto-char (window-start))
                              (when (= (vertical-motion -1 window) -1) (point))))
                           (logical-start
                            (save-excursion
                              (goto-char previous-start)
                              (line-beginning-position)))
                           (hidden-height
                            (if (= logical-start previous-start) 0
                              (cdr (window-text-pixel-size window logical-start
                                                           previous-start))))
                           (vscroll (+ hidden-height (- line-height remainder))))
                 ;; Place fractional row at the top. A continuation-line window
                 ;; start is unstable as output changes, so express hidden
                 ;; wrapped rows as additional pixel vscroll.
                 (set-window-start window logical-start t)
                 (set-window-vscroll window vscroll t t)
                 (set-window-point window (eat-term-display-cursor eat-terminal)))))))))
  (dolist (fn (list #'eat--synchronize-scroll #'eat--eshell-synchronize-scroll))
    (advice-add fn :around #'eat-pixel-scroll-sync
                '((name . support-pixel-scroll)))))

(defvar-local ag--eat-synchronized-output-active nil
  "Non-nil while Eat is within a DEC synchronized output update.")

(defvar-local ag--eat-synchronized-output-tail ""
  "Eat output tail for handling split DEC synchronized output markers.")

(cl-flet
    ((eat-dec-synchronized-output (orig-fun process output)
       "Handle DEC synchronized output in OUTPUT for PROCESS.
Wraps ORIG-FUN."
       (if-let* ((buffer (process-buffer process))
                 ((buffer-live-p buffer)))
           (with-current-buffer buffer
             (let ((text (concat ag--eat-synchronized-output-tail output))
                   (pos 0))
               (while (string-match "\e\\[\\?2026\\([hl]\\)" text pos)
                 (setq ag--eat-synchronized-output-active
                       (eq (aref (match-string 1 text) 0) ?h)
                       pos (match-end 0)))
               (setq ag--eat-synchronized-output-tail
                     ;; A marker is eight bytes; save last 7
                     (substring text (max (- (length text) 7) 0))))
             (if ag--eat-synchronized-output-active
                 (let ((eat-minimum-latency 1.0)
                       (eat-maximum-latency 1.0))
                   (funcall orig-fun process output))
               (funcall orig-fun process output)))
         (funcall orig-fun process output))))
  (dolist (fn (list #'eat--filter #'eat--eshell-filter))
    (advice-add fn :around #'eat-dec-synchronized-output
                '((name . support-dec-synchronized-output)))))


;;; Compilation

(setopt compilation-scroll-output 'first-error
        project-compilation-buffer-name-function #'project-prefixed-buffer-name
        compilation-search-path '(nil "build/"))

(defun set-term-ansi-color ()
  "Set term env variable to enable color output."
  (setenv "TERM" "dumb-emacs-ansi"))

(add-hook 'compilation-mode-hook #'set-term-ansi-color)

(add-hook 'compilation-filter-hook #'ansi-color-compilation-filter)

(setopt ansi-osc-for-compilation-buffer t)

(add-hook 'compilation-filter-hook #'ansi-osc-compilation-filter)


;;; Project

(eval-when-compile (require 'project))

(setopt project-file-history-behavior 'relativize
        uniquify-dirname-transform #'project-uniquify-dirname-transform
        save-some-buffers-default-predicate #'save-some-buffers-root
        project-vc-extra-root-markers '(".project")
        project-list-exclude '("^/nix/store/"))

(defun project-nix-store (dir)
  "Return transient project if DIR is in the nix store."
  (when (string-prefix-p "/nix/store/" dir)
    (let ((store-path (string-remove-suffix
                       (string-trim-left dir "/nix/store/[^/]+")
                       dir)))
      (cons 'transient store-path))))

(with-eval-after-load 'project
  (require 'vc-git) ; project-find-file fails if vc-git is not loaded
  (add-hook 'project-find-functions #'project-nix-store 95)
  (keymap-set project-prefix-map "m" #'magit-project-status)
  (add-to-list 'project-switch-commands '(magit-project-status "Magit") t)
  (keymap-set project-prefix-map "R" #'rg-project)
  (add-to-list 'project-switch-commands '(rg-project "Ripgrep") t)
  (keymap-set project-prefix-map "A" #'agent-shell)
  (add-to-list 'project-switch-commands '(agent-shell "Agent-Shell") t))


;;; Eglot

(eval-when-compile (require 'eglot))

(setopt eglot-stay-out-of '(eldoc-documentation-strategy
                            flymake-diagnostic-functions)
        eglot-ignored-server-capabilities '(:documentOnTypeFormattingProvider
                                            :inlayHintProvider)
        eglot-semantic-token-types '("keyword")
        eglot-semantic-token-modifiers '("deprecated")
        eglot-autoshutdown t
        eglot-extend-to-xref t
        eglot-sync-connect nil
        eglot-events-buffer-config '(:size 0 :format short))

(push '(eglot (styles orderless)) completion-category-overrides)

(advice-add #'eglot-completion-at-point :around #'cape-wrap-nonexclusive)

(eval-when-compile (require 'yasnippet))

(with-eval-after-load 'yasnippet
  (hide-minor-mode 'yas-minor-mode)
  (setq yas-minor-mode-map (make-sparse-keymap)))

(setopt yas-keymap-disable-hook (list (lambda () completion-in-region-mode)))

(defun configure-eglot-mode ()
  "Handle setup/teardown of custom eglot config."
  (if (eglot-managed-p)
      (add-hook 'flymake-diagnostic-functions #'eglot-flymake-backend nil t)
    (remove-hook 'flymake-diagnostic-functions #'eglot-flymake-backend t)))

(add-hook 'eglot-managed-mode-hook #'configure-eglot-mode)

(defun enable-eglot ()
  "Enable eglot after local variables."
  (require 'eglot)
  (add-hook 'hack-local-variables-hook #'eglot-ensure nil t))

(defun enable-eglot-when-trusted ()
  "Enable eglot after local variables in trusted projects."
  (when (trusted-content-p)
    (enable-eglot)))

(setq eglot-server-programs nil)

(defun set-lsp-server (mode command &optional options)
  "Set COMMAND to eglot lsp server for MODE.
When `hermetic-executable-paths' has an entry for COMMAND, that path will be
used instead. OPTIONS sets server initialization options."
  (with-eval-after-load 'eglot
    (let* ((program (if (listp command) (car command) command))
           (tail `(,@(when (listp command) (cdr command))
                   ,@(when options `(:initializationOptions ,options))))
           (hermetic-program (get-hermetic-executable program t))
           (value (if hermetic-program `(,hermetic-program ,@tail)
                    `(,program ,@tail))))
      (push (cons mode value) eglot-server-programs))))

(with-eval-after-load 'eglot
  (require 'eglot-x)
  (eglot-x-setup))

(defconst my-jsonrpc-stderr-max-size (* 1024 1024))

(defun my-jsonrpc-truncate-stderr (&rest _)
  "Truncate jsonrpc stderr buffer."
  (when (> (buffer-size) my-jsonrpc-stderr-max-size)
    (let ((inhibit-read-only t)
          (inhibit-modification-hooks t))
      (delete-region (point-min)
                     (- (point-max) (/ my-jsonrpc-stderr-max-size 2))))))

(defun my-jsonrpc-cap-stderr (connection &rest _)
  "Set up truncation for jsonrpc CONNECTION's stderr buffer."
  (when-let* ((buffer (ignore-errors (jsonrpc-stderr-buffer connection))))
    (with-current-buffer buffer
      (add-hook 'after-change-functions #'my-jsonrpc-truncate-stderr nil t))))

(with-eval-after-load 'jsonrpc
  (add-hook 'jsonrpc-event-hook #'my-jsonrpc-cap-stderr))


;;; Tree-sitter

(setopt treesit-auto-install-grammar 'never
        treesit-enabled-modes t)

(cl-flet ((defun-ts-disp (name disp)
            (let ((sym (concat "ts-disp-" (symbol-name name))))
              (defalias (intern sym)
                (lambda (node &rest _)
                  (with-silent-modifications
                    (add-text-properties (treesit-node-start node)
                                         (treesit-node-end node)
                                         `( display ,disp
                                            ag-manage-display t))))))))
  (dolist (elem '((lteq . "≤")
                  (gteq . "≥")
                  (neq . "≠")
                  (lshift . "«")
                  (rshift . "»")
                  (lshifteq . "«=")
                  (rshifteq . "»=")
                  (arrow . "→")
                  (arrow2 . "⇒")
                  (ldquote . "“")
                  (rdquote . "”")
                  (lquote . "‘")
                  (rquote . "’")))
    (defun-ts-disp (car elem) (cdr elem))))


;;; Rg

(setopt rg-executable (get-hermetic-executable "rg"))


;;; Vale

(eval-when-compile (require 'flymake-vale))

(setopt flymake-vale-modes '( text-mode markdown-mode org-mode latex-mode
                              typst-ts-mode message-mode)
        flymake-vale-program (get-hermetic-executable "vale"))

(add-hook 'find-file-hook 'flymake-vale-maybe-load)


;;; Formatting

(defvar-local format-region-function #'indent-region
  "Function to use for formatting region.")

(defvar-local format-buffer-function nil
  "Function to use for formatting buffer.")

(defun format-region ()
  "Format the current region using the configured formatter."
  (interactive)
  (if (region-active-p)
      (if format-region-function
          (funcall format-region-function
                   (region-beginning) (region-end))
        (user-error "Region formatting not supported!"))
    (format-buffer)))

(defun format-buffer ()
  "Format the current buffer using the configured formatter."
  (interactive)
  (cond (format-buffer-function
         (funcall format-buffer-function))
        (format-region-function
         (funcall format-region-function (point-min) (point-max)))))

(dolist (sym '(format-region format-buffer))
  (put sym 'completion-predicate (completion-pred (not buffer-read-only))))

(define-minor-mode format-on-save-mode
  "Minor mode for automatically formatting before saving."
  :lighter " 🧹"
  (if format-on-save-mode
      (add-hook 'before-save-hook #'format-buffer nil t)
    (remove-hook 'before-save-hook #'format-buffer t)))


;;; Transient

(setopt transient-default-level 7)

(advice-add #'transient-save-values :override #'ignore)

(eval-when-compile (require 'transient))

(with-eval-after-load 'transient
  (setq transient-values
        '((magit-rebase "--autosquash" "--autostash" "--update-refs")
          (magit-fetch "--prune")
          (magit-patch-create "--zero-commit" "--no-signature"))))


;;; Magit

(setopt git-commit-redundant-bindings nil
        magit-diff-refine-hunk 'all
        magit-view-git-manual-method 'man
        transient-save-history nil
        magit-save-repository-buffers 'dontask
        magit-delete-by-moving-to-trash nil
        git-commit-summary-max-length 50
        magit-no-message '("Turning on ")
        magit-wip-mode-lighter ""
        magit-process-apply-ansi-colors 'filter
        magit-ediff-dwim-show-on-hunks t
        magit-git-executable (get-hermetic-executable "git")
        magit-perl-executable (get-hermetic-executable "perl"))

(with-eval-after-load 'magit
  (magit-todos-mode))

(with-eval-after-load 'magit-mode
  (add-hook 'after-save-hook 'magit-after-save-refresh-status t))

(with-eval-after-load 'magit-status
  (add-hook 'magit-status-sections-hook #'magit-insert-worktrees t))

(with-eval-after-load 'magit-commit
  (transient-replace-suffix 'magit-commit 'magit-commit-autofixup
    '("x" "Absorb changes" magit-commit-absorb))
  (remove-hook 'server-switch-hook #'magit-commit-diff)
  (remove-hook 'with-editor-filter-visit-hook #'magit-commit-diff))

(with-eval-after-load 'magit-patch
  (transient-append-suffix
    'magit-patch-create
    'magit-format-patch:--output-directory
    '("C-m f" "Show full object names" "--full-index"))
  (transient-append-suffix
    'magit-patch-create
    "C-m f"
    '("C-m a" "Abbreviate object names" "--abbrev="
      :reader transient-read-number-N+))
  (transient-append-suffix
    'magit-patch-create
    "C-m s"
    '("C-m a" "Zero commit hashes" "--zero-commit"))
  (transient-append-suffix
    'magit-patch-create
    "C-m z"
    '("C-m s" "Omit signature" "--no-signature")))

(defun configure-magit-mode ()
  "Set buffer-local configurations for `magit-mode'."
  (setq truncate-lines nil))

(add-hook 'magit-mode-hook #'configure-magit-mode)

(defun meow-magit-movement-configure ()
  "Set j/k in motion mode for `magit'."
  (setq meow-motion-next-function #'magit-section-forward
        meow-motion-prev-function #'magit-section-backward))

(add-hook 'magit-mode-hook #'meow-magit-movement-configure)

;; Magit needs keybindings early for command hints in git-rebase-todo buffers.
(with-eval-after-load 'git-rebase
  (add-hook 'git-rebase-mode-hook #'meow-motion-mode))

(defun configure-git-commit-mode ()
  "Set buffer-local configurations for `git-commit-mode'."
  (setq fill-column 72))

(add-hook 'git-commit-mode-hook #'configure-git-commit-mode)

(magit-wip-mode)


;;; Diff

(setopt diff-font-lock-syntax nil)

;; mbox files output by `b4 am' use mbx extension.
(add-to-list 'auto-mode-alist `(,(rx ".mbx" eos) . diff-mode))


;;; Ediff

(setopt ediff-window-setup-function #'ediff-setup-windows-plain
        ediff-split-window-function #'split-window-horizontally)

(advice-add #'ediff-quit :around #'y-or-n-p-always-y-wrapper)


;;; Which-key

(setopt which-key-idle-delay 0.5
        which-key-show-early-on-C-h t
        which-key-compute-remaps t
        which-key-sort-order 'which-key-local-then-key-order
        which-key-sort-uppercase-first nil
        which-key-unicode-correction 0
        which-key-side-window-max-height 0.5
        which-key-allow-imprecise-window-fit nil
        which-key-show-transient-maps t
        which-key-lighter "")

(which-key-mode)


;;; Dired

(setopt wdired-allow-to-change-permissions t)


;;; Proced

(eval-when-compile (require 'proced))

(setopt proced-auto-update-interval 3
        proced-auto-update-flag t
        proced-tree-flag t
        proced-format 'custom
        proced-filter 'non-kernel)

(with-eval-after-load 'proced
  (add-to-list 'proced-format-alist
               '(custom pid user nice pcpu pmem tree (args comm)))
  (add-to-list 'proced-filter-alist
               '(non-kernel
                 (args . (lambda (arg)
                           (not (string-match "\\`\\[.*]\\'" arg)))))))

(add-hook 'proced-mode-hook #'set-header-fixed-pitch)


;;; Eldoc

(setopt eldoc-documentation-strategy #'eldoc-documentation-compose
        eldoc-echo-area-prefer-doc-buffer t
        eldoc-minor-mode-string "")

(defun ag--eldoc-help-at-pt-doc-buffer (callback &rest _)
  "Send help at point to CALLBACK for displaying in doc buffer."
  (when-let* ((help (help-at-pt-kbd-string)))
    (funcall callback (substitute-command-keys help) :echo 'skip)))

(defun ag-eldoc-doc-buffer-show-help-at-pt ()
  "Add full help at point to the Eldoc doc buffer."
  (add-hook 'eldoc-documentation-functions
            #'ag--eldoc-help-at-pt-doc-buffer 90 t))


;;; Flymake

(setopt flymake-mode-line-format nil
        flymake-suppress-zero-counters t)

(add-hook 'prog-mode-hook 'flymake-mode)


;;; Help

(advice-add #'help-buffer :override
            (lambda ()
              "Return new buffer. Ignores `help-xref-following'."
              (get-buffer-create "*Help*"))
            '((name . help-xref-dont-reuse-buffer)))

(add-hook 'help-fns-describe-function-functions
          #'shortdoc-help-fns-examples-function)


;;; Info

(setopt Info-additional-directory-list load-path)

(add-hook 'Info-mode-hook #'variable-pitch-mode)

(defun meow-info-movement-configure ()
  "Set j/k in motion mode for `Info-mode'."
  (setq meow-motion-next-function #'Info-scroll-up
        meow-motion-prev-function #'Info-scroll-down))

(add-hook 'Info-mode-hook #'meow-info-movement-configure)

(font-lock-add-keywords
 'Info-mode
 '(("^[ -]*" 0 'fixed-pitch append)))


;;; Man

(setopt Man-width-max nil
        Man-support-remote-systems t)

(defun ag-man-init ()
  "Apply configuration for a `Man-mode' buffer."
  (visual-wrap-prefix-mode -1))

(add-hook 'Man-mode-hook #'ag-man-init)
(add-hook 'Man-mode-hook #'variable-pitch-mode)

;; Use monospace for lines with box-drawing characters
(font-lock-add-keywords
 'Man-mode
 '(("^.*[\u2500-\u257F].*" 0 'fixed-pitch append)))


;;; Shortdoc

(add-hook 'shortdoc-mode-hook #'variable-pitch-mode)

(font-lock-add-keywords
 'shortdoc-mode
 '(("^ *" 0 'fixed-pitch append)
   (" ?[(⇒→].*" 0 'fixed-pitch append)
   ("^[a-zA-Z].*" 0 'info-title-3 append)))

(setf (alist-get 'shortdoc-mode meow-mode-state-list) 'normal)


;;; Elisp

(setq elisp-flymake-byte-compile-load-path
      (append elisp-flymake-byte-compile-load-path load-path))
(setopt elisp-fontify-semantically t
        rainbow-x-colors nil)

(define-key emacs-lisp-mode-map [remap display-local-help]
            #'eldoc-doc-buffer)
(define-key lisp-interaction-mode-map [remap display-local-help]
            #'eldoc-doc-buffer)

(add-hook 'emacs-lisp-mode-hook #'display-page-breaks-as-lines)
(add-hook 'emacs-lisp-mode-hook #'format-on-save-mode)
(add-hook 'emacs-lisp-mode-hook #'cursor-sensor-mode)

(add-hook 'emacs-lisp-mode-hook #'ag-eldoc-doc-buffer-show-help-at-pt)
(add-hook 'lisp-interaction-mode-hook #'ag-eldoc-doc-buffer-show-help-at-pt)

(advice-add #'elisp--company-doc-buffer :around
            (lambda (orig-fun &rest args)
              "Use different help buffer for completion docs."
              (cl-letf (((symbol-function #'help-buffer)
                         (lambda ()
                           (get-buffer-create " *help-company-doc-buffer*"))))
                (apply orig-fun args)))
            '((name . custom-help-buffer)))

(defun theme-enable-rainbow-mode ()
  "Enable `rainbow-mode' in Emacs themes."
  (when (and buffer-file-name
             (string-match-p "-theme\\.el$" buffer-file-name))
    (rainbow-mode)))

(add-hook 'emacs-lisp-mode-hook #'theme-enable-rainbow-mode)


;;; Org

(setopt org-ellipsis " ▼"
        org-babel-load-languages '((emacs-lisp . t)
                                   (C . t)
                                   (shell . t)))

(defun org-babel-apply-ansi-color ()
  "Hook function to apply ansi colors to `org-babel' result."
  (defvar ansi-color-context-region)
  (let ((ansi-color-context-region nil))
    (save-excursion
      (goto-char (org-babel-where-is-src-block-result))
      (ansi-color-apply-on-region (point) (org-babel-result-end)))))

(add-hook 'org-babel-after-execute-hook #'org-babel-apply-ansi-color)


;;; Markdown

(eval-when-compile (require 'markdown-mode))

(setopt markdown-asymmetric-header t
        markdown-fontify-code-blocks-natively t
        markdown-ordered-list-enumeration nil
        markdown-disable-tooltip-prompt t
        markdown-command '("pandoc" "--from=gfm" "--to=html5"))

(advice-add #'markdown-fontify-hrs :around
            (lambda (orig-fun &rest args)
              "Use `fill-column' for hr width."
              (cl-letf (((symbol-function #'window-body-width)
                         (lambda (&rest _) (1+ fill-column))))
                (apply orig-fun args)))
            '((name . fixed-hr-length)))

(defun markdown-set-page-delimiter ()
  "Set `page-delimiter' to a markdown thematic break."
  (setq-local page-delimiter markdown-regex-hr))

(add-hook 'markdown-mode-hook #'markdown-set-page-delimiter)

(add-to-list 'auto-mode-alist `(,(rx ".md" eos) . gfm-mode))


;;; Typst

(set-lsp-server 'typst-ts-mode "tinymist")
(add-hook 'typst-ts-mode-hook #'enable-eglot)


;;; Nix

(require 'reformatter)

(set-lsp-server 'nix-mode '("nixd" "--log=error"))

(reformatter-define nix-fmt-format
  :program "nix"
  :args `("fmt" ,input-file)
  :stdin nil
  :stdout nil
  :input-file (reformatter-temp-file-in-current-directory ".nix")
  :mode nil)

(defun nix-formatter-configure ()
  "Configure formatters for Nix files asynchronously."
  (let ((buffer (current-buffer)))
    (make-process
     :name "nix-formatter-configure" :buffer nil :noquery t
     :command '("nix" "eval" ".#formatter" "--apply" "x: assert x != {}; true")
     :sentinel
     (lambda (process _)
       (when (and (eq (process-status process) 'exit)
                  (zerop (process-exit-status process))
                  (buffer-live-p buffer))
         (with-current-buffer buffer
           (setq format-region-function #'indent-region
                 format-buffer-function #'nix-fmt-format-buffer)
           (format-on-save-mode)))))))

(add-hook 'nix-mode-hook #'enable-eglot)
(add-hook 'nix-mode-hook #'nix-formatter-configure)

(dolist (sym '(nix-mode-format nix-format-buffer))
  (put sym 'completion-predicate #'ignore))

(defun nix-shebang-set-shell-type ()
  "Set `sh-mode' shell type to `nix-shell' interpreter."
  (when (save-excursion (goto-char (point-min))
                        (looking-at "#! */usr/bin/env nix-shell"))
    (sh-set-shell (nix-shebang-get-interpreter))
    (add-hook 'hack-local-variables-hook #'nix-shebang-set-shell-type nil t)))

(add-hook 'sh-mode-hook #'nix-shebang-set-shell-type)

(autoload 'nix-shebang-mode "nix-shebang" nil t)
(add-to-list 'interpreter-mode-alist '("nix-shell" . nix-shebang-mode))

(add-hook 'nix-repl-mode-hook #'comint-disable-echo)


;;; GDB

(setopt gdb-debuginfod-enable-setting nil
        gud-chdir-before-run nil
        gud-highlight-current-line t
        gdb-display-io-buffer nil)


;;; Scheme

(eval-when-compile (require 'geiser-mode))

(setopt geiser-repl-per-project-p t
        geiser-mode-start-repl-p t
        geiser-guile-binary (get-hermetic-executable "guile"))

(with-eval-after-load 'geiser-mode
  (define-key geiser-mode-map [remap display-local-help]
              #'geiser-doc-symbol-at-point))


;;; Rust

(eval-when-compile (require 'rust-ts-mode))

(set-lsp-server 'rust-ts-mode "rust-analyzer")

(setq rust-ts-mode-prettify-symbols-alist nil
      rust-ts-mode-fontify-number-suffix-as-type t)

(with-eval-after-load 'eglot
  (push-default '(:rust-analyzer
                  (:diagnostics (:enable nil)
                                :check (:command "clippy")))
                eglot-workspace-configuration))

(defvar rustfmt-program (get-hermetic-executable "rustfmt")
  "Program used to format Rust buffers.")

(reformatter-define rust-format
  :program rustfmt-program
  :mode nil)

(defun rust-formatter-configure ()
  "Configure formatters for Rust files."
  (setq format-region-function #'indent-region
        format-buffer-function #'rust-format-buffer)
  (format-on-save-mode))

(defun rust-ts-add-custom-rules ()
  "Add additional highlighting rules for `rust-ts-mode'."
  (ag-clear-managed-display-props)
  (setq-local
   treesit-font-lock-settings
   (append treesit-font-lock-settings
           (treesit-font-lock-rules
            :language 'rust :feature 'custom :override t
            `((macro_invocation
               macro: ((identifier) @builtin-macro
                       (:match ,(rx-to-string
                                 `(seq bol
                                       (or ,@rust-ts-mode--builtin-macros)
                                       eol))
                               @builtin-macro))
               "!" @font-lock-builtin-face))
            :language 'rust :feature 'prettify
            '((binary_expression "<=" @ts-disp-lteq)
              (binary_expression ">=" @ts-disp-gteq)
              (binary_expression "!=" @ts-disp-neq)
              (binary_expression "<<" @ts-disp-lshift)
              (binary_expression ">>" @ts-disp-rshift)
              (compound_assignment_expr "<<=" @ts-disp-lshifteq)
              (compound_assignment_expr ">>=" @ts-disp-rshifteq)
              (function_item "->" @ts-disp-arrow)
              (function_signature_item "->" @ts-disp-arrow)
              (match_arm "=>" @ts-disp-arrow2)
              (macro_rule "=>" @ts-disp-arrow2))))))

(defun rust-ts-disable-flymake ()
  "Disable `rust-ts-flymake'."
  (remove-hook 'flymake-diagnostic-functions #'rust-ts-flymake t))

(add-hook 'rust-ts-mode-hook #'enable-eglot-when-trusted)
(add-hook 'rust-ts-mode-hook #'rust-formatter-configure)
(add-hook 'rust-ts-mode-hook #'rust-ts-add-custom-rules)
(add-hook 'rust-ts-mode-hook #'cargo-minor-mode)
(add-hook 'rust-ts-mode-hook #'rust-ts-disable-flymake)
(add-hook 'rust-ts-mode-hook #'hs-minor-mode)

(add-hook 'toml-ts-mode-hook #'cargo-minor-mode)

(with-eval-after-load 'cargo
  (hide-minor-mode 'cargo-minor-mode))


;;; C/C++

(set-lsp-server '(c-ts-mode c++-ts-mode) "clangd")

(defun c-formatter-configure ()
  "Configure formatters for C and C++ files."
  (when (locate-dominating-file default-directory ".clang-format")
    (setq format-region-function #'clang-format-region
          format-buffer-function #'clang-format-buffer)
    (format-on-save-mode)))

(put 'clang-format 'completion-predicate #'ignore)

(defun c-configure-semantic-tokens ()
  "Configure semantic tokens for C/C++."
  (setq-local eglot-semantic-token-types
              `("macro" . ,eglot-semantic-token-types)))

(defun c-ts-add-custom-rules ()
  "Add additional highlighting rules for `c-ts-mode' and `c++-ts-mode'."
  (let ((mode (if (eq major-mode 'c++-ts-mode) 'cpp 'c)))
    (ag-clear-managed-display-props)
    (setq-local
     treesit-font-lock-settings
     (append treesit-font-lock-settings
             (treesit-font-lock-rules
              :language mode :feature 'attribute :override t
              '((attribute_declaration) @font-lock-keyword-face)
              :language mode :feature 'prettify
              `((binary_expression "<=" @ts-disp-lteq)
                (binary_expression ">=" @ts-disp-gteq)
                (binary_expression "!=" @ts-disp-neq)
                (binary_expression "<<" @ts-disp-lshift)
                (binary_expression ">>" @ts-disp-rshift)
                (assignment_expression "<<=" @ts-disp-lshifteq)
                (assignment_expression ">>=" @ts-disp-rshifteq)
                (field_expression "->" @ts-disp-arrow)
                (string_literal ("\"" @ts-disp-ldquote) (_)
                                ("\"" @ts-disp-rdquote))
                ,@(when (eq mode 'cpp)
                    '((operator_name "->" @ts-disp-arrow)))))))))

(defun ag-c-rainbow-delimiters-pick-face (depth match loc)
  "Stop rainbow-delimiters from coloring C23 attribute brackets.
DEPTH, MATCH, and LOC are passed to `rainbow-delimiters-default-pick-face'."
  (unless (member (treesit-node-type (treesit-node-at loc)) '("[[" "]]"))
    (rainbow-delimiters-default-pick-face depth match loc)))

(defun ag-c-configure-rainbow-delimiters ()
  "Enable C rainbow-delimiters config."
  (setq-local rainbow-delimiters-pick-face-function
              #'ag-c-rainbow-delimiters-pick-face))

(defun c-flymake-containing-makefile-check-syntax ()
  "`flymake' command for checking with `make check-syntax'."
  (let* ((project (project-current))
         (dir (file-name-directory buffer-file-name))
         (header (equal (downcase (substring
                                   (file-name-extension buffer-file-name)
                                   0 1))
                        "h"))
         (filetype (cond ((derived-mode-p '(c++-ts-mode c++-mode))
                          (if header "c++-header" "c++"))
                         (t (if header "c-header" "c")))))
    `("make" ,@(if project `("-C" ,(project-root project)))
      "check-syntax"
      ,(format "CHK_SOURCES=-x %s -iquote %s -c -"
               filetype (shell-quote-argument dir)))))

(setopt flymake-cc-command #'c-flymake-containing-makefile-check-syntax)

(dolist (hook '(c-ts-mode-hook c++-ts-mode-hook))
  (add-hook hook #'enable-eglot)
  (add-hook hook #'c-configure-semantic-tokens)
  (add-hook hook #'c-formatter-configure)
  (add-hook hook #'c-ts-add-custom-rules)
  (add-hook hook #'ag-c-configure-rainbow-delimiters))

(eval-when-compile (require 'cmake-mode))

(with-eval-after-load 'cmake-ts-mode
  (require 'cmake-mode))

(defun use-cmake-mode-syntax-propertize-function ()
  "Use cmake-mode's `syntax-propertize-function'."
  (setq-local syntax-propertize-function cmake--syntax-propertize-function))

(add-hook 'cmake-ts-mode-hook #'use-cmake-mode-syntax-propertize-function)


;;; Python

(set-lsp-server 'python-ts-mode "pylsp")
(add-hook 'python-ts-mode-hook #'enable-eglot-when-trusted)


;;; Javascript

(setopt js-indent-level 2)


;;; Zig

(set-lsp-server 'zig-ts-mode "zls")

(reformatter-define zig-format
  :program "zig"
  :args '("fmt" "--stdin")
  :mode nil)

(defun zig-formatter-configure ()
  "Configure formatters for Zig files."
  (setq format-region-function #'indent-region
        format-buffer-function #'zig-format-buffer)
  (format-on-save-mode))

(defun zig-zls-autofix ()
  "Apply zls autofixes for unused variables."
  (when (eglot-managed-p)
    (eglot-code-actions nil nil "source.fixAll" t)))

(defun zig-zls-autofix-on-save ()
  "Enable zls autofixes automatically when saving."
  (add-hook 'before-save-hook #'zig-zls-autofix nil t))

(add-hook 'zig-ts-mode-hook #'enable-eglot-when-trusted)
(add-hook 'zig-ts-mode-hook #'zig-formatter-configure)
(add-hook 'zig-ts-mode-hook #'zig-zls-autofix-on-save)


;;; Haskell

(setopt haskell-process-suggest-remove-import-lines t
        haskell-process-auto-import-loaded-modules t
        haskell-process-log t)

(defun haskell-formatter-configure ()
  "Configure formatters for Haskell files."
  (setq format-region-function nil
        format-buffer-function #'haskell-mode-stylish-buffer)
  (format-on-save-mode))

(add-hook 'haskell-mode-hook #'interactive-haskell-mode)
(add-hook 'haskell-mode-hook #'enable-eglot-when-trusted)
(add-hook 'haskell-mode-hook #'haskell-formatter-configure)


;;; Java

(set-lsp-server 'java-ts-mode "jdtls"
                '(:extendedClientCapabilities (:classFileContentsSupport t)))
(add-hook 'java-ts-mode-hook #'enable-eglot-when-trusted)

(cl-defmethod eglot-execute :around (server action)
  "Eclipse JDT breaks spec and replies with edits as arguments."
  (if (equal (plist-get action :command) "java.apply.workspaceEdit")
      (mapc (lambda (edit)
              (eglot--apply-workspace-edit server edit this-command))
            (plist-get action :arguments))
    (cl-call-next-method)))

(defun jdt-file-name-handler (_ &rest args)
  ;; checkdoc-params: (args)
  "Support Eclipse jdtls `jdt://' uri scheme."
  (let* ((uri (car args))
         (cache-dir (expand-file-name ".eglot-java" (temporary-file-directory)))
         (source-file
          (expand-file-name
           (file-name-concat
            cache-dir
            (save-match-data
              (when (string-match "jdt://contents/\\(.*?\\)/\\(.*\\)\.class\\?"
                                  uri)
                (format "%s.java" (replace-regexp-in-string
                                   "/" "." (match-string 2 uri) t t))))))))
    (unless (file-readable-p source-file)
      (let ((content (jsonrpc-request (eglot-current-server)
                                      :java/classFileContents
                                      (list :uri uri))))
        (unless (file-directory-p cache-dir) (make-directory cache-dir t))
        (with-temp-file source-file (insert content))))
    source-file))

(add-to-list 'file-name-handler-alist '("\\`jdt://" . jdt-file-name-handler))


;;; Lean

(setopt nael-eglot-contact `(,(get-hermetic-executable "lake") "serve"))

(add-hook 'nael-mode-hook #'abbrev-mode)
(add-hook 'nael-mode-hook #'enable-eglot-when-trusted)


;;; Yaml

(set-lsp-server 'yaml-ts-mode '("yaml-language-server" "--stdio"))
(add-hook 'yaml-ts-mode-hook #'enable-eglot)

(define-derived-mode cfn-mode yaml-ts-mode "CloudFormation"
  "Major mode for AWS CloudFormation YAML templates.")

(add-to-list 'magic-mode-alist
             `(,(rx bos
                    (* (seq (* blank) (opt (seq "#" (* nonl))) "\n"))
                    "AWSTemplateFormatVersion:")
               . cfn-mode))

(set-lsp-server '(cfn-mode :language-id "yaml") '("cfn-lsp-server" "--stdio"))


;;; Toml

(set-lsp-server 'toml-ts-mode '("tombi" "lsp"))
(add-hook 'toml-ts-mode-hook #'enable-eglot)


;;; Sh

(setopt sh-shellcheck-program (get-hermetic-executable "shellcheck"))


;;; PDF

(pdf-loader-install)

(add-hook 'pdf-view-mode-hook #'pdf-view-themed-minor-mode)
(add-hook 'pdf-view-mode-hook #'pdf-view-roll-minor-mode)


;;; OpenSCAD

(setopt scad-command (get-hermetic-executable "openscad"))


;;; Agent Shell

(eval-when-compile (require 'agent-shell))

(setopt agent-shell-show-welcome-message nil
        agent-shell-header-style 'text
        agent-shell-show-busy-indicator nil
        agent-shell-dot-subdir-function #'agent-shell-cache-dir
        agent-shell-inhibit-system-sleep nil
        agent-shell-session-strategy 'new
        agent-shell-show-config-icons nil
        agent-shell-confirm-interrupt nil
        agent-shell-preferred-agent-config 'codex
        agent-shell-openai-default-session-mode-id "read-only"
        agent-shell-openai-codex-acp-command
        `(,(get-hermetic-executable "codex-acp")))

(with-eval-after-load 'agent-shell
  (advice-add
   #'agent-shell--make-button :around
   (lambda (orig-fun &rest args)
     "Use `customize-button' faces for boxed buttons."
     (let ((button (apply orig-fun args)))
       (when (or (not (plist-member args :boxed))
                 (plist-get args :boxed))
         (add-text-properties 0 (length button)
                              '( face custom-button
                                 mouse-face custom-button-mouse)
                              button))
       button))
   '((name . use-custom-button-face))))

(with-eval-after-load 'shell-maker
  (advice-add
   #'shell-maker--should-auto-scroll-p :override
   (lambda ()
     "Check auto-scroll without forcing redisplay/fontification."
     (and (eobp)
          (cl-every (lambda (window)
                      (when-let* ((end (window-end window)))
                        (>= (1+ end) (point-max))))
                    (get-buffer-window-list nil 'no-mini))))
   '((name . avoid-forcing-redisplay-fontification)))

  (advice-add #'shell-maker--write-input-ring-history :override #'ignore)
  (advice-add
   #'shell-maker--read-input-ring-history :override
   (lambda (_config)
     (setq-local comint-input-ring
                 (make-ring (min 1500 comint-input-ring-size)))
     (setq-local comint-input-ring-file-name nil)
     (setq-local comint-input-ignoredups t))
   '((name . skip-creating-config-dir))))

(advice-add
 #'agent-shell--filter-buffer-substring :around
 (lambda (orig-fun &rest args)
   "Preserve face properties in copied text."
   (let ((clean-substring
          (lambda (string &optional from to)
            (let* ((text (substring string from to))
                   (len (length text))
                   (pos 0))
              (while (< pos len)
                (let ((next (or (next-property-change pos text len) len))
                      (face (get-text-property pos 'face text))
                      (fl-face (get-text-property pos 'font-lock-face text)))
                  (set-text-properties
                   pos next
                   `(,@(when face `(face ,face))
                     ,@(when fl-face `(font-lock-face ,fl-face)))
                   text)
                  (setq pos next)))
              text))))
     (advice-add #'substring-no-properties :override clean-substring)
     (unwind-protect (apply orig-fun args)
       (advice-remove #'substring-no-properties clean-substring))))
 '((name . preserve-face-properties)))

;; If an agent outputs Activity during active configuration requests at startup,
;; it breaks the insertion of startup sections above the prompt, and leaves an
;; unusable prompt in the middle of the startup sections.
(advice-add
 'agent-shell--update-fragment :filter-args
 (lambda (args)
   "Prevent startup Activity from breaking prompt."
   (when-let* ((state (plist-get args :state))
               (_ (equal (plist-get args :group-label)
                         agent-shell--activity-group-label))
               (buffer (map-elt state :buffer))
               (_ (buffer-live-p buffer))
               (_ (with-current-buffer buffer
                    (and comint-last-prompt
                         (agent-shell--live-input-prompt-p comint-last-prompt)
                         (not (seq-some (lambda (request)
                                          (equal (map-elt request :method)
                                                 "session/prompt"))
                                        (map-elt state :active-requests)))))))
     (setq args (plist-put args :above-last-prompt t)))
   args)
 '((name . keep-activity-above-prompt)))

(custom-theme-set-faces
 'user
 '(agent-shell-model ((t (:inherit (font-lock-function-name-face)))))
 '(agent-shell-buffer-name ((t (:inherit (mode-line-buffer-id)))))
 '(agent-shell-session-title ((t (:inherit (bold)))))
 '(agent-shell-session-date ((t (:inherit (shadow)))))
 '(agent-shell-section-heading ((t (:inherit (dired-header)))))
 '(agent-shell-section-annotation ((t (:inherit (shadow)))))
 '(agent-shell-thought-body ((t (:inherit (shadow)))))
 '(agent-shell-secondary ((t (:inherit (shadow)))))
 '(agent-shell-pending ((t (:inherit (shadow)))))
 '(agent-shell-viewport-prompt ((t (:inherit (comint-highlight-input)))))
 '(agent-shell-viewport-status-view ((t (:inherit (shadow)))))
 '(agent-shell-markdown-table-border ((t (:inherit (shadow)))))
 '(agent-shell-markdown-table-zebra ((t (:inherit (hl-line)))))
 '(agent-shell-markdown-list-marker ((t (:inherit (shadow))))))


;;; Present

(defun narrow-prior-page ()
  "Widen then narrow to the previous page."
  (interactive)
  (let ((inhibit-redisplay t))
    (widen)
    (backward-page 2)
    (narrow-to-page)))

(defun narrow-next-page ()
  "Widen then narrow to the next page."
  (interactive)
  (let ((inhibit-redisplay t))
    (widen)
    (forward-page)
    (narrow-to-page)))

(defvar presentation-mode--exit-hook nil
  "Hook run when exiting `presentation-mode'.")

(define-minor-mode presentation-mode
  "Present a buffer as a slideshow, delimiting with page breaks."
  :lighter " Present"
  :keymap (let ((map (make-sparse-keymap)))
            (define-key map (kbd "<prior>") #'narrow-prior-page)
            (define-key map (kbd "<next>") #'narrow-next-page)
            map)
  (if presentation-mode
      (let ((inhibit-redisplay t))
        (text-scale-set 5)
        (when display-fill-column-indicator-mode
          (display-fill-column-indicator-mode -1)
          (add-hook 'presentation-mode--exit-hook
                    #'display-fill-column-indicator-mode nil t))
        (when flyspell-mode
          (flyspell-mode -1)
          (add-hook 'presentation-mode--exit-hook
                    #'flyspell-mode nil t))
        (when (eq major-mode 'markdown-mode)
          (unless markdown-hide-markup
            (markdown-toggle-markup-hiding 1)
            (add-hook 'presentation-mode--exit-hook
                      (lambda () (markdown-toggle-markup-hiding -1)) nil t))
          (unless markdown-header-scaling
            (markdown-update-header-faces t)
            (add-hook 'presentation-mode--exit-hook
                      #'markdown-update-header-faces nil t))
          (markdown-display-inline-images))
        (when (eq major-mode 'org-mode)
          (unless (and (boundp 'org-indent-mode)
                       org-indent-mode)
            (org-indent-mode)
            (add-hook 'presentation-mode--exit-hook
                      (lambda () (org-indent-mode -1)) nil t))
          (org-display-inline-images))
        (narrow-to-page))
    (let ((inhibit-redisplay t))
      (widen)
      (text-scale-set 0)
      (run-hooks 'presentation-mode--exit-hook)
      (setq presentation-mode--exit-hook nil))))


;;; Commands

(defun reload-buffer ()
  "Kill current buffer and reopen its visited file."
  (interactive)
  (let ((file buffer-file-name)
        (prev-point (point))
        (prev-window-start (window-start))
        (inhibit-redisplay t))
    (kill-buffer)
    (find-file file)
    (goto-char prev-point)
    (set-window-start nil prev-window-start)))

(defun dupe-file-buffer ()
  "Edit current file, in a separate buffer in another window."
  (interactive)
  (unless buffer-file-name
    (user-error "Current buffer is not visiting a file"))
  (let ((file buffer-file-name))
    (cl-letf (((symbol-function #'get-file-buffer) #'ignore)
              ((symbol-function #'find-buffer-visiting) #'ignore))
      (find-file-other-window file))))

(defun buffer-stats ()
  "Message info about buffer/point/region size/position/etc."
  (interactive)
  (message
   (concat "Point: line %d, col %d, pos %d\n"
           "Buffer: %d chars, %d lines"
           (when (region-active-p)
             (let* ((region-lines (count-lines (region-beginning) (region-end)))
                    (start-line (count-lines (point-min) (region-beginning)))
                    (end-line (1- (+ region-lines start-line)))
                    (start-col (save-excursion
                                 (set-window-point nil (region-beginning))
                                 (current-column)))
                    (end-col (save-excursion
                               (set-window-point nil (region-end))
                               (current-column))))
               (format "\nRegion: %d chars, %d lines, %d cols [%d:%d - %d:%d]"
                       (- (region-end) (region-beginning))
                       region-lines (- end-col start-col)
                       start-line start-col
                       end-line end-col))))
   (1+ (array-current-line)) (current-column) (point)
   (buffer-size) (count-lines (point-min) (point-max))))

(defun apply-ansi-colors-on-buffer ()
  "Apply ansi color sequences in the current buffer."
  (interactive)
  (ansi-color-apply-on-region (point-min) (point-max)))

(defun sort-words (reverse beg end)
  "Sort words in region lexicographical.

Interactively, REVERSE is the prefix argument, and BEG and END are the region.
Called from a program, there are three arguments:
REVERSE (non-nil means reverse order), BEG and END (region to sort).

The variable ‘sort-fold-case’ determines whether alphabetic case affects
the sort order."
  (interactive "*P\nr")
  (sort-regexp-fields reverse "\\(?:\\sw\\|\\s_\\)+" "\\&" beg end))


;;; Server

(require 'server)

(unless (daemonp)
  (setopt server-name (concat server-name (number-to-string (emacs-pid))))
  (server-start))

(setenv "EMACS_SOCKET_NAME" (expand-file-name server-name server-socket-dir))
(setenv "EDITOR" "emacsclient")
(setenv "VISUAL" "emacsclient")


;;; Garbage collect when idle

(setopt gcmh-idle-delay 'auto
        gcmh-low-cons-threshold (* 8 1024 1024)
        gcmh-high-cons-threshold (* 64 1024 1024))

(require 'gcmh)

(hide-minor-mode 'gcmh-mode)

(add-hook 'emacs-startup-hook
          (lambda () (gcmh-mode) (garbage-collect) (malloc-trim)) 90)


;; Local Variables:
;; byte-compile-warnings: (not unresolved)
;; End:

(provide 'ag-config)
