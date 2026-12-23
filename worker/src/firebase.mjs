const keysUrl = 'https://www.googleapis.com/service_accounts/v1/jwk/securetoken@system.gserviceaccount.com';
const encoder = new TextEncoder();
let cache = { expires: 0, refreshed: 0, keys: new Map() };
let loadingKeys;

export class ApiError extends Error {
  constructor(status, code, details = {}) {
    super(code);
    this.status = status;
    this.code = code;
    this.details = details;
  }
}

export function base64url(bytes) {
  return btoa(String.fromCharCode(...bytes))
    .replaceAll('+', '-').replaceAll('/', '_').replace(/=+$/, '');
}

function decode(value) {
  if (!/^[A-Za-z0-9_-]+$/.test(value)) throw new Error('Invalid encoding');
  return Uint8Array.from(atob(value.replaceAll('-', '+').replaceAll('_', '/')), c => c.charCodeAt(0));
}

async function getKey(kid) {
  const now = Date.now();
  if (now >= cache.expires || (!cache.keys.has(kid) && now - cache.refreshed > 30_000)) {
    loadingKeys ??= (async () => {
      try {
        const response = await fetch(keysUrl, { redirect: 'manual' });
        if (!response.ok) {
          console.error('firebase_key_fetch_status', response.status);
          throw new Error('Signing keys unavailable');
        }
        const { keys } = await response.json();
        if (!Array.isArray(keys) || !keys.length) throw new Error('Invalid signing keys');
        const maxAge = Number(response.headers.get('cache-control')?.match(/max-age=(\d+)/i)?.[1] ?? 0);
        cache = { expires: now + maxAge * 1000, refreshed: now, keys: new Map(keys.map(key => [key.kid, key])) };
      } catch {
        throw new ApiError(503, 'firebase_keys_unavailable');
      }
    })().finally(() => { loadingKeys = undefined; });
    await loadingKeys;
  }
  return cache.keys.get(kid);
}

export async function verifyFirebaseUser(request, projectId, keyFor = getKey, now = Math.floor(Date.now() / 1000)) {
  const token = request.headers.get('authorization')?.match(/^Bearer ([\w.-]+)$/i)?.[1];
  const invalid = new ApiError(401, 'invalid_firebase_token');
  if (!token || token.length > 8192) throw invalid;
  const parts = token.split('.');
  if (parts.length !== 3) throw invalid;
  let header, claims, signature;
  try {
    const decoder = new TextDecoder('utf-8', { fatal: true });
    header = JSON.parse(decoder.decode(decode(parts[0])));
    claims = JSON.parse(decoder.decode(decode(parts[1])));
    signature = decode(parts[2]);
  } catch {
    throw invalid;
  }
  if (header?.alg !== 'RS256' || header.crit !== undefined ||
      typeof header.kid !== 'string' || !/^[\w-]{1,128}$/.test(header.kid) ||
      claims?.aud !== projectId || claims.iss !== `https://securetoken.google.com/${projectId}` ||
      typeof claims.sub !== 'string' || !claims.sub.trim() || claims.sub.length > 128 ||
      /[\/\u0000-\u001f]/.test(claims.sub) ||
      !Number.isInteger(claims.exp) || claims.exp <= now ||
      !Number.isInteger(claims.iat) || claims.iat < 0 || claims.iat > now + 30 ||
      claims.exp <= claims.iat ||
      !Number.isInteger(claims.auth_time) || claims.auth_time < 0 ||
      claims.auth_time > now + 30 || claims.auth_time > claims.iat + 30) {
    throw invalid;
  }
  const jwk = await keyFor(header.kid);
  if (jwk?.kty !== 'RSA' || (jwk.alg && jwk.alg !== 'RS256')) throw invalid;
  try {
    const algorithm = { name: 'RSASSA-PKCS1-v1_5', hash: 'SHA-256' };
    const key = await crypto.subtle.importKey('jwk', jwk, algorithm, false, ['verify']);
    if (await crypto.subtle.verify(algorithm.name, key, signature, encoder.encode(parts.slice(0, 2).join('.')))) {
      return { uid: claims.sub, token, emailVerified: claims.email_verified === true, authTime: claims.auth_time };
    }
  } catch {
    // Invalid key or signature.
  }
  throw invalid;
}

const businessRoles = new Set(['guestHouse', 'carRental', 'travelAgency']);

export async function authorizeRegistrationCover(projectId, { uid, token }) {
  const fields = await firestoreDocument(projectId, token, 'users', uid);
  if (fields?.uid?.stringValue !== uid ||
      fields?.profileStatus?.stringValue !== 'pending' ||
      !businessRoles.has(fields?.role?.stringValue)) {
    throw new ApiError(403, 'cover_not_allowed');
  }
}

export async function authorizeGuestHouseMedia(projectId, { uid, token }) {
  const user = await firestoreDocument(projectId, token, 'users', uid);
  if (user?.uid?.stringValue !== uid || user.role?.stringValue !== 'guestHouse' ||
      user.profileStatus?.stringValue !== 'complete') {
    throw new ApiError(403, 'guest_house_media_not_allowed');
  }
  const business = await firestoreDocument(projectId, token, 'businessProfiles', uid);
  if (business?.ownerUid?.stringValue !== uid ||
      business.businessType?.stringValue !== 'guestHouse' ||
      business.profileStatus?.stringValue !== 'complete') {
    throw new ApiError(403, 'guest_house_media_not_allowed');
  }
}

export async function authorizeRentalMedia(projectId, { uid, token }) {
  const user = await firestoreDocument(projectId, token, 'users', uid);
  if (user?.uid?.stringValue !== uid || user.role?.stringValue !== 'carRental' ||
      user.profileStatus?.stringValue !== 'complete') {
    throw new ApiError(403, 'rental_media_not_allowed');
  }
  const business = await firestoreDocument(projectId, token, 'businessProfiles', uid);
  if (business?.ownerUid?.stringValue !== uid ||
      business.businessType?.stringValue !== 'carRental' ||
      business.profileStatus?.stringValue !== 'complete') {
    throw new ApiError(403, 'rental_media_not_allowed');
  }
}

async function firestoreDocument(projectId, token, collection, uid) {
  const response = await fetch(
    `https://firestore.googleapis.com/v1/projects/${projectId}/databases/(default)/documents/${collection}/${encodeURIComponent(uid)}`,
    { headers: { Authorization: `Bearer ${token}` }, redirect: 'manual' },
  );
  if ([401, 403, 404].includes(response.status)) return null;
  if (!response.ok) throw new ApiError(503, 'profile_unavailable');
  const { fields } = await response.json();
  return fields;
}

export async function authorizeProfilePhoto(projectId, { uid, token }) {
  const user = await firestoreDocument(projectId, token, 'users', uid);
  if (user?.uid?.stringValue !== uid || user.profileStatus?.stringValue !== 'complete' ||
      !['traveler', 'guestHouse', 'carRental', 'travelAgency'].includes(user.role?.stringValue)) {
    throw new ApiError(403, 'profile_photo_not_allowed');
  }
}

export async function authorizeAgencyMedia(projectId, { uid, token }) {
  const user = await firestoreDocument(projectId, token, 'users', uid);
  if (user?.uid?.stringValue !== uid || user.role?.stringValue !== 'travelAgency' ||
      user.profileStatus?.stringValue !== 'complete') throw new ApiError(403, 'agency_media_not_allowed');
  const business = await firestoreDocument(projectId, token, 'businessProfiles', uid);
  if (business?.ownerUid?.stringValue !== uid || business.businessType?.stringValue !== 'travelAgency' ||
      business.profileStatus?.stringValue !== 'complete') throw new ApiError(403, 'agency_media_not_allowed');
}
