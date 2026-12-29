;;; taskspaces-terminal-tests.el --- Terminal window tests -*- lexical-binding: t; -*-

(require 'ert)
(require 'cl-lib)
(require 'taskspaces)

(defmacro taskspaces-terminal-test--with-frame (width height &rest body)
  "Run BODY with a WIDTH by HEIGHT frame and disposable buffers."
  (declare (indent 2) (debug (form form body)))
  `(let ((configuration (current-window-configuration))
         (old-width (frame-width))
         (old-height (frame-height))
         (editor (generate-new-buffer " *terminal-test-editor*"))
         (terminal (generate-new-buffer " *terminal-test-terminal*"))
         (reference (generate-new-buffer " *terminal-test-reference*")))
     (unwind-protect
         (progn
           (delete-other-windows)
           (set-frame-size (selected-frame) ,width ,height)
           (switch-to-buffer editor)
           ,@body)
       (dolist (buffer (list terminal editor reference))
         (when (buffer-live-p buffer)
           (kill-buffer buffer)))
       (set-frame-size (selected-frame) old-width old-height)
       (set-window-configuration configuration))))

(ert-deftest taskspaces-terminal-test-placement-and-dismissal ()
  "Prefer right, then bottom, then replacement, with exact usable minima."
  (dolist (case '((300 80 right)
                  (183 42 right)
                  (182 42 replace)
                  (160 63 bottom)
                  (160 62 replace)
                  (101 42 replace)))
    (taskspaces-terminal-test--with-frame (nth 0 case) (nth 1 case)
                                          (let* ((original (current-window-configuration))
                                                 (editing-window (selected-window))
                                                 (popup (taskspaces--display-terminal terminal nil))
                                                 (placement (nth 2 case)))
                                            (should (>= (window-max-chars-per-line popup) 100))
                                            (should (>= (taskspaces--terminal-rows popup) 40))
                                            (should (window-dedicated-p popup))
                                            (should-not
                                             (plist-get (window-parameter popup 'taskspaces--terminal-popup)
                                                        :configuration))
                                            (pcase placement
                                              ('right
                                               (should (> (window-left-column popup)
                                                          (window-left-column editing-window)))
                                               (should (>= (window-max-chars-per-line editing-window) 80)))
                                              ('bottom
                                               (should (> (window-top-line popup)
                                                          (window-top-line editing-window)))
                                               (should (>= (taskspaces--terminal-rows editing-window) 20)))
                                              ('replace
                                               (should (eq popup editing-window))))
                                            (select-window popup)
                                            (taskspaces--terminal-dismiss popup)
                                            (should (window-configuration-equal-p
                                                     original (current-window-configuration)))))))

(ert-deftest taskspaces-terminal-test-search-other-editing-windows ()
  "A suitable nonselected editor is tried before taking over the frame."
  (taskspaces-terminal-test--with-frame 260 50
                                        (let ((large (split-window (selected-window) 60 'right)))
                                          (set-window-buffer large reference)
                                          (let ((popup (taskspaces--display-terminal terminal nil)))
                                            (should (>= (window-max-chars-per-line large) 80))
                                            (should (> (window-left-column popup) (window-left-column large)))
                                            (should (eq (window-buffer (selected-window)) editor))
                                            (taskspaces--terminal-dismiss popup)
                                            (should (eq (window-buffer large) reference))))))

(ert-deftest taskspaces-terminal-test-full-frame-restores-layout ()
  "When individual windows are too small, borrow and restore the frame."
  (taskspaces-terminal-test--with-frame 160 50
                                        (set-window-buffer (split-window-right) reference)
                                        (let* ((original (current-window-configuration))
                                               (popup (taskspaces--display-terminal terminal nil)))
                                          (should (= (length (window-list)) 1))
                                          (should (taskspaces--terminal-fits-p popup))
                                          (should
                                           (plist-get (window-parameter popup 'taskspaces--terminal-popup)
                                                      :configuration))
                                          (select-window popup)
                                          (taskspaces--terminal-exit terminal "finished\n")
                                          (should (window-configuration-equal-p
                                                   original (current-window-configuration))))))

(ert-deftest taskspaces-terminal-test-full-frame-restores-side-windows ()
  "The full-frame fallback temporarily removes even protected side windows."
  (taskspaces-terminal-test--with-frame 160 50
                                        (let ((side (display-buffer-in-side-window
                                                     reference '((side . right) (window-width . 70)))))
                                          (set-window-parameter side 'no-delete-other-windows t)
                                          (let ((original (current-window-configuration))
                                                (popup (taskspaces--display-terminal terminal nil)))
                                            (should (= (length (window-list)) 1))
                                            (select-window popup)
                                            (taskspaces--terminal-dismiss popup)
                                            (should (window-configuration-equal-p
                                                     original (current-window-configuration)))))))

(ert-deftest taskspaces-terminal-test-too-small-restores-layout ()
  "An undersized frame is rejected without changing its layout."
  (dolist (size '((100 80) (160 41)))
    (taskspaces-terminal-test--with-frame (car size) (cadr size)
                                          (set-window-buffer (split-window-right) reference)
                                          (let ((original (current-window-configuration)))
                                            (should-error (taskspaces--display-terminal terminal nil)
                                                          :type 'user-error)
                                            (should (window-configuration-equal-p
                                                     original (current-window-configuration)))))))

(ert-deftest taskspaces-terminal-test-terminal-decorations ()
  "Measure the terminal buffer's usable area, including its own decorations."
  (taskspaces-terminal-test--with-frame 190 44
                                        (with-current-buffer terminal
                                          (setq-local left-margin-width 5
                                                      header-line-format "Terminal header"))
                                        (let ((editing-window (selected-window))
                                              (popup (taskspaces--display-terminal terminal nil)))
                                          (should (>= (window-max-chars-per-line popup) 100))
                                          (should (>= (taskspaces--terminal-rows popup) 40))
                                          (should (>= (window-max-chars-per-line editing-window) 80))
                                          (taskspaces--terminal-dismiss popup))))

(ert-deftest taskspaces-terminal-test-editor-decorations ()
  "Allow uneven splits and account for the editor's margins and header."
  (taskspaces-terminal-test--with-frame 213 42
                                        (with-current-buffer editor
                                          (setq-local header-line-format "Editor header"
                                                      left-margin-width 30))
                                        (set-window-buffer (selected-window) editor)
                                        (let ((editing-window (selected-window))
                                              (popup (taskspaces--display-terminal terminal nil)))
                                          (should (= (length (window-list)) 2))
                                          (should (>= (window-max-chars-per-line editing-window) 80))
                                          (should (taskspaces--terminal-fits-p popup))
                                          (taskspaces--terminal-dismiss popup))))

(ert-deftest taskspaces-terminal-test-exit-and-kill-restore ()
  "Process exit and manual buffer killing both restore split/reused windows."
  (dolist (width '(300 160))
    (dolist (kill '(nil t))
      (taskspaces-terminal-test--with-frame width 50
                                            (let ((original (current-window-configuration))
                                                  (popup (taskspaces--display-terminal terminal nil)))
                                              (select-window popup)
                                              (if kill
                                                  (kill-buffer terminal)
                                                (with-current-buffer terminal
                                                  (run-hook-with-args 'ghostel-exit-functions
                                                                      terminal "finished\n")))
                                              (set-buffer (window-buffer (selected-window)))
                                              (should (window-configuration-equal-p
                                                       original (current-window-configuration))))))))

(ert-deftest taskspaces-terminal-test-background-exit-preserves-selection ()
  "An exiting split terminal does not steal focus from another editor."
  (taskspaces-terminal-test--with-frame 300 80
                                        (let ((editing-window (selected-window)))
                                          (taskspaces--display-terminal terminal nil)
                                          (taskspaces--terminal-exit terminal "finished\n")
                                          (should (eq (selected-window) editing-window))
                                          (should (eq (window-buffer editing-window) editor)))))

(ert-deftest taskspaces-terminal-test-task-layout-round-trip ()
  "Restoration survives saved layouts; a hidden terminal cannot change them."
  (dolist (width '(300 160))
    (taskspaces-terminal-test--with-frame width 50
                                          (let ((original (current-window-configuration)))
                                            (taskspaces--display-terminal terminal nil)
                                            (let ((popup-layout (current-window-configuration)))
                                              (set-window-configuration original)
                                              (taskspaces--terminal-exit terminal "finished\n")
                                              (should (window-configuration-equal-p
                                                       original (current-window-configuration)))
                                              (set-window-configuration popup-layout)
                                              (taskspaces--terminal-exit terminal "finished\n")
                                              (should (window-configuration-equal-p
                                                       original (current-window-configuration))))))))

(ert-deftest taskspaces-terminal-test-toggle-overrides-display-rules ()
  "Both new and reused terminals use the reversible policy despite other rules."
  (dolist (new '(nil t))
    (taskspaces-terminal-test--with-frame 300 80
                                          (let ((original (current-window-configuration))
                                                (taskspaces-active nil)
                                                (display-buffer-alist '((".*" (display-buffer-same-window)))))
                                            (cl-progv '(features) (list (cons 'ghostel features))
                                              (cl-letf (((symbol-function 'taskspaces--terminal-buffer)
                                                         (lambda () terminal))
                                                        ((symbol-function 'ghostel-create)
                                                         (lambda (_name action)
                                                           (pop-to-buffer terminal action)
                                                           terminal)))
                                                (taskspaces-terminal new)
                                                (should (= (length (window-list)) 2))
                                                (should (eq (window-buffer (selected-window)) terminal))
                                                (taskspaces-terminal)
                                                (should (window-configuration-equal-p
                                                         original (current-window-configuration)))))))))

(provide 'taskspaces-terminal-tests)
;;; taskspaces-terminal-tests.el ends here
