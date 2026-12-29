;;; taskspaces-terminal.el --- Task terminal isolation -*- lexical-binding: t; -*-

;;; Commentary:

;; Terminal isolation for taskspaces.
;;
;; Terminal buffers belong to the task that is global when they are created.
;; They are isolated together with the task's layout and project resources.
;;
;; Prefer a right split, then a bottom split, then an existing window.
;; Terminals need 100 text columns and 40 text rows; splits must leave the
;; editor 80 columns or 20 rows respectively.  As a last resort, borrow the
;; full frame.  Dismissal and shell exit restore the displaced buffer/layout.

;;; Code:

(require 'project)
(require 'seq)

(defvar ghostel--process)
(defvar ghostel-exit-functions)

(declare-function ghostel-create "ghostel")
(declare-function taskspaces--buffer-owner "taskspaces")
(declare-function taskspaces--directory-owner "taskspaces")
(declare-function taskspaces--ensure-taskspace "taskspaces")

(defvar taskspaces-active)

(defvar-local taskspaces--terminal nil
  "Non-nil in terminals created by `taskspaces-terminal'.")
(put 'taskspaces--terminal 'permanent-local t)

(defconst taskspaces--terminal-display
  '((taskspaces--display-terminal)))

(add-to-list 'window-persistent-parameters '(taskspaces--terminal-popup . t))

(defun taskspaces--terminal-rows (window)
  "Return usable terminal rows in WINDOW, respecting font and line spacing."
  (with-selected-window window
    (floor (window-screen-lines))))

(defun taskspaces--terminal-fits-p (window)
  "Whether WINDOW has enough usable space for a terminal."
  (and (>= (window-max-chars-per-line window) 100)
       (>= (taskspaces--terminal-rows window) 40)))

(defun taskspaces--terminal-split (window buffer side)
  "Try displaying BUFFER in a new window on WINDOW's SIDE."
  (let* ((horizontal (eq side 'right))
         (split-width-threshold 0)
         (split-height-threshold 0)
         (window-combination-limit t)
         (window-combination-resize nil))
    (when (window-splittable-p window horizontal)
      (let ((popup (split-window window nil side))
            accepted)
        (unwind-protect
            (progn
              (display-buffer-record-window 'window popup buffer)
              (set-window-buffer popup buffer)
              (let* ((size (if horizontal
                               #'window-max-chars-per-line
                             #'taskspaces--terminal-rows))
                     (popup-unit (if horizontal
                                     (window-font-width popup)
                                   (with-selected-window popup
                                     (default-line-height))))
                     (editor-unit (if horizontal
                                      (window-font-width window)
                                    (with-selected-window window
                                      (default-line-height))))
                     (minimum (ceiling (* (- (if horizontal 100 40)
                                             (funcall size popup))
                                          popup-unit)))
                     (maximum (floor (* (- (funcall size window)
                                           (if horizontal 80 20))
                                        editor-unit)))
                     (delta (max minimum (min 0 maximum))))
                (when (and (<= minimum maximum)
                           (/= delta 0)
                           (= (window-resizable popup delta horizontal nil t)
                              delta))
                  (window-resize popup delta horizontal nil t)))
              (when (and (taskspaces--terminal-fits-p popup)
                         (if horizontal
                             (>= (window-max-chars-per-line window) 80)
                           (>= (taskspaces--terminal-rows window) 20)))
                (setq accepted popup)))
          (unless accepted
            (delete-window popup)))))))

(defun taskspaces--terminal-replace (window buffer)
  "Try temporarily replacing WINDOW's buffer with BUFFER."
  (display-buffer-record-window 'reuse window buffer)
  (set-window-buffer window buffer)
  (if (taskspaces--terminal-fits-p window)
      window
    (quit-restore-window window)
    nil))

(defun taskspaces--terminal-full-frame (buffer)
  "Display BUFFER using the full frame, remembering its configuration."
  (let ((configuration (current-window-configuration))
        (window (seq-find
                 (lambda (candidate)
                   (not (window-parameter candidate 'window-side)))
                 (window-list nil 'no-minibuf)))
        accepted)
    (unwind-protect
        (progn
          (let ((ignore-window-parameters t))
            (delete-other-windows window))
          (set-window-dedicated-p window nil)
          (set-window-buffer window buffer)
          (unless (taskspaces--terminal-fits-p window)
            (user-error "Terminal needs 100 columns and 40 rows; frame offers %s x %s"
                        (window-max-chars-per-line window)
                        (taskspaces--terminal-rows window)))
          (set-window-parameter window 'taskspaces--terminal-popup
                                (list :configuration configuration))
          (setq accepted window))
      (unless accepted
        (set-window-configuration configuration)))))

(defun taskspaces--display-terminal (buffer _alist)
  "Display BUFFER reversibly without creating a frame."
  (let* ((windows (seq-filter
                   (lambda (window)
                     (not (or (window-dedicated-p window)
                              (window-parameter window 'window-side))))
                   (window-list nil 'no-minibuf)))
         (window
          (or (seq-some (lambda (window)
                          (taskspaces--terminal-split window buffer 'right))
                        windows)
              (seq-some (lambda (window)
                          (taskspaces--terminal-split window buffer 'below))
                        windows)
              (seq-some (lambda (window)
                          (taskspaces--terminal-replace window buffer))
                        windows)
              (taskspaces--terminal-full-frame buffer)))
         (state (window-parameter window 'taskspaces--terminal-popup)))
    (set-window-parameter
     window 'taskspaces--terminal-popup
     (append (list :buffer buffer
                   :quit-restore (window-parameter window 'quit-restore)
                   :quit-restore-prev (window-parameter window 'quit-restore-prev))
             state))
    (set-window-dedicated-p window 'taskspaces)
    (with-current-buffer buffer
      (add-hook 'ghostel-exit-functions #'taskspaces--terminal-exit nil t)
      (add-hook 'kill-buffer-hook #'taskspaces--terminal-killed nil t))
    window))

(defun taskspaces--terminal-dismiss (window)
  "Dismiss WINDOW, restoring the buffer or layout it displaced."
  (let ((state (window-parameter window 'taskspaces--terminal-popup)))
    (if (not (eq (plist-get state :buffer) (window-buffer window)))
        (quit-window nil window)
      (set-window-parameter window 'taskspaces--terminal-popup nil)
      (set-window-dedicated-p window nil)
      (if-let* ((configuration (plist-get state :configuration)))
          (set-window-configuration configuration)
        (set-window-parameter window 'quit-restore
                              (plist-get state :quit-restore))
        (set-window-parameter window 'quit-restore-prev
                              (plist-get state :quit-restore-prev))
        (quit-window nil window)))))

(defun taskspaces--terminal-exit (buffer _event)
  "Restore visible popups belonging to the exiting BUFFER."
  (dolist (window (get-buffer-window-list buffer nil t))
    (when (and (window-live-p window)
               (eq (window-buffer window) buffer)
               (eq (plist-get
                    (window-parameter window 'taskspaces--terminal-popup)
                    :buffer)
                   buffer))
      (if (eq window (selected-window))
          (taskspaces--terminal-dismiss window)
        (save-selected-window
          (taskspaces--terminal-dismiss window))))))

(defun taskspaces--terminal-killed ()
  "Restore popups before their terminal buffer is killed."
  (taskspaces--terminal-exit (current-buffer) nil))

(defun taskspaces--terminal-buffer ()
  "Return the active task's live terminal buffer."
  (seq-find
   (lambda (buffer)
     (and (buffer-local-value 'taskspaces--terminal buffer)
          (equal (taskspaces--buffer-owner buffer) taskspaces-active)
          (process-live-p
           (ignore-errors
             (buffer-local-value 'ghostel--process buffer)))))
   (buffer-list)))

(defun taskspaces--terminal-directory ()
  "Return the directory in which to start or find the active terminal."
  (if (not taskspaces-active)
      default-directory
    (let ((project (project-current)))
      (if (and project
               (equal (taskspaces--directory-owner (project-root project))
                      taskspaces-active))
          (project-root project)
        (taskspaces--ensure-taskspace taskspaces-active)))))

;;;###autoload
(defun taskspaces-terminal (&optional new)
  "Summon or dismiss the active task terminal, or shared terminal.
With prefix argument NEW, create another terminal.
Use a right split, bottom split, existing window, or the full frame,
in that order, requiring 100 usable columns and 40 usable rows.
Dismissal and shell exit restore the displaced buffer or layout."
  (interactive "P")
  (let* ((buffer (unless new (taskspaces--terminal-buffer)))
         (window (and buffer (get-buffer-window buffer)))
         (display-buffer-overriding-action taskspaces--terminal-display))
    (cond
     (window (taskspaces--terminal-dismiss window))
     (buffer (pop-to-buffer buffer taskspaces--terminal-display))
     (t
      (require 'ghostel)
      (let ((default-directory (taskspaces--terminal-directory)))
        (with-current-buffer
            (ghostel-create
             (if taskspaces-active
                 (format "*ghostel %s*" taskspaces-active)
               "*ghostel*")
             taskspaces--terminal-display)
          (setq taskspaces--terminal t)))))))

(provide 'taskspaces-terminal)
;;; taskspaces-terminal.el ends here
