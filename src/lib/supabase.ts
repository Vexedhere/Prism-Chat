import { createClient } from '@supabase/supabase-js';
// Publishable keys are designed for browser use; never put a service-role/secret key here.
const url=(import.meta.env.VITE_SUPABASE_URL as string|undefined)||'https://nzaelikbjumaidaombmp.supabase.co';
const key=(import.meta.env.VITE_SUPABASE_ANON_KEY as string|undefined)||'sb_publishable_IupVMhCmigAk4n5bTbRrjg_Fr05v-HE';
export const supabase = createClient(url,key,{auth:{persistSession:true,autoRefreshToken:true,detectSessionInUrl:true}});
export const configured=true;