const projectId = 'demo-safar-travel-assistant';
const bucket = `${projectId}.appspot.com`;
const base = `http://127.0.0.1:9199/v0/b/${bucket}/o`;

function token(uid, email) {
  const encode = (value) => Buffer.from(JSON.stringify(value)).toString('base64url');
  const now = Math.floor(Date.now() / 1000);
  return `${encode({ alg: 'none', typ: 'JWT' })}.${encode({
    iss: `https://securetoken.google.com/${projectId}`,
    aud: projectId,
    sub: uid,
    user_id: uid,
    email,
    email_verified: true,
    auth_time: now,
    iat: now,
    exp: now + 3600,
    firebase: { identities: { email: [email] }, sign_in_provider: 'password' },
  })}.emulator`;
}

async function expectStatus(label, response, expected) {
  if (response.status !== expected) {
    throw new Error(`${label}: expected HTTP ${expected}, got ${response.status}: ${await response.text()}`);
  }
  console.log(`PASS ${label}`);
}

async function upload(path, uid, email, image, contentType = 'image/png') {
  return fetch(`${base}?uploadType=media&name=${encodeURIComponent(path)}`, {
    method: 'POST',
    headers: {
      Authorization: `Bearer ${token(uid, email)}`,
      'Content-Type': contentType,
    },
    body: image,
  });
}

async function main() {
  const uid = process.env.SAFAR_RULES_OWNER_UID || 'rules-smoke-owner';
  const email = process.env.SAFAR_RULES_OWNER_EMAIL || `${uid}@example.test`;
  const travelerUid = process.env.SAFAR_RULES_TRAVELER_UID || `${uid}-traveler`;
  const travelerEmail = process.env.SAFAR_RULES_TRAVELER_EMAIL || `traveler-${email}`;

  const objectPath = `businesses/${uid}/rooms/storage-smoke.png`;
  const image = Buffer.from(
    'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mP8/x8AAwMCAO+/p6sAAAAASUVORK5CYII=',
    'base64',
  );
  const objectUrl = `${base}/${encodeURIComponent(objectPath)}?alt=media`;
  const owner = token(uid, email);
  const traveler = token(travelerUid, travelerEmail);
  const other = token(`${uid}-other`, `other-${email}`);

  await expectStatus('owner uploads room image', await upload(objectPath, uid, email, image), 200);
  await expectStatus('owner reads own room image', await fetch(objectUrl, {
    headers: { Authorization: `Bearer ${owner}` },
  }), 200);
  await expectStatus('traveler reads public room image', await fetch(objectUrl, {
    headers: { Authorization: `Bearer ${traveler}` },
  }), 200);
  await expectStatus('unrelated account cannot read room image', await fetch(objectUrl, {
    headers: { Authorization: `Bearer ${other}` },
  }), 403);
  await expectStatus('traveler cannot upload business image', await upload(objectPath, travelerUid, travelerEmail, image), 403);
  await expectStatus('non-image upload is denied', await upload(
    `businesses/${uid}/rooms/not-image.txt`, uid, email, Buffer.from('plain text'), 'text/plain',
  ), 403);
  await expectStatus('owner replaces own room image', await upload(objectPath, uid, email, image), 200);
  await expectStatus('unrelated account cannot delete room image', await fetch(objectUrl, {
    method: 'DELETE', headers: { Authorization: `Bearer ${other}` },
  }), 403);
  await expectStatus('owner deletes own room image', await fetch(objectUrl, {
    method: 'DELETE', headers: { Authorization: `Bearer ${owner}` },
  }), 204);
  await expectStatus('deleted room image no longer exists', await fetch(objectUrl, {
    headers: { Authorization: `Bearer ${owner}` },
  }), 404);
}

main().catch((error) => {
  console.error(error);
  process.exitCode = 1;
});
