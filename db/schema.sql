CREATE SCHEMA IF NOT EXISTS groupscholar_rec_letter_tracker;

CREATE TABLE IF NOT EXISTS groupscholar_rec_letter_tracker.rec_letter_requests (
  id SERIAL PRIMARY KEY,
  scholar_name TEXT NOT NULL,
  recommender_name TEXT NOT NULL,
  recommender_email TEXT NOT NULL,
  due_date DATE NOT NULL,
  status TEXT NOT NULL DEFAULT 'requested',
  notes TEXT,
  created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT now()
);

CREATE TABLE IF NOT EXISTS groupscholar_rec_letter_tracker.rec_letter_followups (
  id SERIAL PRIMARY KEY,
  request_id INTEGER NOT NULL REFERENCES groupscholar_rec_letter_tracker.rec_letter_requests(id) ON DELETE CASCADE,
  followup_date DATE NOT NULL DEFAULT current_date,
  channel TEXT NOT NULL,
  notes TEXT NOT NULL,
  created_at TIMESTAMPTZ NOT NULL DEFAULT now()
);

CREATE INDEX IF NOT EXISTS rec_letter_requests_status_idx
  ON groupscholar_rec_letter_tracker.rec_letter_requests(status);

CREATE INDEX IF NOT EXISTS rec_letter_requests_due_idx
  ON groupscholar_rec_letter_tracker.rec_letter_requests(due_date);

CREATE INDEX IF NOT EXISTS rec_letter_followups_request_idx
  ON groupscholar_rec_letter_tracker.rec_letter_followups(request_id);
