(import scheme
        (chicken base))

(define failures 0)
(define (assert-equal label expected actual)
  (if (equal? expected actual)
      (print "ok - " label)
      (begin
        (set! failures (+ failures 1))
        (print "not ok - " label " expected=" expected " actual=" actual))))

(load "src/gs_rec_letter.scm")

(let-values (((pos opts)
              (parse-options '("--scholar" "Avery" "--due" "2026-03-01" "extra"))))
  (assert-equal "positional" '("extra") pos)
  (assert-equal "opt scholar" "Avery" (opt opts "scholar"))
  (assert-equal "opt due" "2026-03-01" (opt opts "due")))

(assert-equal "sql escape" "O''Connor" (sql-escape "O'Connor"))
(assert-equal "sql escape plain" "plain" (sql-escape "plain"))
(assert-equal "row list" '("a" "b" "c") (row->list "a\tb\tc"))
(assert-equal "clean days default" "7" (clean-days "" "7"))
(assert-equal "clean days override" "14" (clean-days "14" "7"))

(if (> failures 0)
    (begin (print "Tests failed: " failures) (exit 1))
    (begin (print "All tests passed.") (exit 0)))
