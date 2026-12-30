// Verificación técnica HU-01 (Escenario 5): RLS blindada y vista segura, usando solo la anon key.
// Uso: node --env-file=.env.local scripts/verify-rls.mjs   (o: npm run verify:rls)
import { createClient } from "@supabase/supabase-js";

// Valores esperados solo para esta verificación (datos semilla de la migración 001).
const EXPECTED_ACTIVE_PROVINCES = ["Catamarca"];
const EXPECTED_ACTIVE_LOCALITIES = ["Santa María"];
const SENSITIVE_COLUMNS = ["whatsapp_number", "magic_token_hash"];
const NIL_UUID = "00000000-0000-0000-0000-000000000000";
const PERMISSION_DENIED = "42501";
const UNDEFINED_COLUMN = "42703";

const url = process.env.NEXT_PUBLIC_SUPABASE_URL;
const anonKey = process.env.NEXT_PUBLIC_SUPABASE_ANON_KEY;

if (!url || !anonKey) {
  console.error(
    "FAIL  Faltan NEXT_PUBLIC_SUPABASE_URL o NEXT_PUBLIC_SUPABASE_ANON_KEY (usá --env-file=.env.local).",
  );
  process.exit(1);
}

const supabase = createClient(url, anonKey, {
  auth: { persistSession: false, autoRefreshToken: false },
});

const ok = (detail) => ({ pass: true, detail });
const fail = (detail) => ({ pass: false, detail });

function expectErrorCode(error, expectedCode) {
  if (!error) return fail("la operación NO fue rechazada");
  return error.code === expectedCode
    ? ok(`rechazada (${error.code})`)
    : fail(`error inesperado: ${error.code ?? "sin código"} - ${error.message}`);
}

function expectNames(label, data, expectedNames) {
  if (data.some((row) => row.active !== true)) {
    return fail(`${label}: hay registros inactivos expuestos`);
  }
  const received = data.map((row) => row.name).sort();
  const expected = [...expectedNames].sort();
  return JSON.stringify(received) === JSON.stringify(expected)
    ? ok(`solo activos: ${received.join(", ")}`)
    : fail(`esperado [${expected.join(", ")}], recibido [${received.join(", ")}]`);
}

async function checkBlockedTable(table) {
  const { error } = await supabase.from(table).select("id").limit(1);
  return expectErrorCode(error, PERMISSION_DENIED);
}

async function checkPublicPetsHidesSensitiveColumns() {
  for (const column of SENSITIVE_COLUMNS) {
    const { error } = await supabase.from("public_pets").select(column).limit(1);
    const result = expectErrorCode(error, UNDEFINED_COLUMN);
    if (!result.pass) return fail(`"${column}" accesible o error inesperado: ${result.detail}`);
  }
  // Si ya hay publicaciones aprobadas, además se revisa el payload real.
  const { data, error } = await supabase.from("public_pets").select("*").limit(5);
  if (error) return fail(`SELECT * falló: ${error.message}`);
  const leaked = data.flatMap((row) => SENSITIVE_COLUMNS.filter((c) => c in row));
  return leaked.length > 0
    ? fail(`columnas sensibles en la respuesta: ${leaked.join(", ")}`)
    : ok(`sin columnas sensibles (${data.length} filas inspeccionadas)`);
}

async function checkActiveOnly(table, expectedNames) {
  const { data, error } = await supabase.from(table).select("name, active");
  if (error) return fail(`SELECT falló: ${error.message}`);
  return expectNames(table, data, expectedNames);
}

const checks = [
  ["pets: SELECT directo bloqueado", () => checkBlockedTable("pets")],
  [
    "pets: INSERT directo bloqueado",
    async () => {
      // Payload inválido a propósito (whatsapp_consent=false viola un CHECK): si la
      // protección fallara, igualmente no se guardaría ninguna fila.
      const { error } = await supabase.from("pets").insert({
        locality_id: NIL_UUID,
        name: "rls-check",
        species: "dog",
        size: "small",
        age_label: "1 año",
        neighborhood: "rls-check",
        description: "verificacion rls sin efecto",
        whatsapp_number: "0000000000",
        whatsapp_consent: false,
      });
      return expectErrorCode(error, PERMISSION_DENIED);
    },
  ],
  [
    "pets: UPDATE directo bloqueado",
    async () => {
      const { error } = await supabase.from("pets").update({ name: "rls-check" }).eq("id", NIL_UUID);
      return expectErrorCode(error, PERMISSION_DENIED);
    },
  ],
  [
    "pets: DELETE directo bloqueado",
    async () => {
      const { error } = await supabase.from("pets").delete().eq("id", NIL_UUID);
      return expectErrorCode(error, PERMISSION_DENIED);
    },
  ],
  ["reports: SELECT directo bloqueado", () => checkBlockedTable("reports")],
  ["shelters: SELECT directo bloqueado", () => checkBlockedTable("shelters")],
  ["public_pets: SELECT funciona y no expone datos sensibles", checkPublicPetsHidesSensitiveColumns],
  ["provinces: SELECT devuelve solo activas", () => checkActiveOnly("provinces", EXPECTED_ACTIVE_PROVINCES)],
  ["localities: SELECT devuelve solo activas", () => checkActiveOnly("localities", EXPECTED_ACTIVE_LOCALITIES)],
];

async function runCheck([label, run]) {
  try {
    const result = await run();
    console.log(`${result.pass ? "PASS" : "FAIL"}  ${label} - ${result.detail}`);
    return result.pass;
  } catch (error) {
    console.log(`FAIL  ${label} - excepción: ${error instanceof Error ? error.message : String(error)}`);
    return false;
  }
}

const results = [];
for (const check of checks) results.push(await runCheck(check));

const failed = results.filter((pass) => !pass).length;
console.log(`\n${failed === 0 ? "PASS" : "FAIL"}  ${results.length - failed}/${results.length} verificaciones OK`);
process.exit(failed === 0 ? 0 : 1);
