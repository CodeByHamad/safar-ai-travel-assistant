import assert from 'node:assert/strict';
import { createHmac } from 'node:crypto';
import { readFileSync } from 'node:fs';
import { DatabaseSync } from 'node:sqlite';
import { test } from 'node:test';
import { base64url, verifyFirebaseUser } from '../src/firebase.mjs';
import { handleRequest } from '../src/index.mjs';

const db = new DatabaseSync(':memory:');
db.exec(readFileSync(new URL('../migrations/0001_registration_covers.sql', import.meta.url), 'utf8'));
const env = {
  FIREBASE_PROJECT_ID: 'safar-travel-assistant',
  IMAGEKIT_URL_ENDPOINT: 'https://ik.imagekit.io/safarapp2026',
  IMAGEKIT_PUBLIC_KEY: 'public_test',
  IMAGEKIT_PRIVATE_KEY: 'local-test-key',
  ALLOWED_ORIGINS: 'https://safar.example.test',
  MEDIA_DB: {
    prepare(sql) {
      return { bind: (...args) => ({ first: async () => db.prepare(sql).get(...args) }) };
    },
  },
};
const origin = 'https://worker.example.test';
const endpoint = '/v1/media/registration-cover/uploads';
const now = Math.floor(Date.now() / 1000);
const algorithm = { name: 'RSASSA-PKCS1-v1_5', modulusLength: 2048, publicExponent: Uint8Array.of(1, 0, 1), hash: 'SHA-256' };
const keys = await crypto.subtle.generateKey(algorithm, true, ['sign', 'verify']);
const jwk = { ...await crypto.subtle.exportKey('jwk', keys.publicKey), kid: 'test-key', alg: 'RS256' };
const keyFor = async kid => kid === jwk.kid ? jwk : undefined;

async function token(uid, changes = {}, header = {}) {
  const encode = value => Buffer.from(JSON.stringify(value)).toString('base64url');
  const payload = {
    sub: uid, aud: env.FIREBASE_PROJECT_ID,
    iss: `https://securetoken.google.com/${env.FIREBASE_PROJECT_ID}`,
    exp: now + 300, iat: now, auth_time: now - 10, ...changes,
  };
  const message = `${encode({ alg: 'RS256', kid: jwk.kid, ...header })}.${encode(payload)}`;
  const signature = await crypto.subtle.sign(algorithm.name, keys.privateKey, Buffer.from(message));
  return `${message}.${base64url(new Uint8Array(signature))}`;
}

function request(path, bearer, body, method = 'POST', headers = {}) {
  return new Request(origin + path, {
    method, headers: {
      ...(bearer ? { Authorization: `Bearer ${bearer}` } : {}),
      ...(body ? { 'Content-Type': 'application/json' } : {}),
      ...headers,
    },
    ...(body ? { body: JSON.stringify(body) } : {}),
  });
}

test('verifies signed Firebase tokens and rejects invalid claims, keys, and signatures', async () => {
  const valid = await token('owner');
  assert.equal((await verifyFirebaseUser(request(endpoint, valid), env.FIREBASE_PROJECT_ID, keyFor, now)).uid, 'owner');
  const cases = [
    await token('owner', { exp: now - 1 }),
    await token('owner', { aud: 'another-project' }),
    await token('owner', { iss: 'https://example.test' }),
    await token('owner', { auth_time: now + 600 }),
    await token('owner', {}, { kid: 'unknown' }),
    await token('owner', {}, { alg: 'none' }),
    `${valid.slice(0, valid.lastIndexOf('.') + 1)}${Buffer.alloc(256).toString('base64url')}`,
  ];
  for (const invalid of cases) {
    await assert.rejects(
      verifyFirebaseUser(request(endpoint, invalid), env.FIREBASE_PROJECT_ID, keyFor, now),
      { status: 401 },
    );
  }
});

test('registration cover routes enforce role, owner, file metadata, retries and CORS', async t => {
  const ownerToken = await token('owner');
  const otherToken = await token('other');
  const travelerToken = await token('traveler');
  const completeToken = await token('already-complete');
  const roomOwner = await token('room-owner');
  const rentalOwner = await token('rental-owner');
  const agencyOwner = await token('agency-owner');
  let expectedPath;
  let avatarOwner = 'traveler';
  let format = 'jpeg';
  let inspectedFileId = 'ik_good';
  let forwarded = 0;
  t.mock.method(globalThis, 'fetch', async (url, options) => {
    assert.equal(options.redirect, 'manual');
    if (url.startsWith('https://www.googleapis.com/service_accounts/v1/jwk/')) {
      return Response.json({ keys: [jwk] }, { headers: { 'Cache-Control': 'max-age=3600' } });
    }
    if (url.startsWith('https://firestore.googleapis.com/')) {
      const uid = url.split('/').at(-1);
      assert.ok(options.headers.Authorization.startsWith('Bearer '));
      if (url.includes('/businessProfiles/')) {
        assert.ok(['room-owner', 'rental-owner', 'agency-owner'].includes(uid));
        return Response.json({ fields: {
          ownerUid: { stringValue: uid },
          businessType: { stringValue: uid === 'agency-owner' ? 'travelAgency' : uid === 'rental-owner' ? 'carRental' : 'guestHouse' },
          profileStatus: { stringValue: 'complete' },
        } });
      }
      return Response.json({ fields: {
        uid: { stringValue: uid },
        role: { stringValue: uid === 'agency-owner' ? 'travelAgency' : uid === 'rental-owner' ? 'carRental' : uid === 'traveler' ? 'traveler' : 'guestHouse' },
        profileStatus: { stringValue: ['already-complete', 'room-owner', 'rental-owner', 'agency-owner', 'traveler'].includes(uid) ? 'complete' : 'pending' },
      } });
    }
    if (url.endsWith('/details')) {
      assert.equal(options.headers.Authorization, `Basic ${btoa('local-test-key:')}`);
      return Response.json({ fileId: inspectedFileId, filePath: expectedPath, size: 4000, fileType: 'image' });
    }
    if (url.endsWith('/metadata')) return Response.json({ format, width: 200, height: 100 });
    if (url === 'https://upload.imagekit.io/api/v1/files/upload') {
      forwarded++;
      assert.equal(options.headers.Authorization, `Basic ${btoa('local-test-key:')}`);
      assert.equal(options.body.get('overwriteFile'), 'false');
      assert.equal(options.body.get('useUniqueFileName'), 'false');
      const path = `${options.body.get('folder')}/${options.body.get('fileName')}`;
      if (path.startsWith('/safar/profiles/')) {
        assert.ok(path.startsWith('/safar/profiles/' + Buffer.from(avatarOwner).toString('base64url') + '/account/avatar-'));
        expectedPath = path;
      } else if (path.startsWith('/safar/agency-')) {
        assert.ok(path.includes('/' + Buffer.from('agency-owner').toString('base64url') + '/'));
        expectedPath = path;
      } else if (path.startsWith('/safar/rooms/')) {
        const ownerPath = Buffer.from('room-owner').toString('base64url');
        assert.ok(path.startsWith(`/safar/rooms/${ownerPath}/room-1/supporting4-`));
        expectedPath = path;
      } else if (path.startsWith('/safar/fleet/')) {
        const ownerPath = Buffer.from('rental-owner').toString('base64url');
        assert.ok(path.startsWith(`/safar/fleet/${ownerPath}/vehicle-1/`));
        expectedPath = path;
      } else if (path.startsWith('/safar/campaigns/')) {
        const ownerPath = Buffer.from('rental-owner').toString('base64url');
        assert.ok(path.startsWith(`/safar/campaigns/${ownerPath}/campaign-1/banner-`));
        expectedPath = path;
      } else if (path.startsWith('/safar/deals/')) {
        const ownerPath = Buffer.from('room-owner').toString('base64url');
        assert.ok(path.startsWith(`/safar/deals/${ownerPath}/deal-1/banner-`));
        expectedPath = path;
      } else {
        assert.equal(path, expectedPath);
      }
      assert.equal(options.body.get('file').type, 'image/jpeg');
      return Response.json({ fileId: inspectedFileId });
    }
    throw new Error(`Unexpected request to ${url}`);
  });
  const call = (path, bearer, body, method, headers) => handleRequest(request(path, bearer, body, method, headers), env);
  const spec = { contentType: 'image/jpeg', sizeBytes: 4000 };
  assert.equal((await call(endpoint, undefined, spec)).status, 401);
  assert.equal((await call(endpoint, travelerToken, spec)).status, 403);
  assert.equal((await call(endpoint, completeToken, spec)).status, 403);
  assert.equal((await call(endpoint, ownerToken, { ...spec, uid: 'other' })).status, 400);
  assert.equal((await call(endpoint, ownerToken, { ...spec, sizeBytes: 20_000_000 })).status, 413);
  assert.equal((await call(endpoint, ownerToken, { ...spec, contentType: 'image/svg+xml' })).status, 415);
  assert.equal((await call(endpoint, ownerToken, undefined, 'GET')).status, 405);
  const preflight = await call(endpoint, undefined, undefined, 'OPTIONS', {
    Origin: 'https://safar.example.test', 'Access-Control-Request-Method': 'POST',
    'Access-Control-Request-Headers': 'Authorization, Content-Type',
  });
  assert.equal(preflight.status, 204);
  assert.equal(preflight.headers.get('Access-Control-Allow-Origin'), 'https://safar.example.test');
  assert.equal((await call(endpoint, ownerToken, spec, 'POST', { Origin: 'https://other.example' })).status, 403);

  const [first, second] = await Promise.all([call(endpoint, ownerToken, spec), call(endpoint, ownerToken, spec)]);
  assert.deepEqual([first.status, second.status].sort(), [200, 201]);
  const started = await first.json();
  const retried = await second.json();
  assert.equal(retried.sessionId, started.sessionId);
  assert.equal(retried.expiresAt, started.expiresAt);
  assert.equal(retried.upload.fields.fileName, started.upload.fields.fileName);
  assert.equal((await call(endpoint, ownerToken, { ...spec, contentType: 'image/png' })).status, 409);
  const fields = started.upload.fields;
  expectedPath = `${fields.folder}/${fields.fileName}`;
  const [header, payload, signature] = fields.token.split('.');
  const signed = JSON.parse(Buffer.from(payload, 'base64url'));
  assert.equal(signed.overwriteFile, false);
  assert.equal(signed.folder, fields.folder);
  assert.equal(signed.checks, fields.checks);
  assert.equal(signature, createHmac('sha256', env.IMAGEKIT_PRIVATE_KEY).update(`${header}.${payload}`).digest('base64url'));
  assert.ok(!JSON.stringify(started).includes(env.IMAGEKIT_PRIVATE_KEY));
  const finish = `${endpoint}/${started.sessionId}/complete`;
  assert.equal((await call(finish, otherToken, { fileId: 'ik_good' })).status, 404);
  assert.equal((await call(finish, ownerToken, { fileId: 'ik_wrong' })).status, 400);
  const correctPath = expectedPath;
  expectedPath = '/safar/foreign/image.jpg';
  assert.equal((await call(finish, ownerToken, { fileId: 'ik_good' })).status, 400);
  expectedPath = correctPath;
  format = 'gif';
  assert.equal((await call(finish, ownerToken, { fileId: 'ik_good' })).status, 400);
  format = 'jpeg';
  const sendPhoto = (bearer, type = 'image/jpeg') => handleRequest(new Request(
    `${origin}${endpoint}/${started.sessionId}/photo`,
    { method: 'POST', headers: { Authorization: `Bearer ${bearer}`, 'Content-Type': type },
      body: Uint8Array.of(0xff, 0xd8, 0xff) },
  ), env);
  assert.equal((await sendPhoto(otherToken)).status, 404);
  assert.equal((await sendPhoto(ownerToken, 'image/png')).status, 415);
  assert.equal(forwarded, 0);
  const completed = await sendPhoto(ownerToken);
  assert.equal(completed.status, 200);
  const cover = await completed.json();
  assert.equal(cover.url, env.IMAGEKIT_URL_ENDPOINT + correctPath);
  assert.deepEqual(await (await call(finish, ownerToken, { fileId: 'ik_good' })).json(), cover);
  assert.deepEqual(await (await call(endpoint, ownerToken, spec)).json(), cover);
  assert.deepEqual(await (await sendPhoto(ownerToken)).json(), cover);
  assert.equal(forwarded, 1);
  const roomPhoto = (bearer, slot) => handleRequest(new Request(
    `${origin}/v1/media/rooms/room-1/photos/${slot}`,
    { method: 'POST', headers: { Authorization: `Bearer ${bearer}`, 'Content-Type': 'image/jpeg' },
      body: Uint8Array.of(0xff, 0xd8, 0xff) },
  ), env);
  assert.equal((await roomPhoto(travelerToken, 'supporting4')).status, 403);
  assert.equal((await roomPhoto(ownerToken, 'supporting4')).status, 403);
  assert.equal((await roomPhoto(roomOwner, 'supporting5')).status, 404);
  assert.equal(forwarded, 1);
  const roomResult = await roomPhoto(roomOwner, 'supporting4');
  assert.equal(roomResult.status, 201);
  assert.equal((await roomResult.json()).url, env.IMAGEKIT_URL_ENDPOINT + expectedPath);
  assert.equal(forwarded, 2);
  const sendBanner = bearer => handleRequest(new Request(
    `${origin}/v1/media/deals/deal-1/banner`,
    { method: 'POST', headers: { Authorization: `Bearer ${bearer}`, 'Content-Type': 'image/jpeg' },
      body: Uint8Array.of(0xff, 0xd8, 0xff) },
  ), env);
  assert.equal((await sendBanner(travelerToken)).status, 403);
  assert.equal((await sendBanner(ownerToken)).status, 403);
  assert.equal(forwarded, 2);
  const banner = await sendBanner(roomOwner);
  assert.equal(banner.status, 201);
  assert.equal((await banner.json()).url, env.IMAGEKIT_URL_ENDPOINT + expectedPath);
  assert.equal(forwarded, 3);
  const vehiclePhoto = (bearer, slot) => handleRequest(new Request(
    `${origin}/v1/media/vehicles/vehicle-1/photos/${slot}`,
    { method: 'POST', headers: { Authorization: `Bearer ${bearer}`, 'Content-Type': 'image/jpeg' },
      body: Uint8Array.of(0xff, 0xd8, 0xff) },
  ), env);
  assert.equal((await vehiclePhoto(travelerToken, 'main')).status, 403);
  assert.equal((await vehiclePhoto(roomOwner, 'main')).status, 403);
  assert.equal((await vehiclePhoto(rentalOwner, 'supporting5')).status, 404);
  for (const slot of ['main', 'supporting1', 'supporting2', 'supporting3', 'supporting4']) {
    const response = await vehiclePhoto(rentalOwner, slot);
    assert.equal(response.status, 201);
    assert.equal((await response.json()).url, env.IMAGEKIT_URL_ENDPOINT + expectedPath);
  }
  const campaignBanner = bearer => handleRequest(new Request(
    `${origin}/v1/media/campaigns/campaign-1/banner`,
    {method:'POST',headers:{Authorization:`Bearer ${bearer}`,'Content-Type':'image/jpeg'},
     body:Uint8Array.of(0xff,0xd8,0xff)},
  ), env);
  assert.equal((await campaignBanner(travelerToken)).status,403);
  assert.equal((await campaignBanner(roomOwner)).status,403);
  const campaign = await campaignBanner(rentalOwner);
  assert.equal(campaign.status,201);
  assert.equal((await campaign.json()).url,env.IMAGEKIT_URL_ENDPOINT+expectedPath);
  const agencyPhoto = (bearer, resource, slot='main') => handleRequest(new Request(
    origin + '/v1/media/agency-' + resource + '/package-1/photos/' + slot,
    {method:'POST', headers:{Authorization:'Bearer ' + bearer,'Content-Type':'image/jpeg'},body:Uint8Array.of(0xff,0xd8,0xff)}), env);
  for (const roleToken of [travelerToken, roomOwner, rentalOwner, ownerToken]) {
    assert.equal((await agencyPhoto(roleToken, 'packages')).status,403);
  }
  assert.equal((await agencyPhoto(agencyOwner,'packages','supporting5')).status,404);
  for (const resource of ['packages','deals','settings']) {
    for (const slot of ['main','supporting1','supporting2','supporting3','supporting4']) {
      const response = await agencyPhoto(agencyOwner,resource,slot);
      assert.equal(response.status,201);
      assert.equal((await response.json()).url,env.IMAGEKIT_URL_ENDPOINT+expectedPath);
    }
  }
  const avatar = (bearer, path='/v1/media/profile/avatar', type='image/jpeg', extra={}) => handleRequest(new Request(origin + path, {
    method:'POST', headers:{...(bearer ? {Authorization:'Bearer ' + bearer} : {}), 'Content-Type':type, ...extra}, body:Uint8Array.of(0xff,0xd8,0xff),
  }), env);
  assert.equal((await avatar(null)).status,401);
  assert.equal((await avatar(ownerToken)).status,403); // Incomplete owner profile.
  assert.equal((await avatar(travelerToken, '/v1/media/profile/room-owner/avatar')).status,404);
  assert.equal((await avatar(travelerToken, '/v1/media/profile/avatar', 'image/svg+xml')).status,415);
  assert.equal((await avatar(travelerToken, '/v1/media/profile/avatar', 'image/jpeg', {'Content-Length':String(6*1024*1024)})).status,413);
  const ownAvatar = await avatar(travelerToken, '/v1/media/profile/avatar?uid=room-owner');
  assert.equal(ownAvatar.status,201); // Client query cannot select another owner.
  assert.equal((await ownAvatar.json()).url, env.IMAGEKIT_URL_ENDPOINT + expectedPath);
  avatarOwner = 'room-owner';
  assert.equal((await avatar(roomOwner)).status,201);

});
