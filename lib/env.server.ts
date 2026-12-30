import "server-only";

import { getPublicEnv, requireEnv, type PublicEnv } from "@/lib/env";

export type ServerEnv = PublicEnv & {
  supabaseServiceRoleKey: string;
};

// Aislado de lib/env.ts: el service role nunca debe poder llegar al bundle del cliente.
export function getServerEnv(): ServerEnv {
  return {
    ...getPublicEnv(),
    supabaseServiceRoleKey: requireEnv(
      "SUPABASE_SERVICE_ROLE_KEY",
      process.env.SUPABASE_SERVICE_ROLE_KEY,
    ),
  };
}
