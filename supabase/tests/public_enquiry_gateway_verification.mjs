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

const results = [];

const check = (name, passed) =>
    results.push({
        test: name,
        passed: Boolean(passed),
    });

const marker = randomUUID();

const base = {
    id: randomUUID(),
    name: "Gateway Test " + marker,
    category: "academy",
    subject: "Synthetic gateway verification",
    message: "Synthetic message " + marker,
    version: "verification-only",
    ack: true,
    email: marker + "@example.invalid",
    phone: null,
};

const submit = (q, p) => q`
    SELECT public.submit_contact_enquiry(
        ${p.id}::uuid,
        ${p.name}::text,
        ${p.category}::text,
        ${p.subject}::text,
        ${p.message}::text,
        ${p.version}::text,
        ${p.ack}::boolean,
        ${p.email}::text,
        ${p.phone}::text
    ) AS accepted
`;

async function reject(tx, name, fn, code) {
    try {
        await tx.savepoint(async (s) => {
            await fn(s);

            throw Object.assign(
                new Error("Unexpected success"),
                { testUnexpected: true }
            );
        });

        check(name, false);
    } catch (e) {
        check(
            name,
            e.code === code && !e.testUnexpected
        );
    }
}

const rollback = new Error("Intentional rollback");

try {
    await sql.begin(async (tx) => {

        // =============================================
        // 1. RESTRICTED DATABASE IDENTITY
        // =============================================

        const [identity] = await tx`
            SELECT
                current_user AS effective_role,
                session_user AS login_role
        `;

        check(
            "Restricted effective role",
            identity.effective_role ===
                "bynatek_enquiry_gateway"
        );

        check(
            "Restricted login role",
            identity.login_role ===
                "bynatek_enquiry_gateway"
        );

        // =============================================
        // 2. ACCEPTED ENQUIRY CATEGORIES
        // =============================================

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

        for (const category of categories) {
            const [r] = await submit(tx, {
                ...base,
                id: randomUUID(),
                category,
            });

            check(
                "Accept category " + category,
                r.accepted === true
            );
        }

        // =============================================
        // 3. SUBMISSION AND IDEMPOTENCY
        // =============================================

        const [first] = await submit(tx, base);

        check(
            "Initial submission acknowledged",
            first.accepted === true
        );

        const [retry] = await submit(tx, {
            ...base,
            message: "Changed retry message",
        });

        check(
            "Repeated ID acknowledged uniformly",
            retry.accepted === true
        );

        // =============================================
        // 4. PHONE-ONLY SUBMISSION
        // =============================================

        const [phone] = await submit(tx, {
            ...base,
            id: randomUUID(),
            email: null,
            phone: "08012345678",
        });

        check(
            "Phone-only submission accepted",
            phone.accepted === true
        );

        // =============================================
        // 5. INPUT AND PRIVACY VALIDATION
        // =============================================

        const invalidInputs = {
            "Missing ID": {
                id: null,
            },

            "Missing acknowledgement": {
                ack: false,
            },

            "Null acknowledgement": {
                ack: null,
            },

            "Missing version": {
                version: null,
            },

            "Oversized version": {
                version: "x".repeat(101),
            },

            "Invalid category": {
                category: "invalid",
            },

            "Blank name": {
                name: " ",
            },

            "Oversized name": {
                name: "x".repeat(151),
            },

            "Blank subject": {
                subject: "",
            },

            "Oversized subject": {
                subject: "x".repeat(151),
            },

            "Blank message": {
                message: "",
            },

            "Oversized message": {
                message: "x".repeat(3001),
            },

            "Missing contact": {
                email: null,
                phone: null,
            },

            "Invalid email": {
                email: "invalid",
            },

            "Invalid phone": {
                phone: "123",
            },
        };

        for (const [name, patch] of Object.entries(
            invalidInputs
        )) {
            await reject(
                tx,
                name,
                (s) =>
                    submit(s, {
                        ...base,
                        id: randomUUID(),
                        ...patch,
                    }),
                "22023"
            );
        }

        // =============================================
        // 6. RESTRICTED DATABASE ACCESS
        // =============================================

        await reject(
            tx,
            "Customer read denied",
            (s) => s`
                SELECT id
                FROM public.customers
                LIMIT 1
            `,
            "42501"
        );

        await reject(
            tx,
            "Enquiry read denied",
            (s) => s`
                SELECT id
                FROM public.contact_enquiries
                LIMIT 1
            `,
            "42501"
        );

        await reject(
            tx,
            "Audit read denied",
            (s) => s`
                SELECT id
                FROM public.audit_logs
                LIMIT 1
            `,
            "42501"
        );

        await reject(
            tx,
            "Direct enquiry insert denied",
            (s) => s`
                INSERT INTO public.contact_enquiries (
                    full_name
                )
                VALUES ('Synthetic test')
            `,
            "42501"
        );

        await reject(
            tx,
            "Staff RPC denied",
            (s) => s`
                SELECT public.count_customers()
            `,
            "42501"
        );

        // =============================================
        // 7. TRANSACTION ROLLBACK
        // =============================================

        throw rollback;
    });

} catch (e) {
    if (e === rollback) {
        check(
            "Transaction rollback acknowledged",
            true
        );
    } else {
        console.error(
            "Verification aborted; SQLSTATE:",
            e.code ?? "unknown"
        );

        process.exitCode = 1;
    }

} finally {
    await sql.end();
}

// =============================================
// 8. CONSOLIDATED VERIFICATION RESULTS
// =============================================

console.table(results);

console.log(
    JSON.stringify(
        {
            total_tests: results.length,

            passed_tests: results.filter(
                (r) => r.passed
            ).length,

            failed_tests: results.filter(
                (r) => !r.passed
            ).length,

            failed_checks: results
                .filter((r) => !r.passed)
                .map((r) => r.test),

            verification_marker: marker,
        },
        null,
        2
    )
);

if (results.some((r) => !r.passed)) {
    process.exitCode = 1;
}