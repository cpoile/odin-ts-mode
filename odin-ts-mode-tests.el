;;; odin-ts-mode-tests.el --- Editor checks for Odin -*- lexical-binding: t -*-

(require 'ert)
(require 'odin-ts-mode)

(ert-deftest odin-ts-mode-declaration-names ()
  (with-temp-buffer
    (insert "package p\nimport fmt \"core:fmt\"\n"
            "S :: struct { a, b: int, }\nE :: enum { A, B = other, }\n"
            "K :: other\nU :: union { S, E, }\nG :: proc{f, g}\n"
            "f :: proc(x, y: int, z := K) -> (r: int) { "
            "d, e := g(x); t: int = y; d = y; for v, i in items { g(i) }; "
            "switch n in v { case int: }; return d }")
    (odin-ts-mode)
    (let ((root (treesit-buffer-root-node)))
      (should-not (treesit-node-check root 'has-error))
      (should (equal (mapcar (lambda (n) (treesit-node-text n t))
                             (seq-filter #'odin-ts-mode-declaration-name-p
                                         (treesit-query-capture root '((identifier) @id) nil nil t)))
                     '("fmt" "S" "a" "b" "E" "A" "B" "K" "U" "G" "f" "x" "y" "z" "r" "d" "e" "t" "v" "i" "n"))))))

(ert-deftest odin-ts-mode-empty-case ()
  (with-temp-buffer
    (insert "package p\nf :: proc() {\n    switch x {\n    case 1:\n\n    }\n}\n")
    (odin-ts-mode)
    (let ((indent-tabs-mode nil) (odin-ts-mode-indent-offset 4))
      (goto-char (point-min))
      (forward-line 4)
      (indent-according-to-mode)
      (should (= (current-indentation) 8)))))

(ert-deftest odin-ts-mode-struct-literal-type ()
  (with-temp-buffer
    (insert "package p\nf :: proc() { a := Point{x = 1} }")
    (odin-ts-mode)
    (font-lock-ensure)
    (goto-char (point-min))
    (search-forward "Point")
    (should (eq (get-text-property (1- (point)) 'face) 'font-lock-type-face))))

(ert-deftest odin-ts-mode-new-syntax ()
  (with-temp-buffer
    (insert "package p
Data :: struct { #soa_split pos: Point, buf: [dynamic; 4]byte }
bump :: asm(n: int) -> (r: int) [n -> r] { add r, 1 }
f :: proc(p: Point) -> int {
    a, b := **p
    a %%= 3
    return bump(a)
}")
    (let ((treesit-font-lock-level 4))
      (odin-ts-mode)
      (font-lock-ensure)
      (should-not (treesit-node-check (treesit-buffer-root-node) 'has-error))
      (goto-char (point-min))
      (dolist (pair '(("Data" . font-lock-type-face)
                      ("#soa_split" . font-lock-preprocessor-face)
                      ("bump" . font-lock-function-name-face)
                      ("asm" . font-lock-keyword-face)
                      ("**" . font-lock-punctuation-face)
                      ("%%=" . font-lock-punctuation-face)
                      ("bump" . font-lock-function-call-face)))
        (search-forward (car pair))
        (should (eq (get-text-property (1- (point)) 'face) (cdr pair)))))))

(ert-deftest odin-ts-mode-incremental-strings ()
  (with-temp-buffer
    (insert "package p\ns :: \"\"\"\ntext\n\"\"\"\nf :: proc() { visit() }")
    (odin-ts-mode)
    (font-lock-ensure)
    (goto-char (point-min))
    (search-forward "text")
    (insert "\n/* open \" quote")
    (font-lock-ensure)
    (should (eq (get-text-property (1- (point)) 'face) 'font-lock-string-face))
    (should-not (treesit-node-check (treesit-buffer-root-node) 'has-error))
    (search-forward "visit")
    (should (eq (get-text-property (1- (point)) 'face) 'font-lock-function-call-face))))

(ert-deftest odin-ts-mode-declaration-navigation ()
  (with-temp-buffer
    (insert "package p\nData :: struct { value: int }\nf :: proc(n: int) -> int {\n    x := n + 1\n    return x\n}\n")
    (odin-ts-mode)
    (goto-char (point-min))
    (search-forward "return x")
    (beginning-of-defun)
    (should (looking-at "f ::"))
    (beginning-of-defun)
    (should (looking-at "Data ::"))))

(ert-deftest odin-ts-mode-polymorphic-declarations-and-defaults ()
  (with-temp-buffer
    (insert "package p\n"
            "Box :: struct($T: typeid, N: int = Default, M: int = 2) { a: [N]T, }\n"
            "f :: proc(x: $Elem, y: Elem) -> Elem { return y }")
    (odin-ts-mode)
    (let ((root (treesit-buffer-root-node)))
      (should-not (treesit-node-check root 'has-error))
      (should (equal (mapcar (lambda (n) (treesit-node-text n t))
                             (seq-filter #'odin-ts-mode-declaration-name-p
                                         (treesit-query-capture root '((identifier) @id) nil nil t)))
                     '("Box" "T" "N" "M" "a" "f" "x" "Elem" "y"))))))

(ert-deftest odin-ts-mode-assignments-with-comments-and-discard ()
  (with-temp-buffer
    (insert "package p\nf :: proc() { a /* name */, _ := pair(); a, b = b, a; "
            "for val, idx in items { print(val, idx) } }")
    (odin-ts-mode)
    (let ((root (treesit-buffer-root-node)))
      (should-not (treesit-node-check root 'has-error))
      (should (equal (mapcar (lambda (n) (treesit-node-text n t))
                             (seq-filter #'odin-ts-mode-declaration-name-p
                                         (treesit-query-capture root '((identifier) @id) nil nil t)))
                     '("f" "a" "val" "idx"))))))

(provide 'odin-ts-mode-tests)
;;; odin-ts-mode-tests.el ends here
