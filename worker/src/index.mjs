import { authorizeTraveler, travelBody, travelData, guideChat } from './travel.mjs';
import { ApiError, authorizeRegistrationCover, authorizeGuestHouseMedia, authorizeRentalMedia, authorizeAgencyMedia, authorizeProfilePhoto, base64url, verifyFirebaseUser } from './firebase.mjs';

const uploadUrl = 'https://upload.imagekit.io/api/v2/files/upload';
const proxyUploadUrl = 'https://upload.imagekit.io/api/v1/files/upload';
const maxBytes = 5 * 1024 * 1024;
const maxDimension = 6000;
const extensions = new Map([['image/jpeg', 'jpg'], ['image/png', 'png'], ['image/webp', 'webp']]);
const encoder = new TextEncoder();
const uuid = /^[a-f0-9]{8}(?:-[a-f0-9]{4}){3}-[a-f0-9]{12}$/;
const startPath = '/v1/media/registration-cover/uploads';
const formats = new Map([['jpg', 'jpg'], ['jpeg', 'jpg'], ['png', 'png'], ['webp', 'webp']]);

async function readJson(request, fields) {
  if (request.headers.get('content-type')?.split(';')[0].trim().toLowerCase() !== 'application/json') {
    throw new ApiError(415, 'json_required');
  }
  const reader = request.body?.getReader();
  if (!reader) throw new ApiError(400, 'invalid_body');
  const decoder = new TextDecoder('utf-8', { fatal: true });
  let content = '', size = 0;
  let value;
  try {
    for (;;) {
      const { value: chunk, done } = await reader.read();
      if (done) break;
      size += chunk.length;
      if (size > 4096) {
        await reader.cancel();
        throw new ApiError(413, 'request_too_large');
      }
      content += decoder.decode(chunk, { stream: true });
    }
    value = JSON.parse(content + decoder.decode());
  } catch (error) {
    if (error instanceof ApiError) throw error;
    throw new ApiError(400, 'invalid_body');
  }
  if (!value || Array.isArray(value) || typeof value !== 'object' ||
      Object.keys(value).length !== fields.length ||
      !fields.every(field => Object.hasOwn(value, field))) {
    throw new ApiError(400, 'invalid_body');
  }
  return value;
}

async function signUpload(fields, issuedAt, expires, env) {
  const header = { alg: 'HS256', typ: 'JWT', kid: env.IMAGEKIT_PUBLIC_KEY };
  const payload = { ...fields, iat: issuedAt, exp: expires };
  const encode = object => base64url(encoder.encode(JSON.stringify(object)));
  const message = `${encode(header)}.${encode(payload)}`;
  const key = await crypto.subtle.importKey(
    'raw', encoder.encode(env.IMAGEKIT_PRIVATE_KEY), { name: 'HMAC', hash: 'SHA-256' }, false, ['sign'],
  );
  const signature = await crypto.subtle.sign('HMAC', key, encoder.encode(message));
  return `${message}.${base64url(new Uint8Array(signature))}`;
}

async function startUpload(request, env, uid) {
  const { contentType, sizeBytes } = await readJson(request, ['contentType', 'sizeBytes']);
  const extension = extensions.get(contentType);
  if (!extension) throw new ApiError(415, 'unsupported_image_type');
  if (!Number.isSafeInteger(sizeBytes) || sizeBytes <= 0) throw new ApiError(400, 'invalid_image_size');
  if (sizeBytes > maxBytes) throw new ApiError(413, 'image_too_large');

  const ownerScope = base64url(encoder.encode(uid));
  const proposedSession = crypto.randomUUID();
  const folder = `/safar/registration-covers/${ownerScope}`;
  const now = Math.floor(Date.now() / 1000);
  const expires = now + 180;
  const row = await env.MEDIA_DB.prepare(`
    INSERT INTO registration_covers (owner_uid, session_id, file_path, expires_at)
    VALUES (?, ?, ?, ?)
    ON CONFLICT(owner_uid) DO UPDATE SET
      session_id = excluded.session_id, file_path = excluded.file_path, expires_at = excluded.expires_at
    WHERE registration_covers.file_id IS NULL AND registration_covers.expires_at <= ?
    RETURNING session_id, file_path, expires_at, image_url
  `).bind(uid, proposedSession, `${folder}/${proposedSession}.${extension}`, expires, now).first();
  const session = row ?? await env.MEDIA_DB.prepare(
    'SELECT session_id, file_path, expires_at, image_url FROM registration_covers WHERE owner_uid = ?',
  ).bind(uid).first();
  if (session?.image_url) return { status: 200, data: { url: session.image_url } };
  if (!session || session.expires_at <= now ||
      session.file_path !== `${folder}/${session.session_id}.${extension}`) {
    throw new ApiError(409, 'cover_upload_in_progress');
  }
  const fields = {
    folder, fileName: `${session.session_id}.${extension}`, useUniqueFileName: false, overwriteFile: false,
    checks: `"file.mime" IN ["image/jpeg","image/png","image/webp"] AND "file.size" <= ${maxBytes}`,
  };
  return {
    status: row ? 201 : 200,
    data: { sessionId: session.session_id, expiresAt: session.expires_at, upload: { url: uploadUrl, fields: {
      ...fields, token: await signUpload(fields, now, session.expires_at, env),
    } } },
  };
}

async function imageKitInfo(fileId, resource, env) {
  const response = await fetch(`https://api.imagekit.io/v1/files/${encodeURIComponent(fileId)}/${resource}`, {
    headers: { Authorization: `Basic ${btoa(`${env.IMAGEKIT_PRIVATE_KEY}:`)}` },
    redirect: 'manual',
  });
  if (response.status === 404) throw new ApiError(400, 'invalid_uploaded_image');
  if (!response.ok) throw new ApiError(502, 'imagekit_unavailable');
  return response.json();
}

async function completeUpload(request, env, uid, sessionId) {
  const { fileId } = await readJson(request, ['fileId']);
  return verifyUploadedFile(fileId, env, uid, sessionId);
}

async function proxyUpload(request, env, uid, sessionId) {
  const type = request.headers.get('content-type');
  const extension = extensions.get(type);
  if (!extension) throw new ApiError(415, 'unsupported_image_type');
  const declaredSize = Number(request.headers.get('content-length'));
  if (declaredSize > maxBytes) throw new ApiError(413, 'image_too_large');
  const row = await env.MEDIA_DB.prepare(
    'SELECT file_path, image_url, expires_at FROM registration_covers WHERE owner_uid = ? AND session_id = ?',
  ).bind(uid, sessionId).first();
  if (!row || row.expires_at <= Math.floor(Date.now() / 1000)) {
    throw new ApiError(404, 'upload_session_not_found');
  }
  if (row.image_url) return { status: 200, data: { url: row.image_url } };
  if (!row.file_path.endsWith(`/${sessionId}.${extension}`)) {
    throw new ApiError(415, 'unsupported_image_type');
  }
  const fileId = await forwardPhoto(request, env, row.file_path, type);
  return verifyUploadedFile(fileId, env, uid, sessionId);
}

async function forwardPhoto(request, env, filePath, type) {
  if (Number(request.headers.get('content-length')) > maxBytes) throw new ApiError(413, 'image_too_large');
  const reader = request.body?.getReader();
  if (!reader) throw new ApiError(400, 'invalid_image_size');
  const chunks = [];
  let size = 0;
  for (;;) {
    const { value, done } = await reader.read();
    if (done) break;
    size += value.byteLength;
    if (size > maxBytes) {
      await reader.cancel();
      throw new ApiError(413, 'image_too_large');
    }
    chunks.push(value);
  }
  if (!size) throw new ApiError(400, 'invalid_image_size');
  const split = filePath.lastIndexOf('/');
  const fileName = filePath.slice(split + 1);
  const form = new FormData();
  form.set('file', new Blob(chunks, { type }), fileName);
  form.set('fileName', fileName);
  form.set('folder', filePath.slice(0, split));
  form.set('useUniqueFileName', 'false');
  form.set('overwriteFile', 'false');
  form.set('checks', `"file.mime" IN ["${type}"] AND "file.size" <= ${maxBytes}`);
  const response = await fetch(proxyUploadUrl, {
    method: 'POST', body: form, redirect: 'manual',
    headers: { Authorization: `Basic ${btoa(`${env.IMAGEKIT_PRIVATE_KEY}:`)}` },
  });
  if (!response.ok) {
    console.error('registration_cover_imagekit_upload_status', response.status);
    throw new ApiError(response.status === 400 ? 422 : 502,
      response.status === 400 ? 'imagekit_rejected_image' : 'imagekit_unavailable');
  }
  const { fileId } = await response.json();
  return fileId;
}

async function uploadBusinessPhoto(request, env, uid, category, resourceId, slot) {
  const type = request.headers.get('content-type');
  const extension = extensions.get(type);
  if (!extension) throw new ApiError(415, 'unsupported_image_type');
  const owner = base64url(encoder.encode(uid));
  const filePath = `/safar/${category}/${owner}/${resourceId}/${slot}-${crypto.randomUUID()}.${extension}`;
  const fileId = await forwardPhoto(request, env, filePath, type);
  return { status: 201, data: { url: await verifiedPhotoUrl(fileId, filePath, env) } };
}


async function verifyUploadedFile(fileId, env, uid, sessionId) {
  if (typeof fileId !== 'string' || !/^[A-Za-z0-9_-]{1,128}$/.test(fileId)) {
    throw new ApiError(400, 'invalid_file_id');
  }
  const row = await env.MEDIA_DB.prepare(
    'SELECT file_path, file_id, image_url FROM registration_covers WHERE owner_uid = ? AND session_id = ?',
  ).bind(uid, sessionId).first();
  if (!row) throw new ApiError(404, 'upload_session_not_found');
  if (row.file_id) {
    if (row.file_id !== fileId) throw new ApiError(409, 'cover_already_verified');
    return { status: 200, data: { url: row.image_url } };
  }
  const url = await verifiedPhotoUrl(fileId, row.file_path, env);
  const result = await env.MEDIA_DB.prepare(`
    UPDATE registration_covers
    SET file_id = ?, image_url = ?
    WHERE owner_uid = ? AND session_id = ? AND (file_id IS NULL OR file_id = ?)
    RETURNING image_url
  `).bind(fileId, url, uid, sessionId, fileId).first();
  if (!result) throw new ApiError(409, 'upload_session_changed');
  return { status: 200, data: { url: result.image_url } };
}

async function verifiedPhotoUrl(fileId, filePath, env) {
  if (typeof fileId !== 'string' || !/^[A-Za-z0-9_-]{1,128}$/.test(fileId)) {
    throw new ApiError(400, 'invalid_file_id');
  }
  const details = await imageKitInfo(fileId, 'details', env);
  if (details.fileId !== fileId || details.filePath !== filePath ||
      details.fileType !== 'image' || !Number.isSafeInteger(details.size) ||
      details.size < 1 || details.size > maxBytes) {
    throw new ApiError(400, 'invalid_uploaded_image');
  }
  const metadata = await imageKitInfo(fileId, 'metadata', env);
  const extension = filePath.split('.').at(-1);
  if (formats.get(metadata.format?.toLowerCase()) !== extension ||
      ![metadata.width, metadata.height].every(value => Number.isInteger(value) && value > 0 && value <= maxDimension)) {
    throw new ApiError(400, 'invalid_uploaded_image');
  }
  return `${env.IMAGEKIT_URL_ENDPOINT.replace(/\/$/, '')}${filePath}`;
}

export async function handleRequest(request, env) {
  let step = 'request';
  const origin = request.headers.get('origin');
  const allowed = Boolean(origin && (env.ALLOWED_ORIGINS ?? '').split(',').map(value => value.trim()).includes(origin));
  const headers = new Headers({
    'Content-Type': 'application/json',
    'Cache-Control': 'no-store',
    'X-Content-Type-Options': 'nosniff',
    Vary: 'Origin',
  });
  if (allowed) headers.set('Access-Control-Allow-Origin', origin);
  const json = (data, status) => new Response(JSON.stringify(data), { status, headers });
  try {
    const path = new URL(request.url).pathname;
    const profilePhoto = path === '/v1/media/profile/avatar';
    const travelRoute = ['/v1/travel/places','/v1/travel/weather','/v1/travel/route','/v1/guide/chat'].includes(path);
    const suffix = path.startsWith(`${startPath}/`) ? path.slice(startPath.length + 1).split('/') : [];
    const sessionRoute = suffix.length === 2 && uuid.test(suffix[0]);
    const completion = sessionRoute && suffix[1] === 'complete';
    const proxy = sessionRoute && suffix[1] === 'photo';
    const roomPhoto = path.match(/^\/v1\/media\/rooms\/([A-Za-z0-9_-]{1,64})\/photos\/(main|supporting[1-4])$/);
    const dealBanner = path.match(/^\/v1\/media\/deals\/([A-Za-z0-9_-]{1,64})\/banner$/);
    const vehiclePhoto = path.match(/^\/v1\/media\/vehicles\/([A-Za-z0-9_-]{1,64})\/photos\/(main|supporting[1-4])$/);
    const agencyPhoto = path.match(/^\/v1\/media\/agency-(packages|deals|settings)\/([A-Za-z0-9_-]{1,64})\/photos\/(main|supporting[1-4])$/);
    const campaignBanner = path.match(/^\/v1\/media\/campaigns\/([A-Za-z0-9_-]{1,64})\/banner$/);
    if (path !== startPath && !completion && !proxy && !roomPhoto && !dealBanner && !vehiclePhoto && !campaignBanner && !agencyPhoto && !travelRoute && !profilePhoto) {
      throw new ApiError(404, 'route_not_found');
    }
    if (request.method === 'OPTIONS') {
      if (!allowed || request.headers.get('access-control-request-method') !== 'POST' ||
          (request.headers.get('access-control-request-headers') ?? '').split(',')
            .some(name => !['', 'authorization', 'content-type'].includes(name.trim().toLowerCase()))) {
        throw new ApiError(403, 'origin_not_allowed');
      }
      headers.set('Access-Control-Allow-Methods', 'POST, OPTIONS');
      headers.set('Access-Control-Allow-Headers', 'Authorization, Content-Type');
      headers.set('Access-Control-Max-Age', '600');
      return new Response(null, { status: 204, headers });
    }
    if (origin && !allowed) throw new ApiError(403, 'origin_not_allowed');
    if (request.method !== 'POST') {
      headers.set('Allow', 'POST, OPTIONS');
      throw new ApiError(405, 'method_not_allowed');
    }
    if (travelRoute) {
      if (!env.FIREBASE_PROJECT_ID || !env.MEDIA_DB) throw new ApiError(503, 'travel_not_configured');
      const user = await verifyFirebaseUser(request, env.FIREBASE_PROJECT_ID);
      await authorizeTraveler(env, user);
      const body = await travelBody(request);
      return json(path === '/v1/guide/chat' ? await guideChat(body, env, user) : await travelData(path, body, env, user), 200);
    }
    if (!env.MEDIA_DB || !env.IMAGEKIT_PRIVATE_KEY || !env.IMAGEKIT_PUBLIC_KEY ||
        !env.IMAGEKIT_URL_ENDPOINT || !env.FIREBASE_PROJECT_ID) {
      throw new ApiError(503, 'uploads_not_configured');
    }
    step = 'firebase_token';
    const user = await verifyFirebaseUser(request, env.FIREBASE_PROJECT_ID);
    step = 'firestore_profile';
    if (profilePhoto) {
      await authorizeProfilePhoto(env.FIREBASE_PROJECT_ID, user);
      const { data, status } = await uploadBusinessPhoto(request, env, user.uid, 'profiles', 'account', 'avatar');
      return json(data, status);
    }
    if (roomPhoto || dealBanner) {
      await authorizeGuestHouseMedia(env.FIREBASE_PROJECT_ID, user);
      step = roomPhoto ? 'room_photo' : 'deal_banner';
      const { data, status } = roomPhoto
        ? await uploadBusinessPhoto(request, env, user.uid, 'rooms', roomPhoto[1], roomPhoto[2])
        : await uploadBusinessPhoto(request, env, user.uid, 'deals', dealBanner[1], 'banner');
      return json(data, status);
    }
    if (vehiclePhoto || campaignBanner) {
      await authorizeRentalMedia(env.FIREBASE_PROJECT_ID, user);
      step = vehiclePhoto ? 'vehicle_photo' : 'campaign_banner';
      const { data, status } = await uploadBusinessPhoto(
        request, env, user.uid,
        vehiclePhoto ? 'fleet' : 'campaigns',
        vehiclePhoto ? vehiclePhoto[1] : campaignBanner[1],
        vehiclePhoto ? vehiclePhoto[2] : 'banner',
      );
      return json(data, status);
    }
    if (agencyPhoto) {
      await authorizeAgencyMedia(env.FIREBASE_PROJECT_ID, user);
      const { data, status } = await uploadBusinessPhoto(request, env, user.uid,
        'agency-' + agencyPhoto[1], agencyPhoto[2], agencyPhoto[3]);
      return json(data, status);
    }
    await authorizeRegistrationCover(env.FIREBASE_PROJECT_ID, user);
    step = proxy ? 'proxy_upload' : completion ? 'verify_upload' : 'issue_upload';
    const { data, status } = proxy
      ? await proxyUpload(request, env, user.uid, suffix[0])
      : completion
      ? await completeUpload(request, env, user.uid, suffix[0])
      : await startUpload(request, env, user.uid);
    return json(data, status);
  } catch (error) {
    if (!(error instanceof ApiError) || error.status >= 500) {
      console.error('registration_cover_failed', step,
        error instanceof ApiError ? error.code : 'unhandled_error');
    }
    if (error instanceof ApiError) return json({ error: error.code }, error.status);
    return json({ error: 'upload_service_unavailable' }, 503);
  }
}

export default { fetch: handleRequest };
