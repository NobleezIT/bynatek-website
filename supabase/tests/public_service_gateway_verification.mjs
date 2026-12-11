import assert from "node:assert/strict";
import { readFileSync } from "node:fs";
import { randomUUID, createHash } from "node:crypto";
import postgres from "postgres";

const endpoint = process.env.NEXT_PUBLIC_SUPABASE_URL;
const url = process.env.BYNATEK_ENQUIRY_DATABASE_URL;
const expected = process.env.BYNATEK_VERIFY_PROJECT_REF;
assert(url && endpoint && expected, "Set the expected staging project ref and load the local gateway configuration.");
assert.equal(new URL(endpoint).hostname.split(".")[0], expected, "App database does not match the expected staging project.");
const database = new URL(url);
assert(database.hostname === `db.${expected}.supabase.co` || decodeURIComponent(database.username).endsWith(`.${expected}`),
  "Gateway connection does not match the expected staging project.");

const sql = postgres(url, {
  ssl: { ca: readFileSync("certificates/supabase-ca.crt", "utf8"), rejectUnauthorized: true, servername: database.hostname },
  max: 1, prepare: false, connect_timeout: 10,
});
const rollback = new Error("Intentional synthetic test rollback");
const hash = v => createHash("sha256").update(v).digest("hex");
const submit = async (tx, r, changes = {}) => {
  const d = { ...r, ...changes };
  const [row] = await tx`SELECT public.submit_public_service_request(
    ${d.key}::uuid,${d.id}::uuid,${d.department},${d.form_template},${d.form_version}::integer,
    'individual','Public gateway staging QA',NULL,${d.email},NULL,'Synthetic request',${d.focus},${d.mode},
    ${d.state ?? null},${d.city ?? null},${d.privacy ?? true},${hash(d.email)},NULL
  ) AS result`;
  return row.result;
};

try {
  await sql.begin(async tx => {
    const [identity] = await tx`SELECT session_user AS role,
      has_table_privilege(session_user, 'public.service_requests', 'INSERT') AS insert_access,
      has_table_privilege(session_user, 'public.customers', 'SELECT') AS customer_access,
      has_function_privilege('anon', 'public.list_public_service_catalogue(text)', 'EXECUTE') AS public_catalogue,
      has_function_privilege('anon', 'public.submit_public_service_request(uuid, uuid, text, text, integer, text, text, text, text, text, text, text, text, text, text, boolean, text, text)', 'EXECUTE') AS public_submission`;
    assert.equal(identity.role, "bynatek_enquiry_gateway");
    assert.deepEqual([identity.insert_access, identity.customer_access, identity.public_catalogue, identity.public_submission],
      [false, false, true, false]);
    for (const department of ["professional_services", "it_solutions"]) {
      const [entry] = await tx`SELECT * FROM public.list_public_service_catalogue(${department}) LIMIT 1`;
      assert(entry, `Publish a synthetic staging catalogue fixture for ${department} before running the gateway regression.`);
      const row = { ...entry, department, key: randomUUID(), email: `qa-${randomUUID()}@example.invalid`,
        focus: "Synthetic service context", mode: entry.delivery_modes[0], state: "Lagos", city: "Ikeja" };
      const other = department === "it_solutions" ? "professional_services" : "it_solutions";
      assert.equal(await submit(tx, row, { department: other }), "unavailable");
      assert.equal(await submit(tx, row, { form_template: "wrong-template" }), "unavailable");
      await assert.rejects(tx.savepoint(s => submit(s, row, { privacy: false })), { code: "22023" });
      await assert.rejects(tx.savepoint(s => submit(s, row, { focus: "" })), { code: "22023" });
      await assert.rejects(tx.savepoint(s => submit(s, row, { mode: "onsite", state: "", city: "" })), { code: "22023" });
      assert.equal(await submit(tx, row), "accepted");
      assert.equal(await submit(tx, row), "accepted");
      assert.equal(await submit(tx, row, { focus: "Changed scope" }), "conflict");
      assert.equal(await submit(tx, row, { key: randomUUID() }), "accepted");
      assert.equal(await submit(tx, row, { key: randomUUID() }), "accepted");
      assert.equal(await submit(tx, row, { key: randomUUID() }), "limited");
      console.log(`PASS ${department}: restricted role, routing, validation, submission, replay, and rate limit.`);
    }
    throw rollback;
  });
  throw new Error("Synthetic transaction unexpectedly committed.");
} catch (error) {
  if (error !== rollback) {
    console.error("Gateway verification failed.", error.code ?? error.message);
    process.exitCode = 1;
  } else {
    console.log("Synthetic gateway writes rolled back.");
  }
} finally {
  await sql.end();
}
