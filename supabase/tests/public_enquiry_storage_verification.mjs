import postgres from "postgres";
import { readFileSync } from "node:fs";
import { randomUUID } from "node:crypto";

const url = process.env.BYNATEK_ENQUIRY_DATABASE_URL;

if (!url) {
    throw new Error("Gateway configuration missing");
}

const sql = postgres(url, {
    ssl: {
        ca: readFileSync(
            "certificates/supabase-ca.crt",
            "utf8"
        ),
        rejectUnauthorized: true,
        servername: new URL(url).hostname,
    },
    prepare: false,
    max: 1,
    connect_timeout: 10,
    idle_timeout: 5,
});

const marker = randomUUID();

const categories = [
    "general",
    "academy",
    "professional_services",
    "cac_registration",
    "it_solutions",
    "find_an_expert",
    "finance",
    "partnership",
    "other",
];

const fixtures = categories.map((category) => ({
    id: randomUUID(),
    category,
}));

const name = "Storage Test " + marker;
const email = marker + "@example.invalid";
const subject = "Storage verification " + marker;
const message = "Original synthetic message " + marker;

async function submit(tx, fixture, retry = false) {
    const [result] = await tx`
        SELECT public.submit_contact_enquiry(
            ${fixture.id}::uuid,
            ${name}::text,
            ${fixture.category}::text,
            ${subject}::text,
            ${
                retry
                    ? "Modified retry message"
                    : message
            }::text,
            ${"verification-only"}::text,
            ${true}::boolean,
            ${email.toUpperCase()}::text,
            ${"08012345678"}::text
        ) AS accepted
    `;

    if (result.accepted !== true) {
        throw new Error("Submission not accepted");
    }
}

console.log("Verification marker:", marker);
console.table(fixtures);

try {
    await sql.begin(async (tx) => {
        const [identity] = await tx`
            SELECT
                current_user AS effective_role,
                session_user AS login_role
        `;

        if (
            identity.effective_role !==
                "bynatek_enquiry_gateway" ||
            identity.login_role !==
                "bynatek_enquiry_gateway"
        ) {
            throw new Error("Unexpected database identity");
        }

        for (const fixture of fixtures) {
            await submit(tx, fixture);
        }

        // Retry the Academy submission twice.
        // Neither retry should insert or overwrite a record.

        const academy = fixtures.find(
            (f) => f.category === "academy"
        );

        await submit(tx, academy, true);
        await submit(tx, academy, true);
    });

    console.log(
        JSON.stringify(
            {
                status: "COMMITTED",
                verification_marker: marker,
                unique_submissions: fixtures.length,
                repeated_submissions: 2,
                total_acknowledgements: 11,
                submission_ids: fixtures,
            },
            null,
            2
        )
    );

} catch (error) {
    console.error(
        "Verification failed. SQLSTATE:",
        error.code ?? "unknown"
    );

    process.exitCode = 1;

} finally {
    await sql.end();
}