INSERT INTO groupscholar_rec_letter_tracker.rec_letter_requests
  (scholar_name, recommender_name, recommender_email, due_date, status, notes)
VALUES
  ('Avery Lin', 'Dr. Priya Shah', 'pshah@university.edu', '2026-03-01', 'requested', 'STEM scholarship primary letter.'),
  ('Mateo Rivera', 'Prof. Jonah Ellis', 'jellis@college.edu', '2026-03-10', 'pending', 'Follow up after midterm grades.'),
  ('Zara Okafor', 'Ms. Alicia Banks', 'abanks@hs.edu', '2026-02-20', 'requested', 'Leadership focus.'),
  ('Kai Nguyen', 'Dr. Samuel Ortega', 'sortega@university.edu', '2026-02-15', 'received', 'Fast turnaround, thank-you note sent.'),
  ('Lena Park', 'Prof. Miriam Cohen', 'mcohen@college.edu', '2026-03-05', 'requested', 'Asked to include community impact details.');

INSERT INTO groupscholar_rec_letter_tracker.rec_letter_followups
  (request_id, followup_date, channel, notes)
VALUES
  (2, '2026-02-05', 'email', 'Shared updated resume and talking points.'),
  (2, '2026-02-07', 'phone', 'Confirmed timeline for March 10 deadline.'),
  (3, '2026-02-06', 'email', 'Sent reminder with draft bullet points.');
