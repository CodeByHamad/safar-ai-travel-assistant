import { ApiError } from '../../src/firebase.mjs';
import { lookupEmailUser, markEmailVerified, serviceAccount } from './firebase_admin.mjs';
import { mailConfigured, sendOtpMail } from './mailer.mjs';
const encoder = new TextEncoder();
const ttl = 300, cooldown = 60, maxAttempts = 5;

export function checkOtpConfiguration(env) {
  if (env.OTP_ENABLED !== 'true' || !env.OTP_DB || !env.FIREBASE_PROJECT_ID ||
      typeof env.OTP_HMAC_SECRET !== 'string' || env.OTP_HMAC_SECRET.length < 32 ||
      !mailConfigured(env)) throw new ApiError(503, 'otp_not_configured');
  serviceAccount(env);
}

function randomCode() {
  const sample = new Uint32Array(1);
  const range = 1_000_000, ceiling = Math.floor(0x100000000 / range) * range;
  do { crypto.getRandomValues(sample); } while (sample[0] >= ceiling);
  return String(sample[0] % range).padStart(6, '0');
}
async function hmacKey(env) {
  return crypto.subtle.importKey('raw', encoder.encode(env.OTP_HMAC_SECRET), {name:'HMAC',hash:'SHA-256'}, false, ['sign','verify']);
}
async function digest(key, message) {
  const bytes = new Uint8Array(await crypto.subtle.sign('HMAC', key, encoder.encode(message)));
  return Array.from(bytes, x => x.toString(16).padStart(2,'0')).join('');
}
function digestBytes(value) {
  if (typeof value !== 'string' || !/^[a-f0-9]{64}$/.test(value)) return new Uint8Array();
  return Uint8Array.from(value.match(/../g), x => parseInt(x,16));
}
function boundMessage(uid, challengeId, emailDigest, code) {
  return JSON.stringify([uid,challengeId,emailDigest,code]);
}
function metadata(row, email, now, sent = true) {
  const [local,domain] = email.split('@');
  return {challengeId:row.challenge_id,expiresIn:Math.max(0,row.expires_at-now),
    retryAfter:Math.max(0,row.retry_at-now),emailHint:`${local[0]}***@${domain}`,sent};
}
async function limit(db, key, scope, maximum, seconds, now) {
  const scopeHash = await digest(key, scope);
  const row = await db.prepare(`INSERT INTO email_rate_limits(scope_hash,count,expires_at) VALUES(?,1,?)
    ON CONFLICT(scope_hash) DO UPDATE SET count=CASE WHEN expires_at<=? THEN 1 ELSE count+1 END,
      expires_at=CASE WHEN expires_at<=? THEN excluded.expires_at ELSE expires_at END
    WHERE expires_at<=? OR count<? RETURNING count,expires_at`)
    .bind(scopeHash,now+seconds,now,now,now,maximum).first();
  if (!row) throw new ApiError(429,'otp_rate_limited',{retryAfter:seconds});
}

export async function emailOtp(action, body, env, user, request, dependencies = {}) {
  checkOtpConfiguration(env);
  if (action==='request' && typeof body.resend!=='boolean') throw new ApiError(400,'otp_invalid_request');
  if (action==='verify' && (typeof body.code!=='string' || !/^\d{6}$/.test(body.code) ||
      typeof body.challengeId!=='string' || !/^[a-f0-9-]{36}$/.test(body.challengeId))) throw new ApiError(400,'otp_invalid_request');
  if (!['request','verify'].includes(action)) throw new ApiError(400,'otp_invalid_request');
  const now = dependencies.now?.() ?? Math.floor(Date.now()/1000);
  const lookup = dependencies.lookup ?? lookupEmailUser;
  const mark = dependencies.mark ?? markEmailVerified;
  const send = dependencies.send ?? sendOtpMail;
  const account = await lookup(env,user.uid);
  if (account.localId !== user.uid || account.disabled || !account.email || /[\r\n<>]/.test(account.email)) throw new ApiError(401,'otp_session_expired');
  if (account.emailVerified === true) return {verified:true};
  if (!Number.isInteger(user.authTime) || now-user.authTime>900 ||
      (account.validSince && user.authTime<Number(account.validSince))) throw new ApiError(401,'otp_recent_login_required');
  const key = await hmacKey(env);
  const emailDigest = await digest(key, account.email.toLowerCase());
  const db = env.OTP_DB;

  if (action === 'request') {
    if (typeof body.resend !== 'boolean') throw new ApiError(400,'otp_invalid_request');
    const existing = await db.prepare('SELECT * FROM email_challenges WHERE uid=?').bind(user.uid).first();
    if (!body.resend && existing?.email_digest === emailDigest && existing.status==='sent' && existing.expires_at>now && existing.attempts<maxAttempts) {
      return metadata(existing, account.email, now);
    }
    if (existing?.retry_at>now) throw new ApiError(429,'otp_resend_wait',{retryAfter:existing.retry_at-now});
    const ip = (request.headers.get('CF-Connecting-IP') ?? 'unknown').slice(0,64);
    await limit(db,key,`uid:${user.uid}`,5,3600,now);
    await limit(db,key,`ip:${ip}`,20,3600,now);
    await limit(db,key,'project:daily',100,86400,now);
    const code = dependencies.code?.() ?? randomCode();
    if (!/^\d{6}$/.test(code)) throw new ApiError(503,'otp_verification_unavailable');
    const challengeId = crypto.randomUUID();
    const codeDigest = await digest(key,boundMessage(user.uid,challengeId,emailDigest,code));
    const row = await db.prepare(`INSERT INTO email_challenges(uid,challenge_id,email_digest,code_digest,expires_at,retry_at,attempts,status)
      VALUES(?,?,?,?,?,?,0,'reserved') ON CONFLICT(uid) DO UPDATE SET
      challenge_id=excluded.challenge_id,email_digest=excluded.email_digest,code_digest=excluded.code_digest,
      expires_at=excluded.expires_at,retry_at=excluded.retry_at,attempts=0,status='reserved',verified_at=NULL
      WHERE email_challenges.retry_at<=? RETURNING *`)
      .bind(user.uid,challengeId,emailDigest,codeDigest,now+ttl,now+cooldown,now).first();
    if (!row) throw new ApiError(429,'otp_resend_wait',{retryAfter:cooldown});
    try {
      await send(env,account.email,code,challengeId);
      const accepted = await db.prepare("UPDATE email_challenges SET status='sent' WHERE uid=? AND challenge_id=? AND status='reserved' RETURNING uid")
        .bind(user.uid,challengeId).first();
      if (!accepted) throw new ApiError(503,'otp_verification_unavailable');
    } catch (error) {
      await db.prepare("UPDATE email_challenges SET status='failed',code_digest=NULL,retry_at=? WHERE uid=? AND challenge_id=?")
        .bind(now+10,user.uid,challengeId).run();
      throw error instanceof ApiError ? error : new ApiError(503,'otp_delivery_failed');
    }
    // Retain no address or OTP in disposable state beyond its short lifetime.
    await db.prepare("DELETE FROM email_challenges WHERE expires_at<? AND status!='verifying'").bind(now-86400).run();
    await db.prepare('DELETE FROM email_rate_limits WHERE expires_at<?').bind(now-86400).run();
    return metadata(row,account.email,now);
  }

  if (action !== 'verify' || typeof body.code !== 'string' || !/^\d{6}$/.test(body.code) ||
      typeof body.challengeId !== 'string' || !/^[a-f0-9-]{36}$/.test(body.challengeId)) throw new ApiError(400,'otp_invalid_request');
  // An atomic attempt reservation prevents parallel guesses exceeding the cap.
  const row = await db.prepare(`UPDATE email_challenges SET attempts=attempts+1
    WHERE uid=? AND challenge_id=? AND email_digest=? AND status='sent' AND expires_at>? AND attempts<? RETURNING *`)
    .bind(user.uid,body.challengeId,emailDigest,now,maxAttempts).first();
  if (!row) throw new ApiError(400,'otp_invalid_or_expired');
  const correct = await crypto.subtle.verify('HMAC',key,digestBytes(row.code_digest),encoder.encode(boundMessage(user.uid,row.challenge_id,emailDigest,body.code)));
  if (!correct) throw new ApiError(400,'otp_invalid_or_expired',{attemptsRemaining:maxAttempts-row.attempts});
  const claimed = await db.prepare("UPDATE email_challenges SET status='verifying' WHERE uid=? AND challenge_id=? AND email_digest=? AND status='sent' RETURNING uid")
    .bind(user.uid,body.challengeId,emailDigest).first();
  if (!claimed) throw new ApiError(409,'otp_verification_pending');
  try {
    await mark(env,user.uid,account.email);
  } catch (error) {
    await db.prepare("UPDATE email_challenges SET status='sent' WHERE uid=? AND challenge_id=? AND status='verifying'")
      .bind(user.uid,body.challengeId).run();
    throw error instanceof ApiError ? error : new ApiError(503,'otp_verification_unavailable');
  }
  await db.prepare("UPDATE email_challenges SET status='verified',code_digest=NULL,verified_at=? WHERE uid=? AND challenge_id=?")
    .bind(now,user.uid,body.challengeId).run();
  return {verified:true};
}
