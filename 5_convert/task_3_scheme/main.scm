(use-modules (ice-9 rdelim) (ice-9 regex) (srfi srfi-13))

(define (read-lines path)
  (call-with-input-file path
    (lambda (port)
      (let loop ((lines '()))
        (let ((line (read-line port)))
          (if (eof-object? line) (reverse lines)
              (loop (cons (string-trim-both line) lines))))))))

(define (parse-pls path)
  (let ((entries (make-hash-table)) (declared #f))
    (for-each
      (lambda (line)
        (let ((m (string-match "^(File|Title|Length)([0-9]+)=(.*)$" line)))
          (cond
            (m
             (let* ((field (match:substring m 1))
                    (index (string->number (match:substring m 2)))
                    (value (match:substring m 3))
                    (entry (hash-ref entries index '())))
               (if (< index 1) (error "Invalid entry index"))
               (if (assoc field entry) (error "Duplicate field" field index))
               (hash-set! entries index (acons field value entry))))
            ((string-prefix? "NumberOfEntries=" line)
             (set! declared (string->number (substring line 16)))
             (if (not (and (integer? declared) (>= declared 0)))
                 (error "Invalid entry count")))
            (else #t))))
      (read-lines path))
    (let ((indices (sort (hash-map->list (lambda (key value) key) entries) <)))
      (if (and declared (not (= declared (length indices)))) (error "Entry count mismatch"))
      (map
        (lambda (index)
          (let* ((entry (hash-ref entries index))
                 (file (assoc-ref entry "File"))
                 (title (assoc-ref entry "Title"))
                 (duration (assoc-ref entry "Length"))
                 (seconds (and duration (string->number duration))))
            (if (not (and file (not (string-null? file)) title (integer? seconds) (>= seconds -1)))
                (error "Invalid playlist entry" index))
            (list file title seconds)))
        indices))))

(define (write-m3u path entries)
  (call-with-output-file path
    (lambda (port)
      (display "#EXTM3U\n" port)
      (for-each
        (lambda (entry)
          (display (string-append "#EXTINF:" (number->string (caddr entry)) "," (cadr entry) "\n") port)
          (display (string-append (car entry) "\n") port))
        entries))))

(let ((args (cdr (command-line))))
  (if (not (= (length args) 2)) (error "Usage: guile main.scm input.pls output.m3u"))
  (let ((entries (parse-pls (car args))))
    (write-m3u (cadr args) entries)
    (format #t "Tracks: ~a~%" (length entries))))
