BEGIN;
CREATE TABLE private.enquiry_rate_events (
 id bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
 kind text NOT NULL CHECK (kind IN ('ip','contact')),
 digest text NOT NULL CHECK (digest ~ '^[0-9a-f]{64}$'),
 created_at timestamptz NOT NULL DEFAULT clock_timestamp()
);
ALTER TABLE private.enquiry_rate_events ENABLE ROW LEVEL SECURITY;
REVOKE ALL ON private.enquiry_rate_events FROM PUBLIC, anon, authenticated, service_role, bynatek_enquiry_gateway;
CREATE INDEX enquiry_rate_events_lookup ON private.enquiry_rate_events(kind,digest,created_at);
CREATE INDEX enquiry_rate_events_expiry ON private.enquiry_rate_events(created_at);
CREATE FUNCTION public.reserve_enquiry_attempt(p_digest text) RETURNS boolean
LANGUAGE plpgsql SECURITY DEFINER SET search_path = '' AS $$
BEGIN
 IF session_user <> 'bynatek_enquiry_gateway' THEN RAISE EXCEPTION 'Denied' USING ERRCODE='42501'; END IF;
 IF p_digest IS NULL OR p_digest !~ '^[0-9a-f]{64}$' THEN RAISE EXCEPTION 'Invalid digest' USING ERRCODE='22023'; END IF;
 PERFORM pg_catalog.pg_advisory_xact_lock(20261201,71);
 DELETE FROM private.enquiry_rate_events WHERE created_at < clock_timestamp() - interval '24 hours';
 IF (SELECT count(*) FROM private.enquiry_rate_events WHERE kind='ip' AND digest=p_digest AND created_at >= clock_timestamp()-interval '15 minutes') >= 5 OR
 (SELECT count(*) FROM private.enquiry_rate_events WHERE kind='ip' AND digest=p_digest) >= 20 THEN RETURN false; END IF;
 INSERT INTO private.enquiry_rate_events(kind,digest) VALUES ('ip',p_digest);
 RETURN true;
END; $$;
CREATE FUNCTION public.submit_rate_limited_enquiry(p_submission_id uuid,p_full_name text,p_category text,p_subject text,p_message text,p_privacy_notice_version text,p_privacy_acknowledged boolean,p_email text,p_phone text,p_email_digest text,p_phone_digest text) RETURNS boolean
LANGUAGE plpgsql SECURITY DEFINER SET search_path = '' AS $$
BEGIN
 IF session_user <> 'bynatek_enquiry_gateway' THEN RAISE EXCEPTION 'Denied' USING ERRCODE='42501'; END IF;
 IF (p_email IS NOT NULL) <> (p_email_digest IS NOT NULL) OR (p_phone IS NOT NULL) <> (p_phone_digest IS NOT NULL) OR (p_email_digest IS NULL AND p_phone_digest IS NULL) OR (p_email_digest IS NOT NULL AND p_email_digest !~ '^[0-9a-f]{64}$') OR (p_phone_digest IS NOT NULL AND p_phone_digest !~ '^[0-9a-f]{64}$') THEN RAISE EXCEPTION 'Invalid digest' USING ERRCODE='22023'; END IF;
 PERFORM pg_catalog.pg_advisory_xact_lock(20261201,71);
 IF EXISTS (SELECT 1 FROM public.contact_enquiries WHERE submission_id=p_submission_id) THEN RETURN true; END IF;
 IF EXISTS (SELECT 1 FROM private.enquiry_rate_events WHERE kind='contact' AND digest IN (p_email_digest,p_phone_digest) AND created_at >= clock_timestamp()-interval '1 hour' GROUP BY digest HAVING count(*) >= 3) THEN RETURN false; END IF;
 PERFORM public.submit_contact_enquiry(p_submission_id,p_full_name,p_category,p_subject,p_message,p_privacy_notice_version,p_privacy_acknowledged,p_email,p_phone);
 INSERT INTO private.enquiry_rate_events(kind,digest) SELECT 'contact',d FROM (SELECT DISTINCT unnest(ARRAY[p_email_digest,p_phone_digest]) AS d) x WHERE d IS NOT NULL;
 RETURN true;
END; $$;
REVOKE ALL ON FUNCTION public.reserve_enquiry_attempt(text), public.submit_rate_limited_enquiry(uuid,text,text,text,text,text,boolean,text,text,text,text) FROM PUBLIC, anon, authenticated, service_role, bynatek_enquiry_gateway;
GRANT EXECUTE ON FUNCTION public.reserve_enquiry_attempt(text), public.submit_rate_limited_enquiry(uuid,text,text,text,text,text,boolean,text,text,text,text) TO bynatek_enquiry_gateway;
REVOKE EXECUTE ON FUNCTION public.submit_contact_enquiry(uuid,text,text,text,text,text,boolean,text,text) FROM bynatek_enquiry_gateway;
COMMIT;
