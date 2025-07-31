#!/usr/bin/env csi -script

(import scheme
        (chicken base)
        (chicken process)
        (chicken process-context)
        (chicken io)
        (chicken file)
        (chicken string)
        (chicken time)
        (chicken format)
        (chicken port))

(define (string-prefix? pre s)
  (let ((plen (string-length pre))
        (slen (string-length s)))
    (and (<= plen slen)
         (string=? pre (substring s 0 plen)))))

(define (env name)
  (let ((v (get-environment-variable name)))
    (if v v "")))

(define (require-env name)
  (let ((v (get-environment-variable name)))
    (if (or (not v) (string=? v ""))
        (begin
          (print "Missing environment variable: " name)
          (exit 1))
        v)))

(define (db-url)
  (let ((url (get-environment-variable "GS_REC_DB_URL")))
    (if (and url (not (string=? url "")))
        url
        (require-env "DATABASE_URL"))))

(define (shell-quote s)
  (let loop ((i 0) (out ""))
    (if (= i (string-length s))
        (string-append "'" out "'")
        (let ((ch (string-ref s i)))
          (if (char=? ch #\')
              (loop (+ i 1) (string-append out "'\"'\"'"))
              (loop (+ i 1) (string-append out (string ch))))))))

(define (with-temp-sql sql thunk)
  (let ((tmp (create-temporary-file "gs_rec_letter_" ".sql")))
    (with-output-to-file tmp (lambda () (display sql)))
    (let ((result (thunk tmp)))
      (delete-file tmp)
      result)))

(define (db-run sql)
  (with-temp-sql sql
    (lambda (path)
      (let ((cmd (string-append
                  "DATABASE_URL=" (shell-quote (db-url))
                  " psql -v ON_ERROR_STOP=1 -X -q -f "
                  (shell-quote path))))
        (let ((code (system cmd)))
          (when (not (zero? code))
            (print "psql command failed")
            (exit 1)))))))

(define (db-query sql)
  (with-temp-sql sql
    (lambda (path)
      (let ((cmd (string-append
                  "DATABASE_URL=" (shell-quote (db-url))
                  " psql -v ON_ERROR_STOP=1 -X -q -A -F '\t' -t -f "
                  (shell-quote path))))
        (with-input-from-pipe cmd
          (lambda ()
            (let loop ((lines '()))
              (let ((line (read-line)))
                (if (eof-object? line)
                    (reverse lines)
                    (loop (cons line lines)))))))))))

(define (sql-escape s)
  (let loop ((i 0) (out ""))
    (if (= i (string-length s))
        out
        (let ((ch (string-ref s i)))
          (if (char=? ch #\')
              (loop (+ i 1) (string-append out "''"))
              (loop (+ i 1) (string-append out (string ch))))))))

(define (sql-string s)
  (string-append "'" (sql-escape s) "'"))

(define (sql-nullable s)
  (if (or (not s) (string=? s ""))
      "NULL"
      (sql-string s)))

(define (parse-options argv)
  (let loop ((rest argv) (opts '()) (pos '()))
    (cond
      ((null? rest) (values (reverse pos) (reverse opts)))
      ((string-prefix? "--" (car rest))
       (let ((key (substring (car rest) 2 (string-length (car rest)))))
         (if (null? (cdr rest))
             (begin
               (print "Missing value for --" key)
               (exit 1))
             (let ((val (cadr rest)))
               (loop (cddr rest) (cons (cons key val) opts) pos)))))
      (else (loop (cdr rest) opts (cons (car rest) pos))))))

(define (opt opts key)
  (let ((pair (assoc key opts)))
    (and pair (cdr pair))))

(define (require-opt opts key)
  (let ((val (opt opts key)))
    (if (or (not val) (string=? val ""))
        (begin
          (print "Missing required option --" key)
          (exit 1))
        val)))

(define (clean-days val default)
  (let ((use (if (or (not val) (string=? val "")) default val)))
    (if (string->number use)
        use
        (begin
          (print "Invalid days value: " use)
          (exit 1)))))

(define (print-usage)
  (print "Group Scholar Rec Letter Tracker")
  (print "Usage:")
  (print "  gs-rec-letter add --scholar NAME --recommender NAME --email EMAIL --due YYYY-MM-DD [--notes TEXT] [--status requested]")
  (print "  gs-rec-letter list [--status requested]")
  (print "  gs-rec-letter followup --id ID --channel email --notes TEXT")
  (print "  gs-rec-letter mark-received --id ID")
  (print "  gs-rec-letter due [--days 7]")
  (print "  gs-rec-letter overdue")
  (print "  gs-rec-letter detail --id ID")
  (print "  gs-rec-letter triage")
  (print "  gs-rec-letter stale [--days 7]")
  (print "  gs-rec-letter summary")
  (print "Environment:")
  (print "  Use GS_REC_DB_URL or DATABASE_URL for Postgres connection."))

(define schema "groupscholar_rec_letter_tracker")

(define (handle-add argv)
  (let-values (((pos opts) (parse-options argv)))
    (let* ((scholar (require-opt opts "scholar"))
           (recommender (require-opt opts "recommender"))
           (email (require-opt opts "email"))
           (due (require-opt opts "due"))
           (notes (opt opts "notes"))
           (status (or (opt opts "status") "requested"))
           (sql (string-append
                 "INSERT INTO " schema ".rec_letter_requests "
                 "(scholar_name, recommender_name, recommender_email, due_date, status, notes) VALUES ("
                 (sql-string scholar) ", "
                 (sql-string recommender) ", "
                 (sql-string email) ", "
                 (sql-string due) ", "
                 (sql-string status) ", "
                 (sql-nullable notes)
                 ") RETURNING id;"))
           (rows (db-query sql)))
      (if (null? rows)
          (print "No id returned")
          (print "Created request id: " (car rows))))))

(define (format-row row)
  (let ((parts (string-split row "\t")))
    (print (string-join parts " | "))))

(define (row->list row)
  (string-split row "\t"))

(define (handle-list argv)
  (let-values (((pos opts) (parse-options argv)))
    (let* ((status (opt opts "status"))
           (where (if status
                      (string-append " WHERE status = " (sql-string status))
                      ""))
           (sql (string-append
                 "SELECT id, scholar_name, recommender_name, recommender_email, due_date, status, created_at "
                 "FROM " schema ".rec_letter_requests"
                 where
                 " ORDER BY due_date ASC NULLS LAST;"))
           (rows (db-query sql)))
      (if (null? rows)
          (print "No requests found.")
          (begin
            (print "id | scholar | recommender | email | due | status | created")
            (for-each format-row rows))))))

(define (handle-followup argv)
  (let-values (((pos opts) (parse-options argv)))
    (let* ((req-id (require-opt opts "id"))
           (channel (require-opt opts "channel"))
           (notes (require-opt opts "notes"))
           (sql (string-append
                 "WITH ins AS (INSERT INTO " schema ".rec_letter_followups "
                 "(request_id, followup_date, channel, notes) VALUES ("
                 req-id ", current_date, "
                 (sql-string channel) ", "
                 (sql-string notes) ") RETURNING id) "
                 "UPDATE " schema ".rec_letter_requests SET status = 'pending', updated_at = now() "
                 "WHERE id = " req-id ";")))
      (db-run sql)
      (print "Logged follow-up for request " req-id))))

(define (handle-mark-received argv)
  (let-values (((pos opts) (parse-options argv)))
    (let* ((req-id (require-opt opts "id"))
           (sql (string-append
                 "UPDATE " schema ".rec_letter_requests SET status = 'received', updated_at = now() "
                 "WHERE id = " req-id ";")))
      (db-run sql)
      (print "Marked received for request " req-id))))

(define (handle-due argv)
  (let-values (((pos opts) (parse-options argv)))
    (let* ((days (clean-days (opt opts "days") "7"))
           (sql (string-append
                 "SELECT id, scholar_name, recommender_name, due_date, status "
                 "FROM " schema ".rec_letter_requests "
                 "WHERE status <> 'received' AND due_date <= current_date + interval '" days " days' "
                 "ORDER BY due_date ASC;"))
           (rows (db-query sql)))
      (if (null? rows)
          (print "No upcoming due requests.")
          (begin
          (print "id | scholar | recommender | due | status")
          (for-each format-row rows))))))

(define (handle-overdue argv)
  (let ((rows (db-query (string-append
                         "SELECT id, scholar_name, recommender_name, due_date, status, "
                         "current_date - due_date AS days_overdue "
                         "FROM " schema ".rec_letter_requests "
                         "WHERE status <> 'received' AND due_date < current_date "
                         "ORDER BY due_date ASC;"))))
    (if (null? rows)
        (print "No overdue requests.")
        (begin
          (print "id | scholar | recommender | due | status | days_overdue")
          (for-each format-row rows)))))

(define (handle-stale argv)
  (let-values (((pos opts) (parse-options argv)))
    (let* ((days (clean-days (opt opts "days") "7"))
           (sql (string-append
                 "SELECT r.id, r.scholar_name, r.recommender_name, r.due_date, r.status, "
                 "COALESCE(to_char(f.last_followup, 'YYYY-MM-DD'), '') AS last_followup, "
                 "CASE WHEN f.last_followup IS NULL "
                 "THEN (current_date - r.created_at::date) "
                 "ELSE (current_date - f.last_followup) END AS days_since_followup "
                 "FROM " schema ".rec_letter_requests r "
                 "LEFT JOIN (SELECT request_id, max(followup_date) AS last_followup "
                 "FROM " schema ".rec_letter_followups GROUP BY request_id) f "
                 "ON f.request_id = r.id "
                 "WHERE r.status <> 'received' "
                 "AND (f.last_followup IS NULL OR f.last_followup <= current_date - interval '" days " days') "
                 "ORDER BY days_since_followup DESC, r.due_date ASC;"))
           (rows (db-query sql)))
      (if (null? rows)
          (print "No stale requests.")
          (begin
            (print "id | scholar | recommender | due | status | last_followup | days_since_followup")
            (for-each format-row rows))))))

(define (handle-detail argv)
  (let-values (((pos opts) (parse-options argv)))
    (let* ((req-id (require-opt opts "id"))
           (summary-sql (string-append
                         "SELECT r.id, r.scholar_name, r.recommender_name, r.recommender_email, "
                         "r.due_date, r.status, COALESCE(r.notes, ''), r.created_at, r.updated_at, "
                         "COALESCE(f.followup_count, 0), COALESCE(f.last_followup::text, '') "
                         "FROM " schema ".rec_letter_requests r "
                         "LEFT JOIN (SELECT request_id, count(*) AS followup_count, max(followup_date) AS last_followup "
                         "FROM " schema ".rec_letter_followups GROUP BY request_id) f "
                         "ON f.request_id = r.id "
                         "WHERE r.id = " req-id ";"))
           (rows (db-query summary-sql)))
      (if (null? rows)
          (print "No request found for id " req-id)
          (let* ((fields (row->list (car rows)))
                 (followup-sql (string-append
                                "SELECT followup_date, channel, notes, created_at "
                                "FROM " schema ".rec_letter_followups "
                                "WHERE request_id = " req-id " "
                                "ORDER BY followup_date DESC, created_at DESC;"))
                 (followups (db-query followup-sql)))
            (print "Request Detail")
            (print "id | scholar | recommender | email | due | status | notes | created | updated | followups | last_followup")
            (print (string-join fields " | "))
            (print "")
            (print "Follow-ups")
            (if (null? followups)
                (print "No follow-ups logged.")
                (begin
                  (print "date | channel | notes | created")
                  (for-each format-row followups))))))))

(define (handle-triage argv)
  (let ((rows (db-query (string-append
                         "SELECT r.id, r.scholar_name, r.recommender_name, r.due_date, r.status, "
                         "(r.due_date - current_date) AS days_remaining, "
                         "COALESCE(count(f.id), 0) AS followups, "
                         "COALESCE(to_char(max(f.followup_date), 'YYYY-MM-DD'), '') AS last_followup "
                         "FROM " schema ".rec_letter_requests r "
                         "LEFT JOIN " schema ".rec_letter_followups f ON f.request_id = r.id "
                         "WHERE r.status <> 'received' "
                         "GROUP BY r.id "
                         "ORDER BY days_remaining ASC, r.due_date ASC;"))))
    (if (null? rows)
        (print "No open requests.")
        (begin
          (print "id | scholar | recommender | due | status | days | followups | last_followup")
          (for-each format-row rows)))))

(define (handle-summary argv)
  (let ((rows (db-query (string-append
                         "SELECT status, count(*) FROM " schema ".rec_letter_requests "
                         "GROUP BY status ORDER BY status;"))))
    (if (null? rows)
        (print "No requests yet.")
        (begin
          (print "status | count")
          (for-each format-row rows)))))

(define (main)
  (let* ((argv (command-line-arguments))
         (cmd (if (null? argv) "help" (car argv)))
         (rest (if (null? argv) '() (cdr argv))))
    (cond
      ((or (string=? cmd "help") (string=? cmd "--help") (string=? cmd "-h")) (print-usage))
      ((string=? cmd "add") (handle-add rest))
      ((string=? cmd "list") (handle-list rest))
      ((string=? cmd "followup") (handle-followup rest))
      ((string=? cmd "mark-received") (handle-mark-received rest))
      ((string=? cmd "due") (handle-due rest))
      ((string=? cmd "overdue") (handle-overdue rest))
      ((string=? cmd "stale") (handle-stale rest))
      ((string=? cmd "detail") (handle-detail rest))
      ((string=? cmd "triage") (handle-triage rest))
      ((string=? cmd "summary") (handle-summary rest))
      (else
       (print "Unknown command: " cmd)
       (print-usage)
       (exit 1)))))

(unless (env "GS_REC_NO_MAIN")
  (main))
