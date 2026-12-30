;;; archive-contents.el --- Generate an ELPA archive-contents index  -*- lexical-binding: t; -*-
;;
;; Usage:
;;   emacs --batch -Q -l archive-contents.el -- <package-dir-root> <output-file>
;;
;; <package-dir-root> contains one directory per package (named
;; <name>-<version>), each holding a <name>-pkg.el descriptor.

(require 'package)
(require 'cl-lib)

(let* ((args (cdr (member "--" command-line-args-left)))
       (root (expand-file-name (or (nth 0 args)
                                   (error "missing package directory root"))))
       (out (expand-file-name (or (nth 1 args)
                                  (error "missing output file"))))
       (dirs (directory-files root nil "\\`[^.]" t))
       (entries
        (mapcar
         (lambda (dir)
           (let* ((pkg-dir (expand-file-name dir root))
                  (descs (directory-files pkg-dir nil "\\`[^.].*-pkg\\.el\\'"))
                  (desc-file (and (= (length descs) 1)
                                  (expand-file-name (car descs) pkg-dir))))
             (unless desc-file
               (error "Expected exactly one *-pkg.el in %s, found %S"
                      pkg-dir descs))
             (with-temp-buffer
               (insert-file-contents desc-file)
               (let ((desc (package--read-pkg-desc 'tar)))
                 (unless desc
                   (error "No define-package form in %s" desc-file))
                 (cons (package-desc-name desc)
                       (vector (package-desc-version desc)
                               (package-desc-reqs desc)
                               (package-desc-summary desc)
                               'tar
                               (package-desc-extras desc)))))))
         dirs)))
  ;; Deterministic ordering for reproducible bundle builds.
  (setq entries
        (cl-sort entries #'string<
                 :key (lambda (e) (symbol-name (car e)))))
  (let ((coding-system-for-write 'utf-8))
    (with-temp-file out
      (let ((print-length nil)
            (print-level nil)
            (print-quoted t))
        (prin1 (cons 1 entries) (current-buffer))
        (insert "\n")))))
