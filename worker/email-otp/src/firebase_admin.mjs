import { ApiError, base64url } from '../../src/firebase.mjs';
const encoder = new TextEncoder();
const tokens = new Map(), pending = new Map();

export function serviceAccount(env) {
  let value;
  try { value = JSON.parse(env.FIREBASE_SERVICE_ACCOUNT_JSON ?? ''); } catch { throw new ApiError(503, 'otp_not_configured'); }
  if (value.project_id !== env.FIREBASE_PROJECT_ID || !/^[^\s@]+@[^\s@]+\.iam\.gserviceaccount\.com$/.test(value.client_email ?? '') ||
      !value.private_key?.includes('BEGIN PRIVATE KEY')) throw new ApiError(503, 'otp_not_configured');
  return value;
}

async function accessToken(env) {
  const account = serviceAccount(env);
  const cacheKey = `${account.client_email}:${account.private_key_id ?? ''}`;
  const now = Math.floor(Date.now() / 1000);
  const cachedToken = tokens.get(cacheKey);
  if (cachedToken?.expires > now + 60) return cachedToken.value;
  if (pending.has(cacheKey)) return pending.get(cacheKey);
  const loadingToken = (async () => {
    try {
      const encode = value => base64url(encoder.encode(JSON.stringify(value)));
      const message = `${encode({alg:'RS256',typ:'JWT'})}.${encode({
        iss:account.client_email, scope:'https://www.googleapis.com/auth/cloud-platform',
        aud:'https://oauth2.googleapis.com/token',iat:now,exp:now+900,
      })}`;
      const pem = account.private_key.replace(/-----[^-]+-----/g, '').replace(/\s/g, '');
      const der = Uint8Array.from(atob(pem), c => c.charCodeAt(0));
      const key = await crypto.subtle.importKey('pkcs8', der, {name:'RSASSA-PKCS1-v1_5',hash:'SHA-256'}, false, ['sign']);
      const signature = await crypto.subtle.sign('RSASSA-PKCS1-v1_5', key, encoder.encode(message));
      const response = await fetch('https://oauth2.googleapis.com/token', {
        method:'POST',headers:{'Content-Type':'application/x-www-form-urlencoded'},
        body:new URLSearchParams({grant_type:'urn:ietf:params:oauth:grant-type:jwt-bearer',assertion:`${message}.${base64url(new Uint8Array(signature))}`}),
        redirect:'error',signal:AbortSignal.timeout(10000),
      });
      if (!response.ok) throw Error('OAuth authorization failed');
      const result = await response.json();
      if (typeof result.access_token !== 'string' || !result.access_token || !Number.isFinite(result.expires_in)) throw Error('OAuth response invalid');
      tokens.set(cacheKey, {value:result.access_token,expires:now+Math.min(result.expires_in,3600)});
      return result.access_token;
    } catch { throw new ApiError(503, 'otp_verification_unavailable'); }
  })().finally(() => { pending.delete(cacheKey); });
  pending.set(cacheKey, loadingToken);
  return loadingToken;
}

async function adminRequest(env, action, body) {
  const token = await accessToken(env);
  let response;
  try {
    response = await fetch(`https://identitytoolkit.googleapis.com/v1/projects/${encodeURIComponent(env.FIREBASE_PROJECT_ID)}/accounts:${action}`, {
      method:'POST',headers:{Authorization:`Bearer ${token}`,'Content-Type':'application/json'},
      body:JSON.stringify(body),redirect:'error',signal:AbortSignal.timeout(10000),
    });
  } catch { throw new ApiError(503, 'otp_verification_unavailable'); }
  if (!response.ok) throw new ApiError(503, 'otp_verification_unavailable');
  return response.json();
}

export async function lookupEmailUser(env, uid) {
  const result = await adminRequest(env, 'lookup', {localId:[uid]});
  const user = result.users?.find(user => user.localId === uid);
  if (!user || user.disabled || typeof user.email !== 'string' || user.email.length > 254 || /[\r\n<>]/.test(user.email)) {
    throw new ApiError(401, 'otp_session_expired');
  }
  return user;
}

export async function markEmailVerified(env, uid, email) {
  // Explicitly assert the address proved by the OTP, never a client-supplied address.
  const result = await adminRequest(env, 'update', {localId:uid,email,emailVerified:true});
  if (result.localId !== uid || result.email?.toLowerCase() !== email.toLowerCase() || result.emailVerified !== true) {
    throw new ApiError(503, 'otp_verification_unavailable');
  }
}
