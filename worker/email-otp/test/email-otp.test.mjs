import assert from 'node:assert/strict';
import {readFileSync} from 'node:fs';
import {DatabaseSync} from 'node:sqlite';
import {test} from 'node:test';
import {emailOtp} from '../src/challenges.mjs';
import {handleEmailOtp} from '../src/index.mjs';

function setup() {
  const db = new DatabaseSync(':memory:');
  db.exec(readFileSync(new URL('../migrations/0001_email_challenges.sql',import.meta.url),'utf8').replace(/^\uFEFF/,''));
  const env={OTP_ENABLED:'true',FIREBASE_PROJECT_ID:'test-safar-project',OTP_HMAC_SECRET:'local-test-secret-which-is-not-a-production-secret',
    OTP_MAIL_PROVIDER:'resend',RESEND_API_KEY:'test-only-sender-key',OTP_FROM_EMAIL:'sender@example.test',
    FIREBASE_SERVICE_ACCOUNT_JSON:JSON.stringify({project_id:'test-safar-project',client_email:'email-verifier@test-safar-project.iam.gserviceaccount.com',private_key:'-----BEGIN PRIVATE KEY-----\nfixture\n-----END PRIVATE KEY-----'}),
    ALLOWED_ORIGINS:'https://safar.example.test',
    OTP_DB:{prepare(sql){return {bind:(...args)=>({first:async()=>db.prepare(sql).get(...args),run:async()=>db.prepare(sql).run(...args)})};}},
  };
  let now=1_800_000_000;
  const accounts=new Map(),sent=[],marked=[];
  const account=uid=>{if(!accounts.has(uid))accounts.set(uid,{localId:uid,email:`${uid}@example.test`,emailVerified:false});return accounts.get(uid);};
  const dependencies={now:()=>now,code:()=> '012345',lookup:async(_,uid)=>account(uid),
    send:async(_,email,code,challengeId)=>{sent.push({email,code,challengeId});},
    mark:async(_,uid,email)=>{marked.push({uid,email});assert.equal(account(uid).email,email);account(uid).emailVerified=true;},
  };
  const request=new Request('https://worker.example.test/v1/email/otp/request',{headers:{'CF-Connecting-IP':'192.0.2.1'}});
  const call=(action,body,uid='alice')=>emailOtp(action,body,env,{uid,authTime:now,token:'not-used-by-unit-dependencies'},request,dependencies);
  return {db,env,dependencies,call,sent,marked,account,advance:(seconds)=>{now+=seconds;}};
}
const rejectsCode=code=>error=>error.code===code;

test('OTP targets only the authenticated account and never returned or stored in plaintext',async()=>{
 const t=setup(),r=await t.call('request',{resend:false});
 assert.equal(t.sent.length,1);assert.equal(t.sent[0].email,'alice@example.test');assert.equal(t.sent[0].code,'012345');
 assert.equal(r.expiresIn,300);assert.equal(r.retryAfter,60);assert.equal(r.code,undefined);
 const row=t.db.prepare('SELECT * FROM email_challenges').get();
 assert.match(row.code_digest,/^[a-f0-9]{64}$/);assert.notEqual(row.code_digest,'012345');
 assert.equal(row.email,undefined);assert.equal(row.status,'sent');
 await t.call('verify',{challengeId:r.challengeId,code:'012345'});
 assert.deepEqual(t.marked,[{uid:'alice',email:'alice@example.test'}]);
 assert.equal(t.db.prepare('SELECT code_digest FROM email_challenges').get().code_digest,null);
});

test('Resuming does not resend; resend cooldown and replaced codes are enforced',async()=>{
 const t=setup(),first=await t.call('request',{resend:false});
 const resumed=await t.call('request',{resend:false});assert.equal(resumed.challengeId,first.challengeId);assert.equal(t.sent.length,1);
 await assert.rejects(t.call('request',{resend:true}),rejectsCode('otp_resend_wait'));
 t.advance(61);t.dependencies.code=()=> '654321';
 const second=await t.call('request',{resend:true});assert.notEqual(second.challengeId,first.challengeId);
 await assert.rejects(t.call('verify',{challengeId:first.challengeId,code:'012345'}),rejectsCode('otp_invalid_or_expired'));
 await assert.rejects(t.call('verify',{challengeId:second.challengeId,code:'012345'}),rejectsCode('otp_invalid_or_expired'));
 assert.deepEqual(await t.call('verify',{challengeId:second.challengeId,code:'654321'}),{verified:true});
});

test('Expired code and another UID cannot verify an account',async()=>{
 const t=setup(),r=await t.call('request',{resend:false});
 await assert.rejects(t.call('verify',{challengeId:r.challengeId,code:'012345'},'bob'),rejectsCode('otp_invalid_or_expired'));
 t.advance(301);
 await assert.rejects(t.call('verify',{challengeId:r.challengeId,code:'012345'}),rejectsCode('otp_invalid_or_expired'));
 assert.equal(t.marked.length,0);
});

test('Parallel invalid attempts cannot bypass the five-attempt cap',async()=>{
 const t=setup(),r=await t.call('request',{resend:false});
 const results=await Promise.allSettled(Array.from({length:20},()=>t.call('verify',{challengeId:r.challengeId,code:'999999'})));
 assert.equal(results.every(x=>x.status==='rejected'),true);
 assert.equal(t.db.prepare('SELECT attempts FROM email_challenges').get().attempts,5);
 await assert.rejects(t.call('verify',{challengeId:r.challengeId,code:'012345'}),rejectsCode('otp_invalid_or_expired'));
 assert.equal(t.marked.length,0);
});

test('A changed email, disabled account or stale sign-in cannot reuse a challenge',async()=>{
 const t=setup(),r=await t.call('request',{resend:false});
 t.account('alice').email='different@example.test';
 await assert.rejects(t.call('verify',{challengeId:r.challengeId,code:'012345'}),rejectsCode('otp_invalid_or_expired'));
 t.account('alice').disabled=true;
 await assert.rejects(t.call('request',{resend:false}),rejectsCode('otp_session_expired'));
 t.account('alice').disabled=false;
 await assert.rejects(emailOtp('request',{resend:false},t.env,{uid:'alice',authTime:1},new Request('https://test.example'),t.dependencies),rejectsCode('otp_recent_login_required'));
 assert.equal(t.marked.length,0);
});

test('Failed delivery does not produce a usable or reported-sent code',async()=>{
 const t=setup();t.dependencies.send=async()=>{throw Error('transport failure');};
 await assert.rejects(t.call('request',{resend:false}),rejectsCode('otp_delivery_failed'));
 const row=t.db.prepare('SELECT * FROM email_challenges').get();assert.equal(row.status,'failed');assert.equal(row.code_digest,null);assert.equal(t.marked.length,0);
});

test('Failed Firebase update permits retry; a verified account recovers idempotently',async()=>{
 const t=setup(),r=await t.call('request',{resend:false}),mark=t.dependencies.mark;
 t.dependencies.mark=async()=>{throw Error('admin API unavailable');};
 await assert.rejects(t.call('verify',{challengeId:r.challengeId,code:'012345'}),rejectsCode('otp_verification_unavailable'));
 assert.equal(t.db.prepare('SELECT status FROM email_challenges').get().status,'sent');
 t.dependencies.mark=mark;await t.call('verify',{challengeId:r.challengeId,code:'012345'});
 assert.deepEqual(await t.call('verify',{challengeId:r.challengeId,code:'012345'}),{verified:true});
 assert.equal(t.marked.length,1);
});

test('Per-user send limits and missing configuration fail closed',async()=>{
 const t=setup();
 for(let i=0;i<5;i++){await t.call('request',{resend:true});t.advance(61);}
 await assert.rejects(t.call('request',{resend:true}),rejectsCode('otp_rate_limited'));
 const clean=setup();delete clean.env.OTP_HMAC_SECRET;
 await assert.rejects(clean.call('request',{resend:false}),rejectsCode('otp_not_configured'));
 assert.equal(clean.sent.length,0);
});

test('Wrong code formats are rejected before private account lookup',async()=>{
 const t=setup();let lookups=0;t.dependencies.lookup=async()=>{lookups++;throw Error('should not run');};
 for(const code of ['12345','1234567','abcdef'])await assert.rejects(t.call('verify',{challengeId:crypto.randomUUID(),code}),rejectsCode('otp_invalid_request'));
 assert.equal(lookups,0);
});

test('HTTP routes require authentication and exact CORS/method handling',async()=>{
 const t=setup(),url='https://worker.example.test/v1/email/otp/request';
 const send=({method='POST',origin='https://safar.example.test',headers={},body}={})=>handleEmailOtp(new Request(url,{method,headers:{Origin:origin,...headers},body}),t.env);
 const missing=await send({headers:{'Content-Type':'application/json'},body:'{"resend":false}'});assert.equal(missing.status,401);
 assert.equal((await send({origin:'https://attacker.example'})).status,403);
 assert.equal((await send({method:'GET'})).status,405);
 const options=await send({method:'OPTIONS',headers:{'Access-Control-Request-Method':'POST','Access-Control-Request-Headers':'authorization,content-type'}});
 assert.equal(options.status,204);assert.equal(options.headers.get('Access-Control-Allow-Origin'),'https://safar.example.test');
});
