import {createServerClient} from "@supabase/ssr";
import {cookies} from "next/headers";
import {authConfig} from "./config";

export async function authClient() {
  const config = authConfig();
  if (!config) return null;
  const jar = await cookies();
  return createServerClient(config.url, config.key, {
    cookies: {
      getAll: () => jar.getAll(),
      setAll(values) {
        try { for (const {name,value,options} of values) jar.set(name,value,{...options,httpOnly:true}); }
        catch { /* Server Components cannot set cookies; proxy refreshes the session. */ }
      },
    },
  });
}
