// Exercises the deployed schema against LOCAL emulators only.
const fs = require('node:fs');
const source = fs.readFileSync('test/firestore_rules_smoke_test.js', 'utf8');
const {request, expectStatus, commit, document, serverTime, base, token, updateWrite} =
  new Function(source.slice(0, source.indexOf('async function main()')) +
    '; return {request,expectStatus,commit,document,serverTime,base,token,updateWrite};')();
const enc = v => v === null ? {nullValue:null} : v instanceof Date ? {timestampValue:v.toISOString()} :
  typeof v === 'string' ? {stringValue:v} : typeof v === 'number' ? {integerValue:String(v)} :
  typeof v === 'boolean' ? {booleanValue:v} : Array.isArray(v) ? {arrayValue:{values:v.map(enc)}} :
  {mapValue:{fields:fields(v)}};
const fields = obj => Object.fromEntries(Object.entries(obj).map(([k,v])=>[k,enc(v)]));
const owner={uid:'agency-owner',email:'agency@example.test'}, other={uid:'agency-other',email:'other@example.test'},
  traveler={uid:'agency-traveler',email:'traveler@example.test'}, stranger={uid:'agency-stranger',email:'stranger@example.test'};
const root='businessProfiles/'+owner.uid;
const future = days => new Date(Date.now()+days*86400000);
const write=(path,data,create=false,transforms=[])=>({
  update:document(path,fields(data)),updateMask:{fieldPaths:Object.keys(data)},
  updateTransforms:[...((path.includes('/agencyNotifications/') || path.includes('/serviceReviews/')) ? [] : [serverTime('updatedAt')]),...(create?[serverTime('createdAt')]:[]),...transforms],
});
const save = (label,path,data,as=owner,expected=200,create=false,transforms=[]) =>
  commit(as.uid,as.email,[write(path,data,create,transforms)]).then(r=>expectStatus(label,r,expected));
async function account(identity,role) {
  const user={uid:identity.uid,email:identity.email,role,displayName:'Test',authProviders:['password'],profileStatus:'pending',createdAt:new Date(),updatedAt:new Date()};
  await expectStatus('create '+identity.uid,await request('users/'+identity.uid,{...identity,method:'PATCH',body:{fields:fields(user)}}),200);
  const writes=[];
  if(role==='travelAgency'||role==='carRental') writes.push({update:document('businessProfiles/'+identity.uid,fields({
    ownerUid:identity.uid,businessType:role,ownerName:'Test',ownerEmail:identity.email,ownerPhone:'123',
    ...(role==='carRental'?{fleetSize:1}:{}),businessName:'Agency',email:identity.email,phone:'123',address:'Gilgit',description:'Tours',operatingAreas:[],
    profileStatus:'complete',createdAt:new Date(),updatedAt:new Date(),
  }))});
  writes.push({update:document('users/'+identity.uid,fields({...user,profileStatus:'complete'}))});
  await expectStatus('complete '+identity.uid,await commit(identity.uid,identity.email,writes),200);
}
const pkg={ownerUid:owner.uid,title:'Hunza Trip',destination:'Hunza',description:'Guided tour',
  image:'https://ik.imagekit.io/safarapp2026/main.jpg',images:[],inclusions:['Transport'],
  startAt:future(10),endAt:future(14),price:1000,capacity:3,reservedSeats:0,lastBookingId:null,
  status:'published',agencyName:'Agency',agencyPhone:'123',agencyAddress:'Gilgit'};
const booking = (travelers=2)=>({ownerUid:owner.uid,travelerUid:traveler.uid,packageId:'p1',customer:'Traveler',phone:'123',
  email:traveler.email,travelers,unitPrice:1000,amount:travelers*1000,discountAmount:0,dealId:null,status:'pending',
  seatsHeld:false,source:'online',startAt:pkg.startAt,endAt:pkg.endAt,serviceSnapshot:{name:pkg.title,provider:'Agency',image:pkg.image,location:'Hunza',specifications:['Transport']},
  paymentMethod:'Online',paymentReference:'',paymentStatus:'Pending approval'});
const query = (collection,where,as=traveler)=>fetch(base+':runQuery',{
  method:'POST',headers:{Authorization:'Bearer '+token(as.uid,as.email),'Content-Type':'application/json'},
  body:JSON.stringify({structuredQuery:{from:[{collectionId:collection,allDescendants:true}],where}}),
});
async function main(){
  for(const [who,role] of [[owner,'travelAgency'],[other,'travelAgency'],[traveler,'traveler'],[stranger,'traveler']]) await account(who,role);
  await save('owner creates package',root+'/packages/p1',pkg,owner,200,true);
  await save('different owner cannot edit package',root+'/packages/p1',{title:'Stolen'},other,403);
  await save('traveler cannot create package',root+'/packages/p2',pkg,traveler,403,true);
  await save('five supporting photos denied',root+'/packages/p1',{images:['a','b','c','d','e']},owner,403);
  await expectStatus('published package query',await query('packages',{fieldFilter:{field:{fieldPath:'status'},op:'EQUAL',value:enc('published')}}),200);
  await save('draft package',root+'/packages/draft',{...pkg,status:'draft'},owner,200,true);
  await expectStatus('traveler cannot read draft',await request(root+'/packages/draft',traveler),403);
  await expectStatus('traveler cannot read private business profile',await request(root,traveler),403);
  await save('persist agency settings',root+'/agencySettings/company',{ownerUid:owner.uid,walkInAccount:'123',bookingRequests:true},owner,200);
  await expectStatus('other owner cannot read settings',await request(root+'/agencySettings/company',other),403);
  await save('settings cannot grant role',root+'/agencySettings/company',{role:'admin'},owner,403);
  const deal={ownerUid:owner.uid,title:'Trip Offer',description:'Save',image:pkg.image,images:[],terms:'Terms',
    packageIds:['p1'],discountType:'percent',discountValue:10,minimumTravelers:1,redemptionLimit:1,redemptions:0,
    published:true,ended:false,startAt:future(-1),endAt:future(3)};
  await save('create deal',root+'/agencyDeals/d1',deal,owner,200,true);
  await expectStatus('published agency deals query',await query('agencyDeals',{compositeFilter:{op:'AND',filters:[
    {fieldFilter:{field:{fieldPath:'published'},op:'EQUAL',value:enc(true)}},
    {fieldFilter:{field:{fieldPath:'ended'},op:'EQUAL',value:enc(false)}},
  ]}}),200);
  await save('other owner cannot end deal',root+'/agencyDeals/d1',{ended:true},other,403);
  await save('traveler cannot edit deal',root+'/agencyDeals/d1',{discountValue:99},traveler,403);
  await save('traveler submits request','agencyBookings/b1',booking(),traveler,200,true);
  await save('duplicate request cannot overwrite name','agencyBookings/b1',{customer:'Changed'},traveler,403);
  await save('traveler cannot spoof price','agencyBookings/cheap',{...booking(),unitPrice:1,amount:2},traveler,403,true);
  await save('traveler cannot spoof discount','agencyBookings/free',{...booking(),amount:0,discountAmount:2000},traveler,403,true);
  await save('traveler cannot claim payment','agencyBookings/fakepaid',{...booking(),paidAt:new Date()},traveler,403,true);
  await save('traveler cannot submit for another account','agencyBookings/spoof',{...booking(),travelerUid:stranger.uid},traveler,403,true);
  await expectStatus('agency sees own request',await request('agencyBookings/b1',owner),200);
  await expectStatus('other agency cannot see request',await request('agencyBookings/b1',other),403);
  await expectStatus('other traveler cannot see request',await request('agencyBookings/b1',stranger),403);
  await save('approval without seat hold denied','agencyBookings/b1',{status:'awaitingPayment',seatsHeld:true},owner,403,false,[serverTime('acceptedAt')]);
  await expectStatus('atomic approval reserves seats',await commit(owner.uid,owner.email,[
    write('agencyBookings/b1',{status:'awaitingPayment',seatsHeld:true,paymentStatus:'Awaiting payment'},false,[serverTime('acceptedAt')]),
    write(root+'/packages/p1',{reservedSeats:2,lastBookingId:'b1'}),
  ]),200);
  await save('capacity cannot drop below reservations',root+'/packages/p1',{capacity:1},owner,403);
  await save('cannot archive departure holding seats',root+'/packages/p1',{status:'archived'},owner,403);
  await save('second request exceeding remaining seats denied','agencyBookings/too-many',booking(),traveler,403,true);
  await save('traveler cannot verify payment','agencyBookings/b1',{status:'confirmed',paymentVerifiedBy:traveler.uid},traveler,403,false,[serverTime('paidAt')]);
  await save('owner verifies payment','agencyBookings/b1',{status:'confirmed',paymentStatus:'Payment verified',paymentVerifiedBy:owner.uid},owner,200,false,[serverTime('paidAt')]);
  await save('future departure cannot complete early','agencyBookings/b1',{status:'completed',seatsHeld:false},owner,403);
  await save('cancellation without releasing seats denied','agencyBookings/b1',{status:'cancelled',seatsHeld:false},traveler,403);
  await expectStatus('traveler cancellation releases seats',await commit(traveler.uid,traveler.email,[
    write('agencyBookings/b1',{status:'cancelled',seatsHeld:false}),
    write(root+'/packages/p1',{reservedSeats:0,lastBookingId:'b1'}),
  ]),200);
  await expectStatus('cannot replay cancellation release',await commit(traveler.uid,traveler.email,[
    write(root+'/packages/p1',{reservedSeats:0,lastBookingId:'b1'}),
  ]),403);
  await save('valid deal snapshot accepted','agencyBookings/discounted',{...booking(1),amount:900,discountAmount:100,dealId:'d1'},traveler,200,true);
  await save('tampered deal savings denied','agencyBookings/tampered',{...booking(1),amount:1,discountAmount:999,dealId:'d1'},traveler,403,true);
  await expectStatus('deal approval increments redemption atomically',await commit(owner.uid,owner.email,[
    write('agencyBookings/discounted',{status:'awaitingPayment',seatsHeld:true,paymentStatus:'Awaiting payment'},false,[serverTime('acceptedAt')]),
    write(root+'/packages/p1',{reservedSeats:1,lastBookingId:'discounted'}),
    write(root+'/agencyDeals/d1',{redemptions:1}),
  ]),200);
  await save('exhausted deal denied','agencyBookings/exhausted',{...booking(1),amount:900,discountAmount:100,dealId:'d1'},traveler,403,true);
  await expectStatus('walk-in reserves remaining seats',await commit(owner.uid,owner.email,[
    write('agencyBookings/walkin',{...booking(),travelerUid:null,source:'walkIn',status:'confirmed',seatsHeld:true,
      paymentMethod:'Cash',paymentStatus:'Payment verified',paymentVerifiedBy:owner.uid},true,[serverTime('paidAt')]),
    write(root+'/packages/p1',{reservedSeats:3,lastBookingId:'walkin'}),
  ]),200);
  await expectStatus('overbooking rejected atomically',await commit(owner.uid,owner.email,[
    write('agencyBookings/overbooked',{...booking(1),travelerUid:null,source:'walkIn',status:'confirmed',seatsHeld:true,
      paymentMethod:'Cash',paymentStatus:'Payment verified',paymentVerifiedBy:owner.uid},true,[serverTime('paidAt')]),
    write(root+'/packages/p1',{reservedSeats:4,lastBookingId:'overbooked'}),
  ]),403);
  await save('create booking notification',root+'/agencyNotifications/n1',{ownerUid:owner.uid,title:'Request',message:'New booking',
    bookingId:'b1',packageId:'p1',dealId:null,read:false},owner,200,true);
  await save('persist notification read',root+'/agencyNotifications/n1',{read:true},owner,200);
  await expectStatus('notification privacy',await request(root+'/agencyNotifications/n1',traveler),403);
  await save('cannot rewrite notification',root+'/agencyNotifications/n1',{title:'Spoof'},owner,403);
  // Emulator-only administrator fixtures simulate the departure finishing.
  const adminPatch = async (path, updates) => {
    const mask=Object.keys(updates).map(k=>'updateMask.fieldPaths='+k).join('&');
    const r=await fetch(base+'/'+path+'?'+mask,{method:'PATCH',headers:{Authorization:'Bearer owner','Content-Type':'application/json'},body:JSON.stringify({fields:fields(updates)})});
    if(!r.ok) throw new Error(await r.text());
  };
  await adminPatch('agencyBookings/walkin',{startAt:future(-5),endAt:future(-1)});
  await expectStatus('completed departure releases seats',await commit(owner.uid,owner.email,[
    write('agencyBookings/walkin',{status:'completed',seatsHeld:false}),
    write(root+'/packages/p1',{reservedSeats:1,lastBookingId:'walkin'}),
  ]),200);
  await save('other traveler cannot cancel held booking','agencyBookings/discounted',{status:'cancelled',seatsHeld:false},stranger,403);
  await save('owner cannot forge payment during cancellation','agencyBookings/discounted',{status:'cancelled',seatsHeld:false,paymentVerifiedBy:owner.uid},owner,403,false,[serverTime('paidAt')]);
  await save('invalid settings type denied',root+'/agencySettings/company',{bookingRequests:'yes'},owner,403);
  await save('publish public provider contact','publicProviderProfiles/'+owner.uid,{ownerUid:owner.uid,businessType:'travelAgency',name:'Agency',phone:'123',address:'Gilgit',coverImage:''},owner,200);
  await expectStatus('traveler reads provider contact',await request('publicProviderProfiles/'+owner.uid,traveler),200);
  await save('cannot expose account email','publicProviderProfiles/'+owner.uid,{ownerEmail:owner.email},owner,403);
  await save('cannot spoof another phone','publicProviderProfiles/'+owner.uid,{phone:'999'},owner,403);
  await save('different owner cannot alter contact','publicProviderProfiles/'+owner.uid,{phone:'999'},other,403);
  await adminPatch('agencyBookings/review-trip',{...booking(1),status:'completed',startAt:future(-5),endAt:future(-1)});
  const review={ownerUid:owner.uid,bookingId:'review-trip',bookingKind:'tour',travelerUid:traveler.uid,stars:5,comment:'A wonderful guided trip.',response:'',reported:false,status:'published'};
  await save('completed traveler posts provider review',root+'/serviceReviews/review-trip',review,traveler,200,true);
  await save('duplicate or edited review denied',root+'/serviceReviews/review-trip',{stars:1},traveler,403);
  await save('different traveler cannot review trip',root+'/serviceReviews/foreign',{...review,bookingId:'foreign',travelerUid:stranger.uid},stranger,403,true);
  await save('pending trip review denied',root+'/serviceReviews/discounted',{...review,bookingId:'discounted'},traveler,403,true);
  await expectStatus('traveler reads published reviews',await request(root+'/serviceReviews/review-trip',stranger),200);
  await save('owner responds to review',root+'/serviceReviews/review-trip',{response:'Thank you for joining us.'},owner,200,false,[serverTime('respondedAt')]);
  await save('owner cannot change traveler rating',root+'/serviceReviews/review-trip',{stars:1},owner,403);
  await save('other owner cannot respond',root+'/serviceReviews/review-trip',{response:'Spoofed'},other,403,false,[serverTime('respondedAt')]);
  await expectStatus('unauthenticated review access denied',await request(root+'/serviceReviews/review-trip'),403);
  const rentalReviewOwner={uid:'review-rental-owner',email:'review-rental@example.test'};
  await account(rentalReviewOwner,'carRental');
  await adminPatch('rentalBookings/completed-rental',{ownerUid:rentalReviewOwner.uid,travelerUid:traveler.uid,status:'completed'});
  await save('completed rental traveler posts review','businessProfiles/'+rentalReviewOwner.uid+'/serviceReviews/completed-rental',{...review,ownerUid:rentalReviewOwner.uid,bookingId:'completed-rental',bookingKind:'car'},traveler,200,true);
  await save('rental review cannot be posted against agency',root+'/serviceReviews/completed-rental',{...review,bookingId:'completed-rental',bookingKind:'car'},traveler,403,true);
  await save('end published deal',root+'/agencyDeals/d1',{ended:true},owner,200);
  await expectStatus('ended deal private',await request(root+'/agencyDeals/d1',traveler),403);
  await expectStatus('unauthenticated package access denied',await request(root+'/packages/p1'),403);
  console.log('Agency security and booking lifecycle checks passed.');
}
main().catch(e=>{console.error(e);process.exitCode=1;});
