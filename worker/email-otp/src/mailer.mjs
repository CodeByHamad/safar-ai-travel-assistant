import { ApiError } from '../../src/firebase.mjs';

export function mailConfigured(env) {
  return env.OTP_MAIL_PROVIDER === 'resend' && Boolean(env.RESEND_API_KEY) &&
    typeof env.OTP_FROM_EMAIL === 'string' && /^[^\s<>@]+@[^\s<>@]+\.[^\s<>@]+$/.test(env.OTP_FROM_EMAIL);
}

export async function sendOtpMail(env, email, code, challengeId) {
  if (!mailConfigured(env)) throw new ApiError(503, 'otp_not_configured');
  const subject = 'Your Safar verification code';
  const text = `Your Safar verification code is ${code}. It expires in 5 minutes. Do not share this code. If you did not request it, you can ignore this email.`;
  const html = `<div style="font-family:Arial,sans-serif;color:#143b3c;padding:24px"><h1>Safar</h1><p>Verify your email address using this code:</p><p style="font-size:32px;font-weight:bold;letter-spacing:8px">${code}</p><p>This code expires in 5 minutes. Do not share it.</p><p>If you did not request this email, you can ignore it.</p></div>`;
  try {
    const response = await fetch('https://api.resend.com/emails', {method:'POST',
      headers:{Authorization:`Bearer ${env.RESEND_API_KEY}`,'Content-Type':'application/json','Idempotency-Key':challengeId},
      body:JSON.stringify({from:`Safar <${env.OTP_FROM_EMAIL}>`,to:[email],subject,text,html}),
      signal:AbortSignal.timeout(15000),redirect:'error'});
    if (!response.ok) throw new ApiError(503, 'otp_delivery_failed');
  } catch {
    // Do not expose transport responses, credentials, addresses or OTPs in logs.
    throw new ApiError(503, 'otp_delivery_failed');
  }
}
