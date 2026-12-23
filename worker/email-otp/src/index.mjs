import {ApiError,verifyFirebaseUser} from '../../src/firebase.mjs';
import {checkOtpConfiguration,emailOtp} from './challenges.mjs';

async function bodyFor(request, fields) {
  if (request.headers.get('Content-Type')?.split(';')[0].trim().toLowerCase() !== 'application/json') throw new ApiError(415,'json_required');
  const reader=request.body?.getReader();if(!reader)throw new ApiError(400,'otp_invalid_request');
  let size=0,body='';const decoder=new TextDecoder('utf-8',{fatal:true});
  try {
    for(;;){const {done,value}=await reader.read();if(done)break;size+=value.length;if(size>1024){await reader.cancel();throw new ApiError(413,'request_too_large');}body+=decoder.decode(value,{stream:true});}
    const parsed=JSON.parse(body+decoder.decode());
    if(!parsed||Array.isArray(parsed)||typeof parsed!=='object'||Object.keys(parsed).length!==fields.length||!fields.every(f=>Object.hasOwn(parsed,f)))throw new ApiError(400,'otp_invalid_request');
    return parsed;
  }catch(e){if(e instanceof ApiError)throw e;throw new ApiError(400,'otp_invalid_request');}
}

export async function handleEmailOtp(request,env) {
  const origin=request.headers.get('Origin');
  const allowed=Boolean(origin&&(env.ALLOWED_ORIGINS??'').split(',').map(x=>x.trim()).includes(origin));
  const headers=new Headers({'Content-Type':'application/json','Cache-Control':'no-store','X-Content-Type-Options':'nosniff',Vary:'Origin'});
  if(allowed)headers.set('Access-Control-Allow-Origin',origin);
  const json=(value,status=200)=>new Response(JSON.stringify(value),{status,headers});
  try{
    const url=new URL(request.url),path=url.pathname;
    if(origin&&!allowed)throw new ApiError(403,'origin_not_allowed');
    if(path==='/health'&&request.method==='GET'){
      try{checkOtpConfiguration(env);return json({service:'safar-email-otp',configured:true});}
      catch{return json({service:'safar-email-otp',configured:false},503);}
    }
    const action=path==='/v1/email/otp/request'?'request':path==='/v1/email/otp/verify'?'verify':null;
    if(!action||url.search)throw new ApiError(404,'route_not_found');
    if(request.method==='OPTIONS'){
      if(!allowed||request.headers.get('Access-Control-Request-Method')!=='POST'||
        (request.headers.get('Access-Control-Request-Headers')??'').split(',').some(h=>!['','authorization','content-type'].includes(h.trim().toLowerCase())))throw new ApiError(403,'origin_not_allowed');
      headers.set('Access-Control-Allow-Methods','POST, OPTIONS');headers.set('Access-Control-Allow-Headers','Authorization, Content-Type');headers.set('Access-Control-Max-Age','600');
      return new Response(null,{status:204,headers});
    }
    if(request.method!=='POST'){headers.set('Allow','POST, OPTIONS');throw new ApiError(405,'method_not_allowed');}
    if(!env.FIREBASE_PROJECT_ID)throw new ApiError(503,'otp_not_configured');
    const user=await verifyFirebaseUser(request,env.FIREBASE_PROJECT_ID);
    const body=await bodyFor(request,action==='request'?['resend']:['challengeId','code']);
    return json(await emailOtp(action,body,env,user,request));
  }catch(error){
    if(error instanceof ApiError)return json({error:error.code,...error.details},error.status);
    // Never log bodies, mail transport errors, credentials, tokens or OTPs.
    console.error('email_otp_request_failed');
    return json({error:'otp_verification_unavailable'},503);
  }
}
export default {fetch:handleEmailOtp};
