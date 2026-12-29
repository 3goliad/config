;;; markdownlint-cli2-flymake.el --- Flymake backend for markdownlint-cli2 -*- lexical-binding: t; -*-

;; Package-Requires: ((emacs "31.1"))
;; Keywords: tools, markdown, flymake
;; Version: 0.2

;;; Commentary:

;; A Flymake backend that lints Markdown buffers with markdownlint-cli2.
;; Enable it locally with:
;;
;;   (add-hook 'flymake-diagnostic-functions
;;             #'markdownlint-cli2-flymake-backend nil t)

;;; Code:

(require 'flymake)
(require 'rx)

(defvar-local markdownlint-cli2-flymake--process nil
  "The currently running markdownlint-cli2 process, if any.")

(defgroup markdownlint-cli2-flymake nil
  "A markdownlint-cli2 backend for Flymake."
  :prefix "markdownlint-cli2-flymake-"
  :group 'tools)

(defcustom markdownlint-cli2-flymake-program
  "markdownlint-cli2"
  "Name of the markdownlint-cli2 executable."
  :type 'string)

(defun markdownlint-cli2-flymake--parse-output (source proc report-fn)
  "Parse markdownlint-cli2 output of PROC for SOURCE and call REPORT-FN."
  (with-current-buffer (process-buffer proc)
    (goto-char (point-min))
    (let ((pattern
           (rx bol "stdin:" (group (1+ digit))
               (optional ":" (group (1+ digit)))
               (1+ blank)
               (group (or "warning" "error"))
               (1+ blank)
               (group (1+ nonl))
               eol))
          (diags nil))
      (while (search-forward-regexp pattern nil t)
        (let* ((line (string-to-number (match-string 1)))
               (column (and (match-string 2)
                            (string-to-number (match-string 2))))
               (type (if (string= (match-string 3) "warning")
                         :warning
                       :error))
               (message (match-string 4))
               (diag-region (flymake-diag-region source line column))
               (beg (car diag-region))
               (end (cdr diag-region)))
          (when (and beg end)
            (push (flymake-make-diagnostic source beg end type message)
                  diags))))
      (funcall report-fn diags))))

;;;###autoload
(defun markdownlint-cli2-flymake-backend (report-fn &rest _args)
  "Flymake backend for markdownlint-cli2.  REPORT-FN is the report callback."
  (let ((markdownlint (executable-find markdownlint-cli2-flymake-program))
        (source (current-buffer)))
    (unless markdownlint
      (error "Unable to find markdownlint-cli2 command"))

    (when (process-live-p markdownlint-cli2-flymake--process)
      (flymake-log :debug "Killing earlier markdownlint-cli2 process %s"
                   markdownlint-cli2-flymake--process)
      (kill-process markdownlint-cli2-flymake--process))

    (let* ((buffer-directory
            (when (buffer-file-name)
              (file-name-directory (buffer-file-name))))
           (directory
            (cond
             ((and buffer-directory (file-directory-p buffer-directory))
              buffer-directory)
             ((file-directory-p default-directory) default-directory)))
           (default-directory (or directory default-directory)))
      (save-restriction
        (widen)
        (setq
         markdownlint-cli2-flymake--process
         (make-process
          :name "markdownlint-cli2-flymake"
          :noquery t
          :connection-type 'pipe
          :buffer (generate-new-buffer " *markdownlint-cli2-flymake*")
          :command (list markdownlint "-")
          :sentinel
          (lambda (proc _event)
            (when (and (memq (process-status proc) '(exit signal))
                       (buffer-live-p source))
              (unwind-protect
                  (if (with-current-buffer source
                        (eq proc markdownlint-cli2-flymake--process))
                      (markdownlint-cli2-flymake--parse-output
                       source proc report-fn)
                    (flymake-log :debug "Canceling obsolete check %s" proc))
                (when (buffer-live-p (process-buffer proc))
                  (kill-buffer (process-buffer proc))))))))
        (process-send-region markdownlint-cli2-flymake--process
                             (point-min) (point-max))
        (process-send-eof markdownlint-cli2-flymake--process)))))

(provide 'markdownlint-cli2-flymake)
;;; markdownlint-cli2-flymake.el ends here
