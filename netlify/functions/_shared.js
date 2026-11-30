const {createClient}=require('@supabase/supabase-js');
const {randomBytes,createHash}=require('node:crypto');
function db(){if(!process.env.SUPABASE_URL||!process.env.SUPABASE_SERVICE_ROLE_KEY)throw Error('Backend is not configured');return createClient(process.env.SUPABASE_URL,process.env.SUPABASE_SERVICE_ROLE_KEY,{auth:{persistSession:false,autoRefreshToken:false}})}
const respond=(status,obj,extra={})=>({statusCode:status,headers:{'Content-Type':'application/json','Cache-Control':'no-store',...extra},body:JSON.stringify(obj)});
function parse(event){try{if((event.body||'').length>16000)throw Error('Request too large');return JSON.parse(event.body||'{}')}catch(e){throw Error('Invalid JSON or request too large')}}
function originOK(e){const expected=process.env.ALLOWED_ORIGIN;if(!expected)return false;const origin=e.headers?.origin||e.headers?.Origin;return !origin||origin===expected}
function enabled(){return process.env.ENABLE_ORDERING==='true'}
async function admin(event){const h=event.headers?.authorization||event.headers?.Authorization||'';if(!h.startsWith('Bearer '))throw Error('Authentication required');const token=h.slice(7);const client=db();const {data,error}=await client.auth.getUser(token);if(error||!data.user)throw Error('Invalid session');const {data:role,error:roleError}=await client.from('admin_users').select('user_id').eq('user_id',data.user.id).maybeSingle();if(roleError||!role)throw Error('Administrator access denied');return client}
const token=()=>randomBytes(32).toString('base64url');const hash=s=>createHash('sha256').update(s).digest('hex');
module.exports={db,respond,parse,originOK,enabled,admin,token,hash};
