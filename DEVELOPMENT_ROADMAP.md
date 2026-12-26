# Bynatek --- Development Roadmap

## Academy Certificate Management and Verification (18 December 2026)

**Completed and live.** The additional Academy module is deployed at commit `748d43f`, with the certificate migration applied to staging and production. The staging synthetic lifecycle, public verification, access denial and auditing passed. The live administrator import saved 14 pending records and zero issued or synthetic records. The public verification page successfully rejected a matching pending record after Managed Turnstile verification. Positive issued verification was established on staging.

**Operational next action.** The owner can issue confirmed awards individually or in bulk from Admin → Academy → Certificates using the actual issue date. The current public verification requires certificate ID and recipient name; ID-only lookup is a potential enhancement awaiting a decision. Assessment of the existing dependency audit warning remains open. Existing development numbering and historical milestones are preserved.


### Bulk certificate issuance (18 December 2026)

Implemented and pushed at commit `5ffd274`. The certificate register lists pending awards on the current page, supports selecting all or individual awards (up to 50) and requires a shared actual issue date and explicit confirmation. Changing the selection or date clears confirmation. Migration `20261218000200_bulk_certificate_issuance.sql` uses the existing Academy permission and individual issuance audit procedure inside one ordered-lock transaction; duplicate, stale, missing, revoked or issued selection aborts the batch. Staging TypeScript/lint, permission denial, stale-selection rollback, invalid date, duplicate and empty selection checks passed. The signed-in staging browser issued 14 synthetic awards in one submit; SQL verified the same issue date and 14 audit events, rejected repeat issuance and revoked all 14 synthetic awards. Applied and recorded the production migration; all 14 actual records remained pending. Render production deployment succeeded. The live administrator page displayed 14 pending certificates, select-all returned 14 of 14 selected, the issue button required confirmation, and clearing selection restored 0 of 14. Final production issuance and verification passed: the owner issued all 14 awards using bulk issuance; the live register displayed 14 issued, all with issue date 14 December 2026, and zero pending. A representative issued certificate was submitted on the live public page after the owner completed Managed Turnstile. The page displayed Certificate verified, the correct Data Science with Python & AI programme, 14 December 2026 issue date, and Bynatek Digital Limited as issuer. The live positive and pending-negative verification checks are complete.
## Academy-first UI/UX redesign (11 December 2026)

**Approved direction.** Concept B places Bynatek Academy first on the homepage. Professional Services, IT Solutions and Find an Expert remain available through the navigation and homepage links. This design work sits alongside the existing Step 22 checkpoint and carries no new development step number.

**Implemented locally on `redesign/academy-first`.** The homepage uses a classroom hero, the three open Academy courses and direct application links. The homepage and Academy catalogue share the published durations, formats and fees in one TypeScript module. Shared spacing, type, buttons, cards and focus styles support the public pages. Public headers have department-specific optimized WebP imagery. The Academy application and contact forms reuse the new presentation styles. The administrator dashboard places the existing role-filtered module links ahead of secondary overview content. The official logo and palette were retained. This batch changes presentation and public catalogue display only.

**Verified locally.** Targeted ESLint and the Next.js production build, including TypeScript and 55 static pages, passed. The three Academy application routes open their existing forms. Service and expert CTAs retain the expected WhatsApp number and prefilled messages. All four optimized image endpoints returned image responses. Phone checks covered the homepage, application form, service and expert pages, and dashboard. Representative tablet and desktop checks, visible keyboard focus, signed-in dashboard access and the anonymous admin redirect to login passed.

**Pending.** Full cross-role workflow regression, assistive-technology and measured performance reviews remain open. No new application was submitted during this UI check. Hosting and live Turnstile remain on hold. Existing milestone history and Step 22.8 launch gates still apply.


## Current checkpoint — Step 22.7 public service interfaces (10 December 2026)

### Step 22.6.9.6 — Permanent documentation and resumption

The five operating rules approved in Step 22.6.9.1 are recorded in the policy table below. Their scoped implementations and evidence are recorded under Steps 22.6.9.2–22.6.9.5. The simplification checkpoint is complete within that scope. This checkpoint supersedes earlier next-step statements. Preserve the historical checkpoints and their verification limits.

### Step 22.7.1 — Published catalogues and public request intake

**Implemented.** The Professional Services and IT Solutions public pages use the published catalogue, with active categories and supported form versions. The existing Request links open departmental forms and preselect the advertised service. The form asks for service-specific context and shows organisation or onsite fields when applicable. New submissions use the existing restricted enquiry gateway, Turnstile, origin validation and persistent rate limits. The database rechecks service availability and delivery mode, records privacy acknowledgement and an audit event, and leaves the request unlinked for authorised staff review. A repeated submission with the same identifier and payload returns the original outcome.

**Verified locally and on staging.** The full Next.js production build and TypeScript passed. Local database tests checked visibility, canonical identity isolation, replay, and audit. The integrated Customer, Academy and Services regressions passed against the updated migration chain. Applied migration `20261210000400_public_service_intake.sql` through the Supabase SQL Editor on the owner-confirmed staging project. Browser checks covered both published catalogues, service preselection, service prompts and conditional fields. The restricted staging gateway passed both department submissions, wrong-department and stale-template rejection, validation, same-key replay, changed-payload rejection and contact throttling. The gateway test rolled back all synthetic request writes. HTTP checks rejected a foreign origin, an unsupported content type and a submission without a security token.

### Step 22.7.2 — Private payment proof

**Implemented.** Authorised staff can issue a quotation-specific upload link for an accepted quotation with a balance due in Services or IT Solutions. Each link expires after seven days and accepts one PNG or JPEG up to 1 MiB. Proof is stored privately and retrieval is audited. Staff still verify payments against bank records using the existing payment workflow. Uploaded proof is retained until a retention procedure is agreed.

**Verified.** Local regression and type checks passed. The migration was applied to Supabase staging. A synthetic PNG passed the staging-backed upload endpoint. Identical retries reused the upload, a different file on the used link was rejected, and staff retrieval enforced department access. The upload recorded one audit event and left payment and allocation records unchanged. Synthetic fixtures remain in staging.

The local browser check against Supabase staging passed. A signed-in Super Administrator issued a link for a synthetic IT Solutions quotation. The public form accepted the synthetic PNG, and the staff browser downloaded a byte-identical copy. The quotation remained Unpaid with ₦0.00 net paid and ₦100.00 outstanding.

**Professional Services browser verification.** The local app connected to Supabase staging passed the full check on 10 December 2026. A signed-in Super Administrator issued a private link for a synthetic accepted quotation. The customer form accepted the PNG and indicated that staff would verify the payment manually. The staff screen showed one proof and downloaded a file with the same SHA-256 hash as the original. The quotation remained Unpaid with ₦0.00 net paid and ₦100.00 outstanding. The synthetic proof remains in staging. Hosting is on hold and Turnstile verification remains open.

**Delegated staff verification.** Local database regressions passed for both service departments. The Finance Officer who recorded a payment could not verify it, and a separate Super Administrator could verify it. The delegated combined confirm-and-allocate action was denied. Source review found that Services Manager and Finance Officer permissions cover both service departments. Proof queries scope results to the selected department, but the role check does not enforce an individual department assignment. Supabase staging confirmed this behavior in a rollback-only SQL check using the existing delegated staff identities through simulated authenticated claims. Both roles listed and retrieved synthetic PNG proofs in both departments, and a download with a mismatched department was denied. In both departments, the Finance Officer could record a payment but could neither verify that payment nor use the combined action. A distinct Super Administrator verified it and was recorded as the verifier. The test payment records and audit writes were rolled back. Delegated browser sign-in was outside this SQL check. Individual department isolation remains an open issue. Hosting is on hold and Turnstile verification remains open.

**Department access enforcement (10 December 2026).** Migration 20261210000600 requires an explicit staff assignment for delegated access to Professional Services and IT Solutions. Super Administrators retain access to both workspaces and can grant or revoke assignments through the audited set_staff_service_department RPC. The local app checks workspace access before rendering service routes, and service RPCs enforce permissions in the database. By approval, the existing staging Services Manager and Finance Officer each received both department assignments. New delegated staff have no service workspace access until assigned.

**Verification.** Type checking and local PostgreSQL service workflow regressions passed. Supabase staging checks used simulated claims for the existing staff identities in a rollback-only transaction. Removing an assignment blocked that workspace and proof listing and download, while the other department stayed available. Reassigning restored access, repeating the grant was idempotent, and self-assignment was denied. In both departments, delegated self-verification and combined confirmation were denied, and a different Super Administrator successfully verified the payment. The original four staging assignments remained after rollback. Delegated browser sign-in was outside this verification.

**Delegated browser verification (10 December 2026).** The Finance Officer test account opened both assigned payment workspaces in the local app connected to Supabase staging. Temporarily removing only the IT Solutions assignment left Professional Services assigned. The same signed-in browser reached Access Restricted when it reloaded IT Solutions. After restoration, staging listed both assignments again and the same Finance Officer reopened IT Solutions payments. Hosting is on hold and Turnstile verification remains open.

**Payment-proof edge cases (10 December 2026).** The local upload endpoint connected to Supabase staging rejected an expired link and a replaced link. It accepted the first PNG upload and a byte-identical retry, and rejected different bytes on the used link. Staging held one uploaded proof and exactly one receipt audit for that link. Link issuance on a fully settled synthetic quotation was denied. A rollback-only check through the restricted staging upload gateway also rejected an unused, unexpired link on the settled quotation. The settled HTTP attempt hit the normal upload rate limit, so the settlement denial was verified at the gateway. The outstanding quotation remained ₦0.00 paid on ₦100.00 and the settled quotation remained ₦100.00 paid on ₦100.00. Synthetic link records remain in staging. Hosting is on hold and Turnstile verification remains open.

**Integrated regression (10 December 2026).** The current checkout passed type checking and an isolated local PostgreSQL run with all 79 migrations. The dedicated customer resolution regression, 27 Academy runtime checks, 30 service lifecycle and extended runtime checks, and the workflow automation and delegated access assertions passed. Supabase staging passed three rollback-only SQL suites covering the integrated workflow, Academy automation, and both service departments. A single canonical customer was preserved across all three departments. Untrusted intake stayed pending, Academy enrolment confirmed on eligible payment, both service departments issued and accepted quotations, cross-department payment allocation failed without partial writes, and both payment and delivery completion orders closed eligible services with audit records. The staging test transactions rolled back. This checkpoint verifies database workflows and local types. Hosting remains on hold, and public Turnstile verification and Step 22 sign-off remain open.

**MVP customer contact (10 December 2026).** Professional Services and IT Solutions use WhatsApp for enquiries and quotations. Customers tell Bynatek in the chat when they make a bank transfer. Bynatek checks the bank account before confirming payment and may ask for a receipt if needed to trace it. The service request forms and online proof uploads are deferred. The supported server setting BYNATEK_ENABLE_SERVICE_WEB_FORMS=true restores the stored forms, upload routes and staff link issuance when the business is ready. Existing private proofs remain available to authorised staff. Local type checking and staging-backed HTTP checks passed for general and service-specific WhatsApp messages, prior request routes and paused submission endpoints. Turnstile remains open for the deferred forms. Hosting remains on hold.

**Remaining Step 22 work.** When website request forms are re-enabled, verify a successful public submission on the hosted staging origin with its actual Turnstile configuration. The staging-backed localhost form displayed the catalogue but Turnstile timed out and kept the submission button disabled. Standard catalogue seed entries remain drafts until approved for publishing. Then complete Step 22.8 final verification. This checkpoint carries no launch approval.

## Step 22.6.9.5 — Interface consistency and integrated verification (10 December 2026)

**Implemented.** Customer registration, Academy management forms, and the Services and IT Solutions operations use consistent action feedback and readable statuses. Customer registration requires an explicit department selection. Delivery forms refresh against the new record version after a successful transition, so the next action is available without refreshing the page. This batch adds a regression SQL file and has no database migration.

**Verified locally.** TypeScript and the full Next.js production build passed. The customer, Academy, and Services regressions passed, including the existing 27 Academy and 30 Services runtime assertions. The new integrated regression passed against all 76 migrations.

**Verified on staging.** The rollback-safe integrated regression exercised one canonical customer across Academy, Professional Services, and IT Solutions. It verified automatic creation and explicit linkage, untrusted intake isolation, Academy confirmation, quotation issue and acceptance, atomic rejection of a cross-department allocation, both automatic closure orders, and audit reconciliation.

The signed-in browser test created one synthetic customer and one unlinked contact-form exception. Across the Academy and Services payment screens, the Super Administrator confirmed and allocated three synthetic payments. The Academy form presented an inline invalid-amount error before correction. Professional Services closed after final settlement, and IT Solutions closed when delivery was completed after payment. Both delivery transitions could be recorded without manual refresh, and both request workspaces displayed accepted quotations. Final staging reconciliation found one canonical customer, one unlinked exception, one confirmed Academy enrolment and two fully settled closed requests. Browser test records remain on staging. No real funds were involved.

## Step 22.6.9.4 — Services and IT Solutions workflow simplification (10 December 2026)

**Implemented.** Prepare and issue an itemised quotation from the request workspace, then record customer acceptance there with its evidence. Controlled revisions preserve prior issued terms. A Super Administrator can confirm actual receipt of a recorded payment and allocate it to the accepted quotation in one transaction. Delegated staff retain independent verification. Completed requests automatically close when their accepted quotation is fully settled, whether payment or completion comes first.

**Verified locally and on staging.** Applied migration `20261210000300_service_workflow_simplification.sql` through the SQL Editor on the owner-confirmed staging project. The new cross-department regression and the 16 lifecycle and 14 extended assertions passed locally and on staging. They covered atomic issue and payment, stale submissions, controlled revisions, rollback, replay, delegated verification and both closure orders. Authenticated browser checks issued and accepted quotations and confirmed and allocated synthetic payments for both departments. IT Solutions closed on delivery completion after settlement. Professional Services stayed open after delivery completion and closed on final allocation. Staging reported both requests closed and both payments verified with ₦100 settled per request.

**Operating limits.** Quotation delivery and payment receipt capture remain manual. Existing settlement, reversal and revision controls apply. Previously completed and settled requests are not bulk-closed by the migration. The staging browser fixtures remain for inspection. No customers were contacted and no real funds moved.

## Step 22.6.9.3 — Academy enrolment and payment automation (10 December 2026)

**Implemented.** A Super Administrator can confirm receipt of a recorded payment and allocate it to an approved registration in one transaction. The action uses an existing enrolment agreement or creates one using the cohort's standard terms. Delegated staff retain independent verification, including when one staff member holds both recording and verification permissions. Eligible enrolments confirm after allocation, and eligible free registrations enrol on approval. The existing customer, participant, financial, capacity and reversal controls apply.

**Verified locally and on staging.** Applied migration `20261210000200_academy_enrolment_automation.sql` through the Supabase SQL Editor on the owner-confirmed staging project. TypeScript passed locally. The targeted SQL regression and 27 existing runtime checks passed locally and in staging. The targeted regression checked free enrolment, partial payment, independent verification, excess-allocation rollback, same-key replay, automatic confirmation and a full cohort. The signed-in Super Administrator browser test recorded a synthetic ₦100 payment and confirmed and allocated it in one action. Staging showed a verified payment, ₦100 allocated, zero unallocated balance, one confirmed enrolment and one automatic confirmation audit entry.

**Operating limits.** Payment receipt is still entered by staff. A payment can be validly allocated while an enrolment awaits capacity. If a seat opens later without another qualifying allocation, use the existing manual confirmation action. There is no bulk backfill of historical enrolments. The delegated flow continues to allocate to an existing enrolment agreement. The browser fixture remains in staging. No real funds were involved.

## Step 22.6.9.2 — Customer Management simplification (10 December 2026)

The following operating rules were approved on 10 December 2026 and supersede conflicting workflow requirements in the historical checkpoints below.

| Area | Approved rule | Implementation status |
| --- | --- | --- |
| Customer registration | Automatically create or link eligible customers. Send conflicts for manual review. | Implemented for the departmental registration form in the Batch 1 patch. Local database regression and scoped staging acceptance passed. |
| Payment confirmation | A Super Administrator can confirm and allocate in one action. Delegated staff retain independent verification. | Implemented and staging-tested for Academy, Services and IT Solutions. |
| Academy enrolment | Automatically enrol eligible students when payment and cohort requirements are satisfied. | Implemented and staging-tested in Step 22.6.9.3. |
| Service quotations | Prepare and issue from one form. Record customer acceptance directly in the request. | Implemented and staging-tested in Step 22.6.9.4. |
| Service closure | Automatically close completed services once fully settled. | Implemented and staging-tested in Step 22.6.9.4. |

**Implemented in Batch 1.** The staff registration form resolves eligible manual and walk-in submissions in one database transaction. New prospects receive membership in the submitting department. Linking requires an explicit canonical customer reference, compatible identity details and active membership in that department. An enquiry association, an unverified source, conflicting details or possible duplicate goes to the Super Administrator's review queue. Public contact details cannot establish a canonical link. Exception approval records identity verification notes and uses the existing duplicate review snapshot. Existing registration history and legacy module entry points are retained.

**Tested locally.** The patched admin source passed the Next.js 16.4.6 production build and TypeScript check. The archived migration chain and Batch 1 migration ran in a disposable PostgreSQL instance with stand-in Supabase identities. The regression covered role restrictions, public-enquiry isolation, canonical identity preservation, exception review, audit, same-key replay and atomic rollback.

**Staging verification passed.** Applied migration `20261210000100_customer_registration_resolution.sql` through the Supabase SQL Editor on the project the owner confirmed as staging. The signed-out browser redirected to admin login. The Super Administrator browser verified prospect creation, same-department linkage, public-source exception and approval, contact-only and cross-department exception rejection, and canonical identity and department preservation. Two PostgreSQL sessions exercised actual lock contention under the Services Manager role. The same key produced one registration and a competing key produced an unlinked exception. Synthetic fixtures remain in staging. Delegated-role coverage came from database checks in this run. Academy work has not started.

## Current authoritative checkpoint — Step 22.5 (9 December 2026)

**Baseline: `88221ab` (HEAD -> main, origin/main), clean working tree; commit and push confirmed by user. Next: Step 22.6 — Services Administrator Interface.** Step 22.5 implementation and scoped verification completed; outstanding security and launch gates remain. This checkpoint supersedes earlier status/next-step statements; all historical content is retained.

### Implementation and evidence
- 22.5.1A–D: six applied migrations (018–023), 21 mutation RPCs and nine read RPCs. Catalogue/request, quotation/delivery, payment and controlled read operations. Existing eight Services tables and canonical customer architecture retained. Manual payment, independent verification, allocations/reversals and delivery holds remain as approved.
- 22.5.2–4: extended eleven granular Services permissions; TypeScript types, validation, RPC wrappers and 21 Server Actions. Existing Academy and Customer Management permissions retained. Generic read record types and service-specific conditional validation remain limitations.
- 22.5.5: user-reported 30 RPC metadata checks, 35 catalogue runtime/security assertions, 16 integrated lifecycle assertions and 14 extended assertions passed. Cumulative historical Services count 681 = 586 + 30 + 35 + 16 + 14. Additional targeted Academy/customer regression 21/21, zero failures, recorded separately to avoid double counting. Tests used simulated JWT identities and rollback transactions, not real browser sessions. Independent cleanup counts not supplied. No real funds involved.
- Targeted regression exercised canonical membership, Academy obligation protections, payment recording/verification/allocation/reversal, settlement, audit and unknown identity denial. Does not cover full role matrix or merge concurrency. Inline regression script was executed but not included in the reported Git inventory.
- Production build Next.js 16.4.6 passed: compile 12.3s, TypeScript 11.1s, page data 4.7s, static generation 36/36 in 2.4s. Existing Academy/customer/public routes retained; no Services admin page yet. Build does not establish runtime security.
- 22.5.6: commit `88221ab`, message “Complete Step 22.5 services server-side operational functionality”, 20 files changed, 1,478 insertions. Push successful, clean tree. Git staged diff reported trailing whitespace in migration 018 lines 5 and 36; minor formatting defect retained, no migration reapplication needed. LF/CRLF warnings also reported. No exhaustive secret audit or independent live repository inspection. Updated documents prepared; user replacement of Project sources pending.

### Changed files
Modified `lib/auth/types.ts`, `lib/auth/permissions.ts`. Created `lib/services/types.ts`, `lib/services/validation.ts`, `lib/services/server.ts`, `lib/services/reads.ts`, `app/admin/(protected)/services/actions.ts`.

Migrations under `supabase/migrations/`:
- `20261209001800_service_catalogue_operations.sql`
- `20261209001900_service_request_operations.sql`
- `20261209002000_service_quotation_operations.sql`
- `20261209002100_service_delivery_operations.sql`
- `20261209002200_service_payment_operations.sql`
- `20261209002300_service_read_operations.sql`

Tests under `supabase/tests/`: `service_catalogue_request_verification.sql`, `service_catalogue_runtime_verification.sql`, `service_extended_runtime_verification.sql`, `service_lifecycle_runtime_verification.sql`, `service_payment_operations_verification.sql`, `service_quotation_delivery_verification.sql`, `service_read_operations_verification.sql`.

### Outstanding gates and next action
Retain earlier Step 20/21/22 launch gates except scoped checks explicitly passed above. Real authenticated DB/HTTP and Server Action enforcement, multi-role/inactive identities, concurrent financial mutations and customer merges, additional quotation expiry and lifecycle edge cases, service-specific conditional validation, populated merge scenarios, public gateway/proof security, hosted deployment and final synthetic cleanup remain outstanding. Payment proof channel/storage/access/retention design requires approval before implementation. No launch approval implied.

Step 22.6: inspect existing admin layout/navigation/dashboard, Academy and Customer Management components, and current Services actions/read wrappers before modifying files. Implement permission-aware Services landing/navigation, catalogue, requests, quotations, delivery, payments and financial summaries in consolidated batches. Preserve official branding, responsive patterns, canonical identity, RBAC/RLS and manual payment policy. Detailed substep grouping is proposed, not a new business decision. Verify real authenticated workflows before declaring interface complete. Use Windows PowerShell, exact paths, downloadable files and consolidated tests. Do not repeat applied migrations or completed checks without a regression reason. Update permanent documents at milestones.

---

## Historical checkpoints (retained)

## Current authoritative checkpoint — Step 22.4 complete (9 December 2026)

**Baseline: `73ab4fe` (HEAD -> main, origin/main), “Complete Step 22.4 Services database foundation”. User terminal output confirms 17 new migration files, 5,052 insertions, successful push and clean working tree. Next: Step 22.5 — Server-Side Operational Functionality.** Step 22 is not complete or approved for launch. This checkpoint supersedes earlier current-status and next-step statements; historical records below are retained.

### Approved scope and requirements (22.1–22.3)
- Shared operational engine for Professional Services and IT Solutions, separate departmental catalogues, public interfaces and scoped permissions. Reuse canonical customers and existing registration/review workflow; no separate customer identity or customer login for MVP. Public requests remain unlinked until reviewed. Smart predefined conditional forms, quotation-based pricing, remote/onsite delivery, manual bank transfer and confirmation.
- Existing eight service offerings retained: data-analytics, research-support, business-registration, business-consultancy; computer-support, networking, web-solutions, it-consultancy. Eight categories and eight services seeded draft, form version 1; publication not yet implemented.
- Itemised quotations, immutable issued terms, revisions, manual staff-recorded acceptance/evidence, quote-specific initial payment (including zero/full), service execution only after initial requirement met. Completion distinct from closure; closure requires full settlement. Module-specific ledger, allocations and reversals; Step 24 consolidation later. No ordinary deletion of financial history. Accepted-quote cancellation/amendment and post-closure adjustments deferred; reversal causing initial shortfall requires hold in same transaction.
- Customer archival/deactivation blocked for unresolved obligations; controlled atomic merge transfers service identities and preserves financial history; Academy guards retained. Super admin controls canonical identity, membership and merge.
- Eleven granular permissions: services.catalog.manage, services.requests.view, services.requests.manage, services.quotations.manage, services.delivery.manage, services.finance.view, services.payments.record, services.payments.verify, services.payments.allocate, services.payments.reverse, services.requests.reopen. Super admin all; services manager first seven (both departments); finance officer finance.view, record, verify, allocate only; unrelated roles denied; multi-role union intended, not yet tested. Independent verification required except super admin with explicit justification and same-transaction audit (SERVICE_PAYMENT_SELF_VERIFICATION); implementation also applies exception to rejection.
- Customer payment experience explicitly clarified: make payment, provide proof, await manual confirmation. Backend allocation/reconciliation complexity must not be exposed to customers. Secure website proof upload is a proposed implementation, not yet designed or approved in detail; confirm channel, private storage/access, scoped authorization, validation, retention, rate limits and duplicate handling before schema changes. Proof is untrusted evidence, not verified funds; staff verify against actual bank records. Earlier general document-upload deferral remains unless explicitly revised.

### Database foundation (22.4)
Eight new tables: service_categories, service_catalog, service_requests, service_request_notes, quotations, quotation_items, service_payments, service_payment_allocations. RLS enabled and direct table privileges denied for anon, authenticated, service_role and bynatek_enquiry_gateway. Private security-definer helpers use restricted search paths. Controlled RPCs/projections and public gateway integration are next, not implemented by this milestone. Shared customer identity advisory lock (20261130,20) precedes service lock (20261209,22); read committed required by integrity helper. Deferred reconciliation guards commercial state and ledger balances. Private transaction-scoped merge context permits controlled identity transfer only; original/reversal composite FK preserved.

### Verification evidence
User-reported SQL/terminal results: 183 structural/preflight checks; Batch A 18 behavioural + 8 cleanup; Batch B 18 behavioural + 9 cleanup; Batch C 14 behavioural + 10 cleanup; 88 simulated single-role permission assertions; 224 effective table privilege assertions; 10 structural regression checks; 4 independent-session advisory lock assertions. Total 586 accepted historical assertions, not independent security guarantees. Superseded failed runs excluded. Batch B initial lowercase payment-reference fixture corrected; Batch C invalid free-text merge reason corrected to verified_administrative_duplicate; regression checks corrected for table names, function signature and whitespace. All corrected tests passed. Cleanup counts zero for service records, synthetic service customers, merge context and tested audit filters (audit filter not exclusive run identifier). No real funds involved.
- Batch A: request state, customer linkage, quotation totals/items, issue/acceptance, immutability, initial payment and notes.
- Batch B: pending/verified payment restrictions, actor checks, independent verification and audited admin exception, allocation/reversal caps, hold/resume, completion and settlement closure.
- Batch C: obligations, archive/deactivation denial, unrelated department allowed, missing membership denial, rejected merge unchanged, finance denial, stale timestamp denial, populated merge preserving payment/reversal/quotation/allocation, audit and context cleanup.
- Structural regression: eight Academy tables retain RLS, lifecycle helper and locks exist, six customer guards enabled, four customer tables retain RLS, shared lock key confirmed. Existing Academy fixture balances not reverified in Step 22.4.
- SQL Editor concurrency attempts inconclusive; Node postgres@4.2.0 test using existing restricted gateway and TLS returned four PASS, distinct backend PIDs 1641531 and 1641533, lock unavailable during competing transaction and available after release. Tests underlying advisory lock directly, not full operational RPC concurrency. Temporary script removed (not in final Git inventory). No privilege elevation or new dependency.
- Commit/push confirmed by user; line-ending warnings did not block commit. No independent live Git/database inspection or byte-for-byte comparison of committed migrations. No new application build claimed for database-only milestone.

### Outstanding gates and next action
Retain all earlier Step 20/21 pre-launch gates. Still required: operational RPC authorization and locking before row mutation, real authenticated DB/HTTP enforcement, multi-role/inactive/unknown-role tests, populated Academy financial and lifecycle regression, concurrent financial mutations and merge interactions, quotation revision/expiry and additional lifecycle edge cases, audit/reconciliation, public gateway and proof security, hosted deployment and synthetic cleanup. Structural checks do not prove runtime security. No launch approval.

Read all three documents and inspect actual migration/source files before Step 22.5. Start with 22.5.1 controlled RPC and projection design/implementation in related batches, beginning with catalogue and request operations; preserve existing customer/Academy contracts and restricted gateway. Continue quotation/delivery and finance RPCs, then TypeScript validation/server actions and targeted verification. Exact substep grouping is proposed; preserve established top-level numbering. Do not repeat applied migrations 001–017; new migrations begin 018 after checking inventory. Keep Windows PowerShell, exact paths, official branding, readable responsive admin standards and MVP-first approach. Pause only for genuine decisions or local execution/verification. Update permanent documents at milestones.

### Remaining Step 22 roadmap
- 22.1 Requirements and permission design — complete.
- 22.2 Existing implementation inspection — complete.
- 22.3 Database schema and relationship design — complete.
- 22.4 Database foundation implementation and verification — complete within tested scope; committed 73ab4fe.
- 22.5 Server-side operational functionality — next.
- 22.6 Administrative interfaces — pending.
- 22.7 Public service interfaces and approved payment proof workflow — pending.
- 22.8 Final verification and documentation — pending.
- Step 23 Find an Expert, Step 24 finance consolidation, Step 25 resources — unchanged.

---

## Historical documentation (through 8 December 2026)

## Current authoritative checkpoint — Step 21 complete (8 December 2026)

**Baseline: `49ae6e3` (HEAD -> main, origin/main), commit “Complete Step 21 Academy Management System”; working tree clean and remote synchronised, confirmed by user terminal output. Next: Step 22 — Professional Services Management System, beginning with requirements and permission design (proposed 22.1).** Step 21 is complete within agreed local MVP scope, not approved for live deployment. This checkpoint supersedes all earlier current-status and next-step statements below. Historical records are retained.

### Completion and evidence
- 21.7.1–2: existing public architecture inspected; dynamic available-course catalogue using controlled anonymous RPC, published courses and active categories, open public cohorts, registration window and capacity checks. 16 checks reported passed.
- 21.7.3: course/cohort details, registration form, individual/guardian conditional fields, invalid cohort handling, corporate enquiry path. 15 checks reported passed.
- 21.7.4–5: secure public registration via existing restricted enquiry gateway; separate public RPC, server validation, origin/content-type checks, Turnstile, honeypot, persistent rate limits, payload limits and idempotency. Pending public_form records remain unlinked until staff review; consent and audit evidence recorded. No automatic customer creation, seat reservation, payment or enrolment. 20 implementation checks initially reported passed; persistence subsequently corrected and verified. Security checks included HTTP 403/415/400/429, eight SQL privilege assertions and zero persisted security-test registrations. Missing-consent HTTP tests did not isolate rejection reason from CAPTCHA. No claim of exhaustive security coverage.
- 21.8.1: user SQL output confirms three approved registrations, all linked to canonical customers and participants, all privacy acknowledgements recorded, guardian consent recorded only for guardian-assisted registration. Two public creation audit records confirmed with null actor. Public learner enrolment initially pending; user subsequently confirmed both enrolments confirmed and production smoke checks passed. Guardian registration approved without enrolment. Manual payment verification/allocation workflow exercised; no real funds involved.
- 21.8.1F: migration 028 and readable record projections, compact references, grouped names/course details, readable dropdowns and statuses; 18 checks reported passed. 21.8.1F.6 shared responsive directory layout, mobile cards, visible financial amounts, category slug removed from list, full references retained on hover, existing links and permissions preserved; 16 checks reported passed. Courses transient 404 resolved by clearing .next; cause not proven. Detailed forms not comprehensively visually reviewed; advanced reversal selection remains deferred.
- 21.8.2: Next.js 16.4.6 production build passed (compile 21.0s, TypeScript 25.3s, page data 4.0s, static generation 36/36 in 2.0s). All nine admin Academy routes, two public Academy routes, registration API and existing customer routes present. User supplied 20/20 production runtime PASS results covering public pages/forms, admin login, all directories, registration/enrolment persistence, financial summaries, responsiveness, finance and unrelated-role restrictions, logout and unauthenticated denial. Local production smoke checks did not submit a new registration. Build does not prove security.
- 21.8.3: commit and push confirmed at 49ae6e3, clean tree. 21.8.4: these updated documents prepared; user must replace project sources. No direct live repository inspection or independent verification of every reported browser check; final commit diff/stat not supplied. Avoid presenting historical cumulative test counts as unique or exhaustive coverage.

### Current data and architecture
Eight Academy tables retained; 28 Academy migrations reported applied. Existing canonical Customer Management identity, staff-only authentication, server-side RBAC/RLS, Option B customer lifecycle, manual payment recording/verification/allocation and official branding retained. Public gateway uses restricted RPC rather than direct table access or service-role bypass. Synthetic fixtures remain: Academy Public Test Learner confirmed, agreed NGN 30000, net paid 15000, outstanding 15000, initial shortfall 0 (financial summary checked by user); Academy Verification Learner confirmed, agreed 30000, net paid 25000, outstanding 5000, initial shortfall 0 previously verified; Academy Test Guardian approved with linked minor participant, no enrolment. Five synthetic staff accounts remain. Do not duplicate fixtures or delete them without an approved cleanup/reconciliation plan.

### Permanent administration interface standard
Use meaningful names before technical identifiers; keep UUIDs internal, compact long business references without changing stored values or link targets, retain full references in accessible details (hover alone is insufficient for touch/keyboard users; improve where necessary). Group related information, use human-readable statuses and labels, consistent currency and Lagos/WAT date formatting, responsive tables/cards, visible financial values and actions, shared components, and preserve official logo and blue/cyan palette. Never expose restricted participant/customer information to finance-only or unrelated roles. Inspect existing source before modifying; no significant architectural/business change without approval.

### Outstanding pre-launch gates (not waived by MVP completion)
Retain all earlier Step 20/21 security and operational gates: real hosted public submission, trusted client IP handling (fail closed if absent), gateway/TLS/hosting compatibility and credential rotation, rate-limit success/contact/day and idempotency/concurrency/expiry tests, real authenticated database-role and HTTP enforcement, exhaustive role/multi-role mutation matrix as appropriate, concurrent capacity and financial integrity, advanced discount/instalment/reversal/waiver/reservation scenarios, isolated customer lifecycle obligations, payment reconciliation, backup/restore, staff MFA/login throttling/last-admin protection, audit automation, legal/privacy/safeguarding/retention/deletion review, synthetic data/account cleanup and deployment acceptance. No exhaustive secret scan or final cleanup counts. Advanced dashboard aggregates, search/filter, capacity summaries, reversal selection and detailed form UX deferred. Finance-only verification/allocation mutations not independently browser-tested. No launch approval.

### Next checkpoint — Step 22
Read all three permanent documents, then inspect existing Professional Services public page, conditional enquiry forms, customer/enquiry schema, staff permissions and navigation, existing migrations and service workflow. Preserve established roadmap scope: service_catalog, service_requests, quotations (proposed entities, not yet implemented), quote on request, remote/onsite delivery, smart conditional requests; integrate canonical Customer Management identity. Agree requirements, status transitions, permissions, data access, quotation/payment boundaries and customer lifecycle implications before writing code or migrations. Use Windows PowerShell, exact paths, consolidated incremental tests, complete replacement files where appropriate. Do not restart Step 21 or introduce separate customer identity. Proposed 22.1 numbering subject to existing approved plan. User approved MVP-first approach; continue directly when next work is assistant-owned, pause for genuine decisions or local verification.

### Step 21.7–21.8 implementation package inventory
Paths below verified from delivered ZIP packages (not independently compared with final Git commit):
- `app/(public)/academy/[cohortId]/page.tsx`
- `app/(public)/academy/page.tsx`
- `app/admin/(protected)/academy/allocations/page.tsx`
- `app/admin/(protected)/academy/categories/page.tsx`
- `app/admin/(protected)/academy/cohorts/page.tsx`
- `app/admin/(protected)/academy/courses/page.tsx`
- `app/admin/(protected)/academy/enrollments/page.tsx`
- `app/admin/(protected)/academy/participants/page.tsx`
- `app/admin/(protected)/academy/payments/page.tsx`
- `app/admin/(protected)/academy/registrations/page.tsx`
- `app/api/academy/register/route.ts`
- `components/academy/PublicCourseCard.tsx`
- `components/academy/RegistrationPreview.tsx`
- `components/admin/academy/EnrollmentEditor.tsx`
- `components/admin/academy/PaymentEditor.tsx`
- `components/admin/academy/PeopleEditor.tsx`
- `components/admin/academy/RecordDirectory.tsx`
- `components/admin/academy/RecordPresentation.tsx`
- `lib/academy/display.ts`
- `lib/academy/public-registration-validation.ts`
- `lib/academy/public.ts`
- `lib/academy/reads.ts`
- `supabase/migrations/20261206002600_academy_public_catalogue.sql`
- `supabase/migrations/20261207002700_academy_public_registration.sql`
- `supabase/migrations/20261208002800_academy_readable_records.sql`

---

## Step 21.6 checkpoint — 6 December 2026

**Current baseline: `156526e` (main and origin/main), clean working tree. Step 21.6 completed within MVP scope. Next: Step 21.7.1 public Academy source inspection.** Step 21 remains open. User approved MVP-first delivery and continuing Step 21 in the same conversation.

### Implementation and evidence
- 21.6.1–2: source inspection, protected Academy workspace, navigation and dashboard integration; nine administration routes.
- 21.6.3–6: catalogue/cohort, participant/registration, enrolment/reservation and payment/verification/allocation/reversal interfaces. Migrations `20261205002400_academy_cohort_read_projection.sql` and `20261206002500_academy_enrollment_read_projection.sql` applied. Eight Academy tables, 25 Academy migrations, 24 mutation RPCs, ten read RPCs, 24 Server Actions. Existing canonical customer identity, RBAC and Option B lifecycle retained.
- 21.6.7.1: Lagos/WAT date-time presentation and native inputs, unchanged timestamp precision preserved. 21.6.7.2: 18 interface checks including 390px mobile passed.
- 21.6.7.3A–D: five synthetic staff accounts provisioned; user reported 67/67 browser checks passed. 21.6.7.3E multi-role exercise deferred. 21.6.7.3F eight RPC permission checks passed under simulated JWT claims in SQL Editor, not actual authenticated database role or HTTP enforcement.
- 21.6.7.4: ten customer lifecycle checks passed: archive and Academy department deactivation rejected for confirmed enrolment with outstanding obligation; records unchanged.
- 21.6.8: TypeScript and Git whitespace checks passed (normal LF/CRLF warnings). Next.js 16.4.6 build compiled in 10.7s, TypeScript 11.3s, page generation 36/36; nine dynamic Academy routes. User reported 8/8 production smoke checks passed. Commit `156526e`, 22 files changed, 496 insertions, 5 deletions, 18 new files; push and clean tree confirmed.
- Cumulative reported Academy verification items: 522 (historical checks, not independent security coverage). No live deployment or launch approval.

### Changed files
Nine `app/admin/(protected)/academy/` page.tsx files (overview, categories, courses, cohorts, participants, registrations, enrollments, payments, allocations); six `components/admin/academy/` files (CatalogueEditor, EnrollmentEditor, ManagementForm, PaymentEditor, PeopleEditor, RecordDirectory); `lib/admin/date-time.ts`; modified `lib/academy/reads.ts`, `lib/admin/dashboard.ts`, `lib/admin/navigation.ts`, `supabase/tests/academy_server_runtime_verification.sql`; two migrations above.

### MVP policy and outstanding gates
User approved MVP-first strategy across project: essential workflows and critical security first, consolidated verification, advanced features/tests deferred rather than marked passed. Defer exhaustive multi-role/role mutation matrix, advanced discounts, instalments, reversal scenarios, analytics, search/filter refinements and exhaustive reservation concurrency testing; concurrency integrity must be verified before enabling workflows where simultaneous requests could violate capacity or financial integrity. Retain mandatory public submission security, real database-role and HTTP boundary checks, payment reconciliation, deployment/backup/legal/privacy/safeguarding gates from earlier sections. Synthetic staff accounts and Academy records remain; remove/deactivate test accounts and reconcile/clean fixtures before launch with explicit approval. Existing synthetic enrolment confirmed, fee NGN 30000, net paid 25000, outstanding 5000, initial shortfall 0. No evidence multi-role fixture/payment was executed; verify before relying on its absence. No exhaustive secret scan. Customer lifecycle test does not isolate all obligation types. Standalone finance verification/allocation mutations not independently browser-tested. Do not treat MVP deferral as launch approval.

### Next work (proposed detailed numbering)
21.7.1 inspect existing public Academy page, catalogue/cohort schema, public enquiry gateway and customer registration integration; 21.7.2 dynamic public catalogue; 21.7.3 course details and registration form; 21.7.4 secure registration integration using canonical customer identity and existing review workflow; 21.7.5 consolidated verification. 21.8 end-to-end verification, production build, Git and documentation; then Step 22 Professional Services. Preserve official branding, manual payment, staff-only auth, RLS, no direct public table writes or privileged bypass. Obtain approval for significant business/security architecture decisions. Existing public page is a static placeholder; staff registration RPC explicitly rejects public_form. Do not expose it to anonymous users.

---


## Historical Academy checkpoint — Step 21.5 (superseded) (5 December 2026)

**Baseline: `752b696` (main and origin/main), clean working tree. Next proposed checkpoint: Step 21.6 — Academy administration interface.** User confirmed commit and push. Step 21.5 completed within its implemented and tested scope; Step 21 as a whole remains incomplete. Earlier checkpoints below are historical.

### Implementation record

- 21.5.1: inspected exported repository source and existing migrations.
- 21.5.2: aligned application permissions with migration 010; added Academy types, constants, validation and 16 existing mutation RPC wrappers.
- 21.5.3: migration `20261205002100_academy_read_operations.sql` adds eight controlled read RPCs and pagination (default 25, maximum 100), explicit projections and UUID retrieval.
- 21.5.4: 16 catalogue, cohort, participant and registration Server Actions.
- 21.5.5A: migration `20261205002200_academy_enrollment_operations.sql` adds create, reserve, release and transition enrolment RPCs.
- 21.5.5B: migration `20261205002300_academy_payment_operations.sql` adds record, verify, allocate and reverse payment RPCs and two financial summary RPCs.
- 21.5.5C: ten financial RPC wrappers and eight financial Server Actions.
- 21.5.6: consolidated structural, build, repository and targeted SQL runtime verification passed.
- 21.5.7: commit and push confirmed; updated handover documents prepared, replacement of Project sources pending.

Total Academy inventory: 23 applied migrations, eight existing tables, 24 mutation RPCs, ten read RPCs and 24 Server Actions. No new customer identity system, service-role bypass or change to approved Option B policy. Existing fee agreements remain immutable; manual payment recording is distinct from verification and allocation. Technical choices include explicit reservations, ENR-/PAY-/REV- references, decimal-string financial inputs, explicit reversal allocations and duplicate submission rejection. These implementation choices were not separately approved as business policies.

### Files changed

Modified: `lib/auth/types.ts`, `lib/auth/permissions.ts`.

Created: `lib/academy/constants.ts`, `lib/academy/types.ts`, `lib/academy/validation.ts`, `lib/academy/server.ts`, `lib/academy/reads.ts`, `lib/academy/finance.ts`, `app/admin/(protected)/academy/actions.ts`, `app/admin/(protected)/academy/finance-actions.ts`, the three migrations listed above, and `supabase/tests/academy_server_runtime_verification.sql` (14 files expected in total; final commit stat not supplied).

### Verification evidence

User confirmed all incremental TypeScript checks passed. Consolidated SQL: 18/18 new RPCs, 90/90 structural assertions (existence, security definer, authenticated grant, anon denial, service_role denial). Earlier 32 read assertions included in these 90, not counted again. Targeted runtime SQL: 27/27 passed, zero failed. Cumulative Academy count 294 = 177 historical + 90 structural + 27 runtime; not an exhaustive regression suite. Initial synthetic cohort fixture failed `course_cohorts_full_payment_valid`; corrected minimum initial payment from 0 to 100 for fee 100 with instalments disabled. No production constraint changed. Script uses simulated JWT claims and transaction rollback; final cleanup counts not independently confirmed. Runtime checks include reads, enrolment, reservation/release, payment verification/allocation, partial reversal, confirmation, nonstaff denial and audit attribution.

Production build Next.js 16.4.6 passed: compilation 7.2s, TypeScript 5.4s, page data 3.8s, static generation 27/27 in 1230ms. No `/admin/academy` page yet; Server Actions alone do not create a route. Git diff check reported only Windows LF/CRLF warnings; expected untracked inventory and ignored `.env.local` confirmed. No exhaustive secret audit or browser-level Academy runtime test. Commit `752b696` confirmed synced and clean.

### Outstanding work and mandatory launch gates

Retain all Step 20 and Step 21.4 gates. Full six-role matrix and real authenticated sessions; concurrent transactions/advisory locks; exhaustive discount, immutable fee and reservation extension tests; active enrolment and financial obligation scenarios including reversals, cancellation/waiver, pending verification; customer lifecycle regression; final synthetic cleanup counts; end-to-end Server Actions and interfaces. Public course retrieval, search filters, dashboard aggregates, capacity summaries and public registration integration remain outstanding. No launch approval implied.

### Next implementation

Proposed Step 21.6 — Academy administration interface, starting with inspection of existing admin navigation, dashboard, customer interface components, Academy read/action files and permissions. Establish protected Academy landing page and permission-aware navigation, then catalogue/category/cohort management, participant/registration workflows and enrolment/payment interfaces in consolidated batches. Confirm exact substep numbering against any earlier approved plan before implementation. Preserve official branding, existing customer identity, staff authentication, RBAC, RLS and manual payment policy. Do not repeat completed requirements or migrations. Obtain approval for significant design or business changes. Use Windows PowerShell and downloadable complete files where appropriate. Verify actual browser workflows before declaring interfaces complete.

---

## Historical roadmap records (superseded where indicated)

Checkpoint: 5 December 2026. See current Academy checkpoint below; earlier records retained. Existing numbering preserved where established; later substeps are proposals, not completed work.

  --------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------
  Step                    Milestone                                                        Status
  ----------------------- ---------------------------------------------------------------- ---------------------------------------------------------------------------------------------
  1--17                   Business requirements, architecture, branding, public frontend   Prior work; exact historical substep numbering not reconstructed

  18                      Supabase setup and connection test                               Confirmed successful

  19.3--19.5              Remove test route/table, restrict signup, migration directory    Instructed; test route absent from build; settings/table removal not independently verified

  19.6                    Administration foundation migration                              Implemented per user progression

  19.7                    First Super Admin                                                Working login and role confirmed

  19.8                    Administrator login and protected routes                         Completed, pushed

  19.9                    Session management                                               Completed; practical session continuity passed

  19.10                   Reusable RBAC                                                    Completed; restricted-role denial passed

  19.11                   Full administrator dashboard and logout                          Completed

  19.12                   Security, session, accessibility tests and cleanup               Completed; scoped verification

  19.13.1--19.13.4        Final inspection, build, runtime tests and Git sync              Completed

  19.13.5--19.13.8        Documentation and handover                                       Documents prepared; upload pending

  20                      Customer management                                              Completed within agreed scope

  21                      Academy backend                                                  In progress — 21.5 complete; proposed 21.6 next

  22                      Professional Services and IT Solutions                           Pending

  23                      Expert matching                                                  Pending

  24                      Financial management                                             Pending

  25                      Resources and content management                                 Pending
  --------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------

## Historical Step 20 proposed starting sequence (completed; superseded below)

-   Review current code and agree customer/contact enquiry requirements and role access before migration. Customer permission currently a temporary staff.manage placeholder.
-   Design data model, validation, duplicate handling, retention and RLS. No customer tables exist yet.
-   Implement incrementally, test permissions and workflows, run production build and runtime tests, commit/push and update documents. Exact substep numbering to be agreed.

## Subsequent module scope (Step 20 implemented; Steps 21–25 proposed)

-   Step 20: customers, customer_departments, contact_enquiries, customer_registration_requests and rate-limit infrastructure implemented.
-   Step 21: course_categories, courses, course_enrollments. Available courses, registration, manual payment status, staff management.
-   Step 22: service_catalog, service_requests, quotations. Conditional request forms, remote/onsite delivery, quote and status workflow.
-   Step 23: expert_applications, expert_profiles, expert_requests, expert_engagements. Managed matching, vetting, safeguarding, consent and engagement workflow. No public directory.
-   Step 24: payments, professional_payouts. Bank reconciliation, commission and payout rules, auditability. Legal review before holding customer funds. No gateway initially.
-   Step 25: blog_categories, blog_posts. Admin-only publishing, drafts, SEO, category and article routes.

## After core modules (numbering not yet assigned)

Public form integration and homepage refinement; legal and operational policies; security hardening (MFA, rate limiting, last-admin protection, audit logging, RLS tests); accessibility and responsive testing; backup and recovery; deployment compatibility and hosting/domain decision; launch acceptance tests. Do not launch with unverified payment or safeguarding workflows.

## Definition of done per milestone

Migration reviewed and applied where needed; permissions and RLS tested; actual functionality tested; production build passes; staged files reviewed for secrets; Git commit/push confirmed; status and roadmap updated. Record untested items separately rather than marking them passed.


## Step 20 actual completion record

| Substep | Outcome |
|---|---|
| 20.1 | Requirements and permission design approved |
| 20.2 | Existing implementation inspected |
| 20.3 | Database schema and relationship design approved |
| 20.4 | Migration/RLS implemented; 497 historical checks passed across suites |
| 20.5 | Server-side functionality implemented |
| 20.6 | Admin customer interface implemented and workflows tested |
| 20.7 | Contact form and enquiry management implemented |
| 20.8 | Scoped functional/security verification, refinements and cleanup completed |
| 20.9 | Production build 27/27 and local runtime 13/13 passed |
| 20.10 | Git synced at d6e48b9; updated documents prepared, user upload pending |

Deferred with approval: concurrency, successful per-contact limits, independent CAPTCHA verification and production trusted IP handling. Track these as launch gates, not passed tests. Other production gates remain as above.

## Historical Step 21 next checkpoint (superseded)

21.1 — Academy Management System requirements and permission design. Confirm course/category/cohort model, enrolment lifecycle, existing customer linkage, available course publication, manual payment verification boundary, staff permissions, RLS and safeguarding. Further substeps to be agreed; do not start migrations before approval. Steps 22–25 retain established numbering. Later launch-phase numbering remains unapproved.


## Academy checkpoint — 5 December 2026

Step 21.4 database foundation completed within implemented and tested scope. Commit `030420c` on main and origin/main, clean working tree, confirmed by user. 22 new files, 5,634 insertions. Twenty Academy migrations (20261203000100–20261203002000) applied; 157 structural and 20 functional/security checks passed (177 historical checks total). No Academy application build or production runtime verification yet.

- Migrations 001–009: catalogue, cohorts, category seed, participants, registrations, enrollments, payments, allocations, capacity. Eight Academy tables; six seeded categories.
- 010–014: security helpers, integrity protection, RLS/audit, integrity and workflow refinements. Preserve canonical customer identity, existing staff auth and departmental scope; direct Academy table access denied to restricted roles; controlled RPCs and audit.
- 015–018: category, course, cohort and participant mutation RPCs. 019: registration create, customer/participant linkage and status transition. 020: customer integration and Option B lifecycle guard. Existing customer archive and department deactivation operations coordinated with Academy integrity lock.
- Option B approved: block customer archival and Academy department deactivation while unresolved registrations, active enrolments or outstanding financial obligations exist. Current implementation also conservatively blocks pending payment verification and historical fee shortfalls; cancellation/waiver treatment needs verification. Guardian consent evidence and submitted registration evidence protected; no separate customer identity system.
- Committed tests: `supabase/tests/academy_registration_integration_verification.sql` (13/13), `supabase/tests/academy_functional_verification.sql` (20/20). Earlier structural checks 144/144. Temporary migration export excluded; .env.local ignored. No exhaustive secret scan or final synthetic-record count confirmed for this checkpoint.

### Deferred mandatory pre-launch verification
Active enrolment and financial obligations (including reversals, cancellation/waiver and pending verification), extended six-role permission matrix, simultaneous transactions/advisory locking, customer lifecycle regression and final synthetic data cleanup. Deferred by user agreement to maintain development momentum; not marked passed. Existing Step 20 launch gates remain applicable.

### Next implementation checkpoint
Step 21.5 — Academy server-side functionality (continuation label; detailed substeps to be reconciled with prior approved plan). Inspect actual migrations and existing customer/auth/server utilities first. Identify missing controlled read RPCs and enrolment/payment operations before wiring corresponding interfaces; do not bypass RLS with privileged credentials. Implement TypeScript types, validation, RPC integration and server actions in related batches, then administration catalogue/cohort interfaces, participant/registration workflows, enrolment/payment workflows and public Academy integration. Preserve established branding, architecture and numbering. Consolidate targeted tests per meaningful milestone; perform end-to-end and production build checks before launch. No further repetition of unchanged database checks required now. Step 21 as a whole is not complete.
