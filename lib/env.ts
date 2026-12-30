export type PublicEnv = {
  supabaseUrl: string;
  supabaseAnonKey: string;
};

export function requireEnv(name: string, value: string | undefined): string {
  if (!value || value.trim() === "") {
    throw new Error(
      `Falta la variable de entorno ${name}. Revisá .env.local (ver .env.example).`,
    );
  }
  return value;
}

// Next solo inyecta NEXT_PUBLIC_* en el bundle del cliente si se leen de forma
// literal (process.env.NEXT_PUBLIC_X); por eso no se accede con claves dinámicas.
export function getPublicEnv(): PublicEnv {
  return {
    supabaseUrl: requireEnv(
      "NEXT_PUBLIC_SUPABASE_URL",
      process.env.NEXT_PUBLIC_SUPABASE_URL,
    ),
    supabaseAnonKey: requireEnv(
      "NEXT_PUBLIC_SUPABASE_ANON_KEY",
      process.env.NEXT_PUBLIC_SUPABASE_ANON_KEY,
    ),
  };
}
