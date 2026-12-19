const fs = require('node:fs');
const helpers = fs.readFileSync('test/firestore_rules_smoke_test.js', 'utf8').split('async function main()')[0];
const run = new Function('fetch', helpers + '\nreturn { request, expectStatus, commit, document, stamp, serverTime, token, base };');
const { request, expectStatus, commit, document, stamp, serverTime, token, base } = run(fetch);
const encode = value => {
  if (typeof value === 'string') return { stringValue: value };
  if (typeof value === 'boolean') return { booleanValue: value };
  if (typeof value === 'number') return { integerValue: String(value) };
  if (value === null) return { nullValue: null };
  return { arrayValue: { values: value.map(encode) } };
};
const fields = object => Object.fromEntries(Object.entries(object).map(([key,value]) => [key, encode(value)]));
const times = {createdAt:{timestampValue:stamp}, updatedAt:{timestampValue:stamp}};
async function main() {
  const uid = 'rental-owner', email = 'rental@example.test', auth = {uid,email};
  const root = 'businessProfiles/' + uid;
  const user = {...fields({uid,email,role:'carRental',displayName:'Owner',authProviders:['password'],profileStatus:'pending'}),...times};
  const business = {...fields({ownerUid:uid,businessType:'carRental',ownerName:'Owner',ownerEmail:email,ownerPhone:'123',businessName:'Rental',email,phone:'123',address:'Gilgit',description:'Rental',operatingAreas:[],fleetSize:1,profileStatus:'complete'}),...times};
  await expectStatus('pending rental user',await request('users/'+uid,{...auth,method:'PATCH',body:{fields:user}}),200);
  await expectStatus('complete rental business',await commit(uid,email,[
    {update:document(root,business)},
    {update:document('users/'+uid,{...user,profileStatus:encode('complete')})},
  ]),200);
  const vehicle = {...fields({ownerUid:uid,name:'Corolla',make:'Toyota',model:'Corolla',year:2024,registration:'ABC',category:'Sedan',image:'https://ik.imagekit.io/safarapp2026/main.jpg',dailyRate:5000,seats:5,transmission:'Automatic',fuel:'Petrol',status:'available',deposit:0,ac:true,driverAvailable:true,mileage:'12',features:['AC'],photos:['https://ik.imagekit.io/safarapp2026/detail.jpg'],lastServiceOdometer:0,odometer:0}),...times};
  const put = (path, data, identity=auth) => request(path,{...identity,method:'PATCH',body:{fields:data}});
  await expectStatus('owner reads missing vehicle before upload',await request(root+'/vehicles/v1',auth),404);
  await expectStatus('owner saves image URLs',await put(root+'/vehicles/v1',vehicle),200);
  const traveler = {uid:'catalog-traveler',email:'catalog@example.test'};
  const travelerUser = {...user,uid:encode(traveler.uid),email:encode(traveler.email),role:encode('traveler')};
  await expectStatus('create catalog traveler',await request('users/'+traveler.uid,{...traveler,method:'PATCH',body:{fields:travelerUser}}),200);
  await expectStatus('complete catalog traveler',await request('users/'+traveler.uid,{...traveler,method:'PATCH',body:{fields:{...travelerUser,profileStatus:encode('complete')}}}),200);
  await expectStatus('traveler queries available vehicle catalog',await fetch(base+':runQuery',{
    method:'POST',headers:{Authorization:'Bearer '+token(traveler.uid,traveler.email),'Content-Type':'application/json'},body:JSON.stringify({structuredQuery:{
      from:[{collectionId:'vehicles',allDescendants:true}],
      where:{fieldFilter:{field:{fieldPath:'status'},op:'EQUAL',value:encode('available')}},
    }}),
  }),200);
  await expectStatus('owner reserves vehicle', await put(root+'/vehicles/v1',{...vehicle,status:encode('reserved')}),200);
  const listedQuery = await fetch(base+':runQuery', {
    method:'POST',
    headers:{Authorization:'Bearer '+token(traveler.uid,traveler.email),'Content-Type':'application/json'},
    body:JSON.stringify({structuredQuery:{
      from:[{collectionId:'vehicles',allDescendants:true}],
      where:{fieldFilter:{field:{fieldPath:'status'},op:'IN',value:encode(['available','reserved','rented'])}},
    }}),
  });
  await expectStatus('traveler cannot query reserved or rented vehicles', listedQuery, 403);
  for (const status of ['reserved', 'rented', 'maintenance']) {
    await expectStatus('owner sets '+status, await put(root+'/vehicles/v1',{...vehicle,status:encode(status)}),200);
    await expectStatus('traveler cannot read '+status+' vehicle', await request(root+'/vehicles/v1',traveler),403);
    const catalog = await fetch(base+':runQuery',{
      method:'POST',
      headers:{Authorization:'Bearer '+token(traveler.uid,traveler.email),'Content-Type':'application/json'},
      body:JSON.stringify({structuredQuery:{
        from:[{collectionId:'vehicles',allDescendants:true}],
        where:{fieldFilter:{field:{fieldPath:'status'},op:'EQUAL',value:encode('available')}},
      }}),
    });
    if(catalog.status !== 200 || (await catalog.json()).some(row=>row.document)) {
      throw new Error(status+' vehicle leaked into available catalog');
    }
    console.log('PASS '+status+' vehicle excluded from catalog');
  }
  await expectStatus('owner edits vehicle',await put(root+'/vehicles/v1',{...vehicle,name:encode('Edited')}),200);
  await expectStatus('owner saves vehicle description',await put(root+'/vehicles/v1',{...vehicle,description:encode('Comfortable car with air conditioning.')}),200);
  await expectStatus('invalid description denied',await put(root+'/vehicles/v1',{...vehicle,description:encode(123)}),403);
  await expectStatus('five supporting images denied',await put(root+'/vehicles/v1',{...vehicle,photos:encode(['1','2','3','4','5'])}),403);
  const stranger={uid:'stranger',email:'stranger@example.test'};
  await expectStatus('other owner cannot write vehicle',await put(root+'/vehicles/v1',vehicle,stranger),403);
  const records = {
    maintenance:{vehicleId:'v1',title:'Service',odometer:0,estimatedCost:100,status:'Scheduled',notes:''},
    campaigns:{title:'Deal',description:'Offer',discount:10,image:'https://example.test/a.jpg',active:true,vehicleTypes:[]},
    notifications:{title:'Saved',body:'Vehicle saved',iconCodePoint:1,read:false},
    inspections:{bookingId:'b1',type:'handover',odometer:0,fuelPercent:80,exterior:'Good',interior:'Good',damage:'None',accessories:[],notes:''},
  };
  for (const [collection,record] of Object.entries(records)) {
    const data={...fields({ownerUid:uid,...record}),...times};
    if(collection==='maintenance') data.date={timestampValue:stamp};
    if(collection==='campaigns') {
      data.startAt={timestampValue:stamp};
      data.endAt={timestampValue:new Date(Date.now()+86400000).toISOString()};
    }
    const path=root+'/'+collection+'/fixture';
    await expectStatus('create rental '+collection,await put(path,data),200);
    await expectStatus('owner reads '+collection,await request(path,auth),200);
    await expectStatus('stranger denied '+collection,await request(path,stranger),403);
  }
  const catalogQuery = (collection, where) => fetch(base+':runQuery',{
    method:'POST',
    headers:{Authorization:'Bearer '+token(traveler.uid,traveler.email),'Content-Type':'application/json'},
    body:JSON.stringify({structuredQuery:{from:[{collectionId:collection,allDescendants:true}],where}}),
  });
  const campaignFilter={fieldFilter:{field:{fieldPath:'active'},op:'EQUAL',value:encode(true)}};
  await expectStatus('traveler loads active rental campaigns',await catalogQuery('campaigns',campaignFilter),200);
  await put(root+'/campaigns/fixture',{...fields({ownerUid:uid,...records.campaigns,active:false}),...times,startAt:{timestampValue:stamp},endAt:{timestampValue:new Date(Date.now()+86400000).toISOString()}});
  await expectStatus('traveler cannot read inactive campaign',await request(root+'/campaigns/fixture',traveler),403);
  const guest = {uid:'offer-guest-owner',email:'offer-guest@example.test'};
  await expectStatus('create guest offer owner',await request('users/'+guest.uid,{...guest,method:'PATCH',body:{fields:{...user,uid:encode(guest.uid),email:encode(guest.email),role:encode('guestHouse')}}}),200);
  await expectStatus('complete guest offer owner',await commit(guest.uid,guest.email,[
    {update:document('businessProfiles/'+guest.uid,{...business,ownerUid:encode(guest.uid),businessType:encode('guestHouse')})},
    {update:document('users/'+guest.uid,{...user,uid:encode(guest.uid),email:encode(guest.email),role:encode('guestHouse'),profileStatus:encode('complete')})},
  ]),200);
  const dealPath='businessProfiles/'+guest.uid+'/deals/offer';
  const deal={...fields({ownerUid:guest.uid,propertyId:guest.uid,title:'Guest offer',description:'Discount',image:'https://example.test/deal.jpg',roomIds:[],kind:'percent',value:10,minNights:1,minRooms:1,limit:null,stayStart:null,stayEnd:null,terms:'',published:true,status:'active'}),...times,startAt:{timestampValue:stamp},endAt:{timestampValue:new Date(Date.now()+86400000).toISOString()}};
  await expectStatus('owner publishes guest deal',await put(dealPath,deal,guest),200);
  const dealFilter={compositeFilter:{op:'AND',filters:[
    {fieldFilter:{field:{fieldPath:'published'},op:'EQUAL',value:encode(true)}},
    {fieldFilter:{field:{fieldPath:'status'},op:'EQUAL',value:encode('active')}},
  ]}};
  await expectStatus('traveler loads published guest deals',await catalogQuery('deals',dealFilter),200);
  await expectStatus('owner saves draft guest deal',await put(dealPath,{...deal,published:encode(false),status:encode('draft')},guest),200);
  await expectStatus('traveler cannot read draft deal',await request(dealPath,traveler),403);
  await expectStatus('rental company settings',await commit(uid,email,[{
    update:document(root+'/settings/company',fields({ownerUid:uid,workingHours:'9-5'})),
    updateTransforms:[serverTime('updatedAt')],
  }]),200);
  const booking={...fields({bookingId:'b1',ownerUid:uid,customer:'Guest',phone:'123',email:'guest@example.test',vehicleId:'v1',pickup:'Gilgit',dropoff:'Gilgit',status:'confirmed',paymentStatus:'Advance received',paymentMethod:'Cash',paymentReference:'',source:'walkIn',withDriver:false,startOdometer:null,endOdometer:null,handoverNotes:'',returnNotes:'',extraCharges:0}),...times,startAt:{timestampValue:stamp},endAt:{timestampValue:new Date(Date.now()+86400000).toISOString()}};
  await expectStatus('walk-in booking persisted',await put('rentalBookings/b1',booking),200);
  await expectStatus('handover transition',await put('rentalBookings/b1',{...booking,status:encode('active')}),200);
  await expectStatus('return transition',await put('rentalBookings/b1',{...booking,status:encode('completed')}),200);
  await expectStatus('completed booking cannot reopen',await put('rentalBookings/b1',booking),403);
  await expectStatus('available vehicle for online request',await put(root+'/vehicles/v1',vehicle),200);
  const online = {
    ...booking,
    bookingId:encode('online1'),travelerUid:encode(traveler.uid),
    source:encode('online'),status:encode('pending'),
    dailyRate:encode(5000),days:encode(1),paymentStatus:encode('Pending approval'),
    startAt:{timestampValue:new Date(Date.now()+86400000).toISOString()},
    endAt:{timestampValue:new Date(Date.now()+172800000).toISOString()},
    serviceSnapshot:{mapValue:{fields:fields({name:'Corolla',image:'https://ik.imagekit.io/safarapp2026/main.jpg',provider:'Rental',location:'Gilgit',specifications:[],requests:'',guideName:'',option:'Self-drive'})}},
  };
  await expectStatus('traveler can check unused rental reference',await request('rentalBookings/online1',traveler),404);
  await expectStatus('traveler sends vehicle request',await put('rentalBookings/online1',online,traveler),200);
  await expectStatus('rental owner receives online request',await request('rentalBookings/online1',auth),200);
  await expectStatus('traveler cannot self-approve vehicle request',await put('rentalBookings/online1',{...online,status:encode('confirmed')},traveler),403);
  await expectStatus('request price tampering denied',await put('rentalBookings/badprice',{...online,bookingId:encode('badprice'),dailyRate:encode(1)},traveler),403);
  await expectStatus('owner cannot approve without reserving vehicle',await commit(uid,email,[{
    update:document('rentalBookings/online1',{...online,status:encode('awaitingPayment'),paymentStatus:encode('Awaiting payment')}),
    updateTransforms:[serverTime('acceptedAt')],
  }]),403);
  await expectStatus('owner approval atomically reserves vehicle',await commit(uid,email,[
    {update:document('rentalBookings/online1',{...online,status:encode('awaitingPayment'),paymentStatus:encode('Awaiting payment')}),updateTransforms:[serverTime('acceptedAt')]},
    {update:document(root+'/vehicles/v1',{...vehicle,status:encode('reserved'),currentBookingId:encode('online1')})},
  ]),200);
  await expectStatus('traveler sees approval',await request('rentalBookings/online1',traveler),200);
  await expectStatus('second booking cannot reserve occupied vehicle',await put('rentalBookings/online2',{...online,bookingId:encode('online2')},traveler),403);
  await expectStatus('traveler cannot confirm own payment',await commit(traveler.uid,traveler.email,[{
    update:document('rentalBookings/online1',{status:encode('confirmed'),paymentVerifiedBy:encode(traveler.uid)}),
    updateMask:{fieldPaths:['status','paymentVerifiedBy']},updateTransforms:[serverTime('paidAt')],
  }]),403);
  await expectStatus('traveler can cancel approved request and release vehicle',await commit(traveler.uid,traveler.email,[
    {update:document('rentalBookings/online1',{status:encode('cancelled')}),updateMask:{fieldPaths:['status']},updateTransforms:[serverTime('updatedAt')]},
    {update:document(root+'/vehicles/v1',{status:encode('available'),currentBookingId:encode(null)}),updateMask:{fieldPaths:['status','currentBookingId']},updateTransforms:[serverTime('updatedAt')]},
  ]),200);
  await expectStatus('traveler cannot reserve a vehicle directly',await put(root+'/vehicles/v1',{...vehicle,status:encode('reserved')},traveler),403);
  const paymentBooking = {...online,bookingId:encode('payment-booking')};
  await expectStatus('new online request after vehicle release',await put('rentalBookings/payment-booking',paymentBooking,traveler),200);
  await expectStatus('approve request before payment verification',await commit(uid,email,[
    {update:document('rentalBookings/payment-booking',{...paymentBooking,status:encode('awaitingPayment'),paymentStatus:encode('Awaiting payment')}),updateTransforms:[serverTime('acceptedAt')]},
    {update:document(root+'/vehicles/v1',{...vehicle,status:encode('reserved'),currentBookingId:encode('payment-booking')})},
  ]),200);
  await expectStatus('rental owner verifies received payment',await commit(uid,email,[{
    update:document('rentalBookings/payment-booking',{status:encode('confirmed'),paymentStatus:encode('Paid'),paymentVerifiedBy:encode(uid)}),
    updateMask:{fieldPaths:['status','paymentStatus','paymentVerifiedBy']},
    updateTransforms:[serverTime('paidAt'),serverTime('updatedAt')],
  }]),200);
  await expectStatus('unrelated traveler cannot read request',await request('rentalBookings/payment-booking',{uid:'unrelated',email:'unrelated@example.test'}),403);
}
main().catch(error=>{console.error(error);process.exitCode=1;});
