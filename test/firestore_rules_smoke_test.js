const projectId = 'demo-safar-travel-assistant';
const base = `http://127.0.0.1:8080/v1/projects/${projectId}/databases/(default)/documents`;
const resourceBase = `projects/${projectId}/databases/(default)/documents`;
const stamp = new Date().toISOString();

function token(uid, email) {
  const encode = (value) => Buffer.from(JSON.stringify(value)).toString('base64url');
  const header = encode({ alg: 'none', typ: 'JWT' });
  const claims = encode({
    iss: `https://securetoken.google.com/${projectId}`,
    aud: projectId,
    sub: uid,
    user_id: uid,
    email,
    email_verified: true,
    auth_time: Math.floor(Date.now() / 1000),
    iat: Math.floor(Date.now() / 1000),
    exp: Math.floor(Date.now() / 1000) + 3600,
    firebase: {
      identities: { email: [email] },
      sign_in_provider: 'password',
    },
  });
  return `${header}.${claims}.emulator`;
}

const stringValue = (value) => ({ stringValue: value });
const timestampValue = (value) => ({ timestampValue: value });
const arrayValue = (values) => ({
  arrayValue: { values: values.map(stringValue) },
});
const integerValue = (value) => ({ integerValue: String(value) });
const booleanValue = (value) => ({ booleanValue: value });
const nullValue = () => ({ nullValue: null });
const document = (name, fields) => ({
  name: `${resourceBase}/${name}`,
  fields,
});

async function request(path, { uid, email, method = 'GET', body } = {}) {
  const response = await fetch(`${base}/${path}`, {
    method,
    headers: {
      ...(uid ? { Authorization: `Bearer ${token(uid, email)}` } : {}),
      ...(body ? { 'Content-Type': 'application/json' } : {}),
    },
    ...(body ? { body: JSON.stringify(body) } : {}),
  });
  return response;
}

async function expectStatus(label, response, expected) {
  if (response.status !== expected) {
    throw new Error(`${label}: expected HTTP ${expected}, got ${response.status}: ${await response.text()}`);
  }
  console.log(`PASS ${label}`);
}

async function commit(uid, email, writes) {
  return fetch(`${base}:commit`, {
    method: 'POST',
    headers: {
      Authorization: `Bearer ${token(uid, email)}`,
      'Content-Type': 'application/json',
    },
    body: JSON.stringify({ writes }),
  });
}

function updateWrite(path, fields, fieldPaths, updateTransforms = []) {
  return {
    update: document(path, fields),
    updateMask: { fieldPaths },
    ...(updateTransforms.length ? { updateTransforms } : {}),
  };
}

const serverTime = (fieldPath) => ({
  fieldPath,
  setToServerValue: 'REQUEST_TIME',
});

async function main() {
  const uid = 'rules-smoke-owner';
  const email = `${uid}@example.test`;
  const common = {
    uid: stringValue(uid),
    role: stringValue('guestHouse'),
    email: stringValue(email),
    displayName: stringValue('Rules Smoke Owner'),
    phone: stringValue('+923001112233'),
    authProviders: arrayValue(['password']),
    profileStatus: stringValue('pending'),
    createdAt: timestampValue(stamp),
    updatedAt: timestampValue(stamp),
  };
  await expectStatus(
    'owner creates a pending user profile',
    await request(`users?documentId=${uid}`, {
      uid,
      email,
      method: 'POST',
      body: { fields: common },
    }),
    200,
  );
  await expectStatus(
    'owner reads own profile',
    await request(`users/${uid}`, { uid, email }),
    200,
  );
  await expectStatus(
    'owner can update permitted profile fields',
    await request(`users/${uid}?updateMask.fieldPaths=displayName`, {
      uid,
      email,
      method: 'PATCH',
      body: {
        fields: {
          ...common,
          displayName: stringValue('Updated Smoke Owner'),
        },
      },
    }),
    200,
  );
  await expectStatus(
    'different account cannot read owner profile',
    await request(`users/${uid}`, { uid: `${uid}-other`, email: `other-${email}` }),
    403,
  );
  await expectStatus(
    'owner cannot change assigned role',
    await request(`users/${uid}?updateMask.fieldPaths=role`, {
      uid,
      email,
      method: 'PATCH',
      body: { fields: { ...common, role: stringValue('traveler') } },
    }),
    403,
  );

  const completeCommon = {
    ...common,
    profileStatus: stringValue('complete'),
    updatedAt: timestampValue(new Date(Date.now() + 1000).toISOString()),
  };
  const businessFields = {
    ownerUid: stringValue(uid),
    businessType: stringValue('guestHouse'),
    ownerName: stringValue('Rules Smoke Owner'),
    ownerEmail: stringValue(email),
    ownerPhone: stringValue('+923001112233'),
    businessName: stringValue('Smoke Test Guest House'),
    email: stringValue(email),
    phone: stringValue('+923001112233'),
    address: stringValue('Gilgit, Pakistan'),
    description: stringValue('Rules-only emulator fixture.'),
    operatingAreas: { arrayValue: { values: [] } },
    amenities: stringValue('Wi-Fi'),
    policies: stringValue('No smoking.'),
    profileStatus: stringValue('complete'),
    createdAt: timestampValue(stamp),
    updatedAt: completeCommon.updatedAt,
    coverImageRef: stringValue('https://example.test/cover.jpg'),
  };
  const publicFields = {
    ownerUid: stringValue(uid),
    profileStatus: stringValue('complete'),
    businessName: businessFields.businessName,
    email: businessFields.email,
    phone: businessFields.phone,
    address: businessFields.address,
    description: businessFields.description,
    amenities: businessFields.amenities,
    policies: businessFields.policies,
    coverImageRef: businessFields.coverImageRef,
    createdAt: timestampValue(stamp),
    updatedAt: completeCommon.updatedAt,
  };
  const registrationCommit = await fetch(`${base}:commit`, {
    method: 'POST',
    headers: {
      Authorization: `Bearer ${token(uid, email)}`,
      'Content-Type': 'application/json',
    },
    body: JSON.stringify({
      writes: [
        { update: document(`businessProfiles/${uid}`, businessFields) },
        { update: document(`publicGuestHouses/${uid}`, publicFields) },
        { update: document(`users/${uid}`, completeCommon) },
      ],
    }),
  });
  await expectStatus('business registration atomically completes profile and public listing', registrationCommit, 200);
  const travelerUid = `${uid}-traveler`;
  const travelerEmail = `traveler-${email}`;
  await expectStatus(
    'traveler test account creates its own profile',
    await request(`users?documentId=${travelerUid}`, {
      uid: travelerUid,
      email: travelerEmail,
      method: 'POST',
      body: {
        fields: {
          uid: stringValue(travelerUid),
          role: stringValue('traveler'),
          email: stringValue(travelerEmail),
          displayName: stringValue('Rules Smoke Traveler'),
          authProviders: arrayValue(['password']),
          profileStatus: stringValue('pending'),
          createdAt: timestampValue(stamp),
          updatedAt: timestampValue(stamp),
        },
      },
    }),
    200,
  );
  await expectStatus('traveler completes profile before public Storage access', await request(`users/${travelerUid}?updateMask.fieldPaths=profileStatus&updateMask.fieldPaths=updatedAt`, {
    uid: travelerUid, email: travelerEmail, method: 'PATCH',
    body: { fields: {
      uid: stringValue(travelerUid), role: stringValue('traveler'),
      email: stringValue(travelerEmail), displayName: stringValue('Rules Smoke Traveler'),
      authProviders: arrayValue(['password']), profileStatus: stringValue('complete'),
      createdAt: timestampValue(stamp), updatedAt: timestampValue(new Date(Date.now() + 2000).toISOString()),
    } },
  }), 200);
  await expectStatus(
    'traveler reads published guest-house listing',
    await request(`publicGuestHouses/${uid}`, { uid: travelerUid, email: travelerEmail }),
    200,
  );
  await expectStatus(
    'traveler cannot read private business profile',
    await request(`businessProfiles/${uid}`, { uid: travelerUid, email: travelerEmail }),
    403,
  );

  const roomPath = `businessProfiles/${uid}/rooms/rules-room`;
  const roomFields = {
    ownerUid: stringValue(uid), name: stringValue('Smoke Room'),
    units: integerValue(2), rate: integerValue(5000), adults: integerValue(2),
    children: integerValue(0), beds: stringValue('1 queen'),
    description: stringValue('Rules test room'), amenities: stringValue('Wi-Fi'),
    policies: stringValue('No smoking'), active: booleanValue(true),
    roomNumber: nullValue(), isPooled: booleanValue(true), category: stringValue('standard'),
    photos: { arrayValue: { values: [] } }, advertisementPhoto: stringValue(''),
    createdAt: timestampValue(stamp), updatedAt: timestampValue(stamp),
  };
  await expectStatus('owner creates a room for management-rule fixtures', await request(roomPath, {
    uid, email, method: 'PATCH', body: { fields: roomFields },
  }), 200);
  await expectStatus('traveler cannot alter another owner’s room', await request(`${roomPath}?updateMask.fieldPaths=rate`, {
    uid: travelerUid, email: travelerEmail, method: 'PATCH',
    body: { fields: { rate: integerValue(100) } },
  }), 403);

  const maintenancePath = `businessProfiles/${uid}/maintenance/smoke-maintenance`;
  const maintenanceFields = {
    ownerUid: stringValue(uid), roomId: stringValue('rules-room'), units: integerValue(1),
    reason: stringValue('Inspection'), notes: stringValue('Smoke test'), cost: integerValue(1000),
    startAt: timestampValue(stamp), expectedEndAt: timestampValue(new Date(Date.now() + 86400000).toISOString()),
    completedAt: nullValue(), createdAt: timestampValue(stamp), updatedAt: timestampValue(stamp),
  };
  await expectStatus('owner creates maintenance record', await request(maintenancePath, {
    uid, email, method: 'PATCH', body: { fields: maintenanceFields },
  }), 200);
  await expectStatus('owner reads maintenance record', await request(maintenancePath, { uid, email }), 200);
  await expectStatus('owner updates maintenance notes', await request(`${maintenancePath}?updateMask.fieldPaths=notes&updateMask.fieldPaths=updatedAt`, {
    uid, email, method: 'PATCH', body: { fields: { ...maintenanceFields, notes: stringValue('Updated inspection') } },
  }), 200);
  await expectStatus('another account cannot read owner maintenance', await request(maintenancePath, {
    uid: `${uid}-other`, email: `other-${email}`,
  }), 403);
  await expectStatus('another account cannot edit maintenance', await request(`${maintenancePath}?updateMask.fieldPaths=notes`, {
    uid: `${uid}-other`, email: `other-${email}`, method: 'PATCH',
    body: { fields: { ...maintenanceFields, notes: stringValue('Tampered') } },
  }), 403);
  await expectStatus('maintenance records cannot be deleted by clients', await request(maintenancePath, {
    uid, email, method: 'DELETE',
  }), 403);

  const startAt = new Date(Date.now() - 60000).toISOString();
  const endAt = new Date(Date.now() + 86400000).toISOString();
  const dealPath = `businessProfiles/${uid}/deals/smoke-deal`;
  const dealFields = {
    ownerUid: stringValue(uid), propertyId: stringValue(uid), title: stringValue('Smoke Deal'),
    description: stringValue('Rules test'), image: stringValue('https://example.test/deal.jpg'),
    roomIds: { arrayValue: { values: [stringValue('rules-room')] } }, kind: stringValue('percent'),
    value: integerValue(10), startAt: timestampValue(startAt), endAt: timestampValue(endAt),
    minNights: integerValue(1), minRooms: integerValue(1), limit: nullValue(),
    stayStart: nullValue(), stayEnd: nullValue(), terms: stringValue(''),
    published: booleanValue(true), status: stringValue('active'),
    createdAt: timestampValue(stamp), updatedAt: timestampValue(stamp),
  };
  await expectStatus('owner creates a deal', await request(dealPath, {
    uid, email, method: 'PATCH', body: { fields: dealFields },
  }), 200);
  await expectStatus('traveler reads a current published deal', await request(dealPath, {
    uid: travelerUid, email: travelerEmail,
  }), 200);
  await expectStatus('owner updates a deal', await request(`${dealPath}?updateMask.fieldPaths=title&updateMask.fieldPaths=updatedAt`, {
    uid, email, method: 'PATCH', body: { fields: { ...dealFields, title: stringValue('Updated Smoke Deal') } },
  }), 200);
  await expectStatus('another account cannot edit deal', await request(`${dealPath}?updateMask.fieldPaths=title`, {
    uid: `${uid}-other`, email: `other-${email}`, method: 'PATCH',
    body: { fields: { ...dealFields, title: stringValue('Tampered Deal') } },
  }), 403);
  await expectStatus('deal deletion is denied', await request(dealPath, { uid, email, method: 'DELETE' }), 403);

  const staffPath = `businessProfiles/${uid}/staff/smoke-staff`;
  const staffFields = {
    ownerUid: stringValue(uid), name: stringValue('Smoke Staff'), email: stringValue('staff@example.test'),
    phone: stringValue(''), enabled: booleanValue(false), status: stringValue('invited'),
    permissions: arrayValue(['availability']), createdAt: timestampValue(stamp),
    updatedAt: timestampValue(stamp),
  };
  await expectStatus('owner creates a disabled staff invitation', await request(staffPath, {
    uid, email, method: 'PATCH', body: { fields: staffFields },
  }), 200);
  await expectStatus('owner cannot self-grant staff login access', await request(`${staffPath}?updateMask.fieldPaths=enabled`, {
    uid, email, method: 'PATCH', body: { fields: { ...staffFields, enabled: booleanValue(true) } },
  }), 403);
  await expectStatus('staff account cannot access its invitation as a business owner', await request(staffPath, {
    uid: `${uid}-staff`, email: 'staff@example.test',
  }), 403);
  await expectStatus('another business cannot edit staff invitation', await request(`${staffPath}?updateMask.fieldPaths=status`, {
    uid: `${uid}-other`, email: `other-${email}`, method: 'PATCH',
    body: { fields: { ...staffFields, status: stringValue('revoked') } },
  }), 403);
  await expectStatus('staff invitation deletion is denied', await request(staffPath, {
    uid, email, method: 'DELETE',
  }), 403);

  const bookingId = `smoke-booking-${Date.now()}`;
  const bookingPath = `stayBookings/${bookingId}`;
  const stayStart = new Date(Date.now() + 2 * 86400000);
  const stayEnd = new Date(Date.now() + 4 * 86400000);
  const bookingFields = {
    reference: stringValue(bookingId), travelerUid: stringValue(travelerUid),
    ownerUid: stringValue(uid), roomId: stringValue('rules-room'),
    propertyId: stringValue(uid), roomTypeId: stringValue('rules-room'),
    kind: stringValue('stay'), service: stringValue('Smoke Room'),
    provider: stringValue('Rules Smoke Owner'), location: stringValue('Gilgit'),
    image: stringValue(''), promotionPercent: integerValue(0), policy: stringValue(''),
    startAt: timestampValue(stayStart.toISOString()), endAt: timestampValue(stayEnd.toISOString()),
    originalEndAt: timestampValue(stayEnd.toISOString()), option: stringValue('Smoke Room'),
    traveler: stringValue('Rules Smoke Traveler'), guideName: stringValue(''),
    guestCount: integerValue(1), promotionId: nullValue(), promotionTitle: nullValue(),
    discountSnapshot: nullValue(), specifications: arrayValue([]), requests: stringValue(''),
    inventoryUnits: integerValue(1), rate: integerValue(5000), quantity: integerValue(1),
    unit: stringValue('room-night'), additionalCharges: integerValue(0),
    unitPrice: integerValue(5000), discount: integerValue(0),
    additionalBookingCharges: integerValue(0), status: stringValue('pending'),
    requestedAt: timestampValue(stamp), acceptedAt: nullValue(), rejectedAt: nullValue(),
    cancelledAt: nullValue(), rejectionReason: nullValue(), acceptedBy: nullValue(),
    rejectedBy: nullValue(), paymentDeadline: nullValue(), paidAt: nullValue(),
    paymentVerifiedBy: nullValue(), expiredAt: nullValue(), checkedInAt: nullValue(),
    checkedOutAt: nullValue(), checkedInBy: nullValue(), checkedOutBy: nullValue(),
    checkoutCharges: integerValue(0), source: stringValue('online'),
    walkInPayment: nullValue(), guestPhone: nullValue(), paymentReference: nullValue(),
    assignedRoomNumbers: arrayValue([]), extensions: { arrayValue: { values: [] } },
    createdAt: timestampValue(stamp), updatedAt: timestampValue(stamp),
  };
  await expectStatus('traveler creates a stay booking request', await request(bookingPath, {
    uid: travelerUid, email: travelerEmail, method: 'PATCH', body: { fields: bookingFields },
  }), 200);
  await expectStatus('traveler reads own booking', await request(bookingPath, {
    uid: travelerUid, email: travelerEmail,
  }), 200);
  await expectStatus('unrelated account cannot read booking', await request(bookingPath, {
    uid: `${uid}-other`, email: `other-${email}`,
  }), 403);
  await expectStatus('traveler cannot self-confirm a pending booking', await request(`${bookingPath}?updateMask.fieldPaths=status`, {
    uid: travelerUid, email: travelerEmail, method: 'PATCH',
    body: { fields: { status: stringValue('confirmed') } },
  }), 403);

  const accept = await commit(uid, email, [updateWrite(
    bookingPath,
    {
      status: stringValue('awaitingPayment'), acceptedBy: stringValue(uid),
      paymentDeadline: timestampValue(new Date(Date.now() + 30 * 60000).toISOString()),
    },
    ['status', 'acceptedBy', 'paymentDeadline', 'acceptedAt', 'updatedAt'],
    [serverTime('acceptedAt'), serverTime('updatedAt')],
  )]);
  await expectStatus('owner accepts booking and holds payment window', accept, 200);
  await expectStatus('owner manually verifies external payment', await commit(uid, email, [updateWrite(
    bookingPath,
    { status: stringValue('confirmed'), paymentVerifiedBy: stringValue(uid) },
    ['status', 'paymentVerifiedBy', 'paidAt', 'updatedAt'],
    [serverTime('paidAt'), serverTime('updatedAt')],
  )]), 200);
  await expectStatus('owner checks guest in', await commit(uid, email, [updateWrite(
    bookingPath,
    { status: stringValue('ongoing'), checkedInBy: stringValue(uid) },
    ['status', 'checkedInBy', 'checkedInAt', 'updatedAt'],
    [serverTime('checkedInAt'), serverTime('updatedAt')],
  )]), 200);
  await expectStatus('owner completes stay', await commit(uid, email, [updateWrite(
    bookingPath,
    { status: stringValue('completed'), checkedOutBy: stringValue(uid), checkoutCharges: integerValue(0) },
    ['status', 'checkedOutBy', 'checkedOutAt', 'checkoutCharges', 'updatedAt'],
    [serverTime('checkedOutAt'), serverTime('updatedAt')],
  )]), 200);

  const reviewPath = `businessProfiles/${uid}/reviews/${bookingId}`;
  const reviewFields = {
    ownerUid: stringValue(uid), bookingId: stringValue(bookingId),
    travelerUid: stringValue(travelerUid), stars: integerValue(5),
    comment: stringValue('Excellent stay'), response: stringValue(''),
    reported: booleanValue(false), status: stringValue('published'),
  };
  await expectStatus('review author can check for an existing review before submitting', await request(reviewPath, {
    uid: travelerUid, email: travelerEmail,
  }), 404);
  await expectStatus('traveler submits review for completed stay', await commit(travelerUid, travelerEmail, [{
    update: document(reviewPath, reviewFields), currentDocument: { exists: false },
    updateTransforms: [serverTime('createdAt')],
  }]), 200);
  await expectStatus('traveler cannot overwrite original review rating', await request(`${reviewPath}?updateMask.fieldPaths=stars`, {
    uid: travelerUid, email: travelerEmail, method: 'PATCH',
    body: { fields: { ...reviewFields, stars: integerValue(1) } },
  }), 403);
  await expectStatus('owner responds without changing traveler review', await commit(uid, email, [updateWrite(
    reviewPath,
    { response: stringValue('Thank you for your feedback.') },
    ['response', 'respondedAt'], [serverTime('respondedAt')],
  )]), 200);
  await expectStatus('owner cannot edit original review comment or rating', await request(`${reviewPath}?updateMask.fieldPaths=stars`, {
    uid, email, method: 'PATCH', body: { fields: { ...reviewFields, stars: integerValue(1) } },
  }), 403);
  await expectStatus('owner can flag review while it remains publicly readable', await commit(uid, email, [updateWrite(
    reviewPath,
    { reported: booleanValue(true), status: stringValue('reported') },
    ['reported', 'status', 'reportedAt'], [serverTime('reportedAt')],
  )]), 200);
  await expectStatus('owner cannot hide a review to suppress its rating', await request(`${reviewPath}?updateMask.fieldPaths=status`, {
    uid, email, method: 'PATCH',
    body: { fields: { status: stringValue('hidden') } },
  }), 403);
  await expectStatus('traveler reads reported review', await request(reviewPath, {
    uid: travelerUid, email: travelerEmail,
  }), 200);

  const notificationPath = `businessProfiles/${uid}/notifications/smoke-notification`;
  const notificationFields = {
    ownerUid: stringValue(uid), title: stringValue('Smoke notification'),
    detail: stringValue('Booking event'), topic: stringValue('bookings'),
    bookingId: stringValue(bookingId), read: booleanValue(false),
  };
  await expectStatus('owner creates persistent notification', await commit(uid, email, [{
    update: document(notificationPath, notificationFields), currentDocument: { exists: false },
    updateTransforms: [serverTime('createdAt')],
  }]), 200);
  await expectStatus('owner reads own notification', await request(notificationPath, { uid, email }), 200);
  await expectStatus('unrelated account cannot read notification', await request(notificationPath, {
    uid: `${uid}-other`, email: `other-${email}`,
  }), 403);
  await expectStatus('owner marks notification read', await commit(uid, email, [updateWrite(
    notificationPath,
    { read: booleanValue(true) }, ['read', 'readAt'], [serverTime('readAt')],
  )]), 200);
  await expectStatus('notification content is immutable after creation', await request(`${notificationPath}?updateMask.fieldPaths=detail`, {
    uid, email, method: 'PATCH',
    body: { fields: { ...notificationFields, detail: stringValue('Tampered') } },
  }), 403);
}

main().catch((error) => {
  console.error(error);
  process.exitCode = 1;
});
