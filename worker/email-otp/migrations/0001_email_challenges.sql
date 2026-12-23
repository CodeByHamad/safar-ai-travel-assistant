CREATE TABLE IF NOT EXISTS email_challenges (
  uid TEXT PRIMARY KEY,
  challenge_id TEXT NOT NULL UNIQUE,
  email_digest TEXT NOT NULL,
  code_digest TEXT,
  expires_at INTEGER NOT NULL,
  retry_at INTEGER NOT NULL,
  attempts INTEGER NOT NULL DEFAULT 0 CHECK(attempts BETWEEN 0 AND 5),
  status TEXT NOT NULL CHECK(status IN ('reserved','sent','verifying','verified','failed')),
  verified_at INTEGER
);
CREATE TABLE IF NOT EXISTS email_rate_limits (
  scope_hash TEXT PRIMARY KEY,
  count INTEGER NOT NULL,
  expires_at INTEGER NOT NULL
);
