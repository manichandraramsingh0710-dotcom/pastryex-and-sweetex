import { createClient } from "@supabase/supabase-js";
const url = import.meta.env.VITE_SUPABASE_URL;
const key = import.meta.env.VITE_SUPABASE_ANON_KEY;
const realConfigured = Boolean(url && key && !url.includes("YOUR-PROJECT") && !key.includes("YOUR_SUPABASE"));
export const configured = import.meta.env.DEV || realConfigured;
export const supabase = realConfigured ? createClient(url, key, {
  auth: { persistSession:true, autoRefreshToken:true, detectSessionInUrl:true }
}) : null;
