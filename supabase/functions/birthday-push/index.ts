import { createClient } from "npm:@supabase/supabase-js@2.49.8";
import { SignJWT, generateKeyPair, exportJWK, importJWK, base64url } from "npm:jose@6.0.11";

// No payload or contact details go to the push services. The worker renders
// a fixed reminder. VAPID authorizes each request for its own push origin.
async function createKeys() {
  const { publicKey, privateKey } = await generateKeyPair("ES256", {extractable: true});
  const point = await crypto.subtle.exportKey("raw", publicKey);
  return { publicKey: base64url.encode(new Uint8Array(point)), privateKey: await exportJWK(privateKey) };
}

async function authorization(keys: any, origin: string) {
  const key = await importJWK(keys.privateKey, "ES256");
  const jwt = await new SignJWT({})
    .setProtectedHeader({typ: "JWT", alg: "ES256"})
    .setAudience(origin)
    .setSubject("https://concilio-jni-dreamrs.onrender.com")
    .setExpirationTime("6h")
    .sign(key);
  return "vapid t=" + jwt + ", k=" + keys.publicKey;
}

Deno.serve(async (req) => {
  const token = req.headers.get("x-job-token");
  if (req.method !== "POST" || token?.length !== 72) return new Response(null, {status:403});
  const db = createClient(Deno.env.get("SUPABASE_URL")!, Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!,
    {auth:{persistSession:false,autoRefreshToken:false}});
  try {
    const {prepare} = await req.json();
    const params = {token, preparar:prepare === true};
    let result = await db.rpc("lote_cumpleanos", params);
    if (result.error || !result.data) return new Response(null, {status:403});
    if (result.data.init) {
      const nuevas = await createKeys();
      await authorization(nuevas, "https://web.push.apple.com");
      result = await db.rpc("lote_cumpleanos", {...params,nuevas});
      if (result.error) throw new Error("init");
    }
    const {keys, targets, date} = result.data;
    const headers = new Map<string,Promise<string>>();
    const sent:string[] = [], expired:string[] = [];
    for (let i=0; i<targets.length; i+=10) {
      await Promise.allSettled(targets.slice(i,i+10).map(async (endpoint:string) => {
        const url = new URL(endpoint);
        if (url.protocol !== "https:" || url.port || !/^(web\.push\.apple\.com|fcm\.googleapis\.com|updates\.push\.services\.mozilla\.com|[a-z0-9-]+\.notify\.windows\.com)$/.test(url.hostname)) return;
        if (!headers.has(url.origin)) headers.set(url.origin,authorization(keys,url.origin));
        const response = await fetch(url,{method:"POST",redirect:"error",signal:AbortSignal.timeout(8000),
          headers:{Authorization:(await headers.get(url.origin))!,TTL:"36000",Urgency:"normal",Topic:"jni-birthdays"},
          body:new Uint8Array(0)});
        if (response.ok) sent.push(endpoint);
        else if ([404,410].includes(response.status)) expired.push(endpoint);
        await response.body?.cancel();
      }));
    }
    if (targets.length) {
      const {error} = await db.rpc("fin_cumpleanos",{enviados:sent,caducados:expired,dia:date});
      if (error) throw new Error("finish");
    }
    const failed = targets.length - sent.length - expired.length;
    return Response.json({sent:sent.length,expired:expired.length,failed},{status:failed?502:200});
  } catch { return new Response("Job failed", {status:500}); }
});
