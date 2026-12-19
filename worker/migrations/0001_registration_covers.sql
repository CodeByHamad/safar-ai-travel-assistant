CREATE TABLE registration_covers (
  owner_uid TEXT PRIMARY KEY,
  session_id TEXT NOT NULL UNIQUE,
  file_path TEXT NOT NULL UNIQUE,
  expires_at INTEGER NOT NULL,
  file_id TEXT UNIQUE,
  image_url TEXT,
  CHECK ((file_id IS NULL) = (image_url IS NULL))
);
