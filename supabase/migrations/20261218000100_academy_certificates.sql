BEGIN;

CREATE TABLE private.academy_certificates (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  certificate_id text NOT NULL UNIQUE CHECK (certificate_id ~ '^BDL-[A-Z0-9]+(-[A-Z0-9]+)+$' AND length(certificate_id) <= 80),
  recipient_name text NOT NULL CHECK (length(btrim(recipient_name)) BETWEEN 1 AND 150),
  programme text NOT NULL CHECK (length(btrim(programme)) BETWEEN 1 AND 200),
  register_date date NOT NULL,
  issue_date date,
  status text NOT NULL DEFAULT 'pending' CHECK (status IN ('pending','issued','revoked')),
  created_by uuid REFERENCES auth.users(id) ON DELETE SET NULL,
  issued_by uuid REFERENCES auth.users(id) ON DELETE SET NULL,
  revoked_by uuid REFERENCES auth.users(id) ON DELETE SET NULL,
  revoked_at timestamptz,
  revocation_reason text,
  created_at timestamptz NOT NULL DEFAULT now(),
  CHECK (
    (status='pending' AND issue_date IS NULL AND revoked_at IS NULL AND revocation_reason IS NULL) OR
    (status='issued' AND issue_date IS NOT NULL AND revoked_at IS NULL AND revocation_reason IS NULL) OR
    (status='revoked' AND revoked_at IS NOT NULL AND length(btrim(revocation_reason)) BETWEEN 1 AND 500 AND revocation_reason IS NOT NULL)
  )
);

ALTER TABLE private.academy_certificates ENABLE ROW LEVEL SECURITY;
CREATE POLICY certificate_deny_direct ON private.academy_certificates AS RESTRICTIVE FOR ALL TO PUBLIC USING (false) WITH CHECK (false);
REVOKE ALL ON private.academy_certificates FROM PUBLIC, anon, authenticated, service_role, bynatek_enquiry_gateway;

CREATE FUNCTION private.require_certificate_manager() RETURNS void
LANGUAGE plpgsql SECURITY DEFINER SET search_path='' AS $$
BEGIN
  PERFORM private.require_academy_permission('academy.manage');
END $$;
REVOKE ALL ON FUNCTION private.require_certificate_manager() FROM PUBLIC, anon, authenticated, service_role, bynatek_enquiry_gateway;

CREATE FUNCTION public.list_academy_certificates(p_search text DEFAULT '', p_offset integer DEFAULT 0)
RETURNS TABLE (certificate_id text, recipient_name text, programme text, register_date date, issue_date date, status text)
LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path='' AS $$
BEGIN
  PERFORM private.require_certificate_manager();
  IF p_offset IS NULL OR p_offset < 0 OR length(coalesce(p_search,'')) > 150 THEN RAISE EXCEPTION 'Invalid search' USING ERRCODE='22023'; END IF;
  RETURN QUERY SELECT c.certificate_id,c.recipient_name,c.programme,c.register_date,c.issue_date,c.status
  FROM private.academy_certificates c
  WHERE strpos(lower(c.certificate_id),lower(coalesce(p_search,''))) > 0
     OR strpos(lower(c.recipient_name),lower(coalesce(p_search,''))) > 0
     OR strpos(lower(c.programme),lower(coalesce(p_search,''))) > 0
  ORDER BY c.certificate_id LIMIT 51 OFFSET p_offset;
END $$;

CREATE FUNCTION public.import_academy_certificates(p_rows jsonb) RETURNS integer
LANGUAGE plpgsql SECURITY DEFINER SET search_path='' AS $$
DECLARE
  r record;
  existing private.academy_certificates%ROWTYPE;
  new_id uuid;
  inserted integer := 0;
BEGIN
  PERFORM private.require_certificate_manager();
  IF p_rows IS NULL OR jsonb_typeof(p_rows) <> 'array' OR jsonb_array_length(p_rows) NOT BETWEEN 1 AND 250 THEN
    RAISE EXCEPTION 'Invalid register' USING ERRCODE='22023';
  END IF;
  IF (SELECT count(DISTINCT upper(btrim(x.certificate_id))) FROM jsonb_to_recordset(p_rows) AS x(certificate_id text)) <> jsonb_array_length(p_rows) THEN
    RAISE EXCEPTION 'Duplicate or missing certificate ID' USING ERRCODE='22023';
  END IF;
  FOR r IN SELECT upper(btrim(x.certificate_id)) AS certificate_id,btrim(x.recipient_name) AS recipient_name,btrim(x.programme) AS programme,x.register_date
    FROM jsonb_to_recordset(p_rows) AS x(certificate_id text,recipient_name text,programme text,register_date date)
    ORDER BY upper(btrim(x.certificate_id))
  LOOP
    new_id := NULL;
    INSERT INTO private.academy_certificates(certificate_id,recipient_name,programme,register_date,created_by)
    VALUES(r.certificate_id,r.recipient_name,r.programme,r.register_date,auth.uid())
    ON CONFLICT (certificate_id) DO NOTHING RETURNING id INTO new_id;
    IF new_id IS NOT NULL THEN
      INSERT INTO public.audit_logs(actor_id,action,entity_type,entity_id,details)
      VALUES(auth.uid(),'academy.certificate.registered','academy_certificate',new_id,jsonb_build_object('status','pending'));
      inserted := inserted + 1;
    ELSE
      SELECT * INTO existing FROM private.academy_certificates c WHERE c.certificate_id=r.certificate_id FOR UPDATE;
      IF existing.recipient_name IS DISTINCT FROM r.recipient_name OR existing.programme IS DISTINCT FROM r.programme OR existing.register_date IS DISTINCT FROM r.register_date THEN
        RAISE EXCEPTION 'Existing certificate conflicts with import' USING ERRCODE='23505';
      END IF;
    END IF;
  END LOOP;
  RETURN inserted;
END $$;

CREATE FUNCTION public.manage_academy_certificate(p_certificate_id text,p_action text,p_recipient_name text DEFAULT NULL,p_programme text DEFAULT NULL,p_issue_date date DEFAULT NULL,p_reason text DEFAULT NULL)
RETURNS void LANGUAGE plpgsql SECURITY DEFINER SET search_path='' AS $$
DECLARE c private.academy_certificates%ROWTYPE;
BEGIN
  PERFORM private.require_certificate_manager();
  SELECT * INTO c FROM private.academy_certificates WHERE certificate_id=upper(btrim(p_certificate_id)) FOR UPDATE;
  IF NOT FOUND THEN RAISE EXCEPTION 'Certificate not found' USING ERRCODE='22023'; END IF;
  IF p_action='correct' AND c.status='pending' THEN
    UPDATE private.academy_certificates SET recipient_name=btrim(p_recipient_name), programme=btrim(p_programme) WHERE id=c.id;
  ELSIF p_action='issue' AND c.status='pending' THEN
    IF p_issue_date IS NULL OR p_issue_date > (now() AT TIME ZONE 'Africa/Lagos')::date THEN RAISE EXCEPTION 'Invalid issue date' USING ERRCODE='22023'; END IF;
    UPDATE private.academy_certificates SET status='issued',issue_date=p_issue_date,issued_by=auth.uid() WHERE id=c.id;
  ELSIF p_action='revoke' AND c.status IN ('pending','issued') THEN
    UPDATE private.academy_certificates SET status='revoked',revoked_at=now(),revoked_by=auth.uid(),revocation_reason=btrim(p_reason) WHERE id=c.id;
  ELSE
    RAISE EXCEPTION 'Certificate status has changed or action is not allowed' USING ERRCODE='22023';
  END IF;
  INSERT INTO public.audit_logs(actor_id,action,entity_type,entity_id,details)
  VALUES(auth.uid(),'academy.certificate.'||p_action,'academy_certificate',c.id,jsonb_build_object('previous_status',c.status));
END $$;

CREATE FUNCTION public.verify_academy_certificate(p_certificate_id text,p_recipient_name text)
RETURNS TABLE (certificate_id text, recipient_name text, programme text, issue_date date)
LANGUAGE sql STABLE SECURITY DEFINER SET search_path='' AS $$
  SELECT c.certificate_id,c.recipient_name,c.programme,c.issue_date
  FROM private.academy_certificates c
  WHERE session_user='bynatek_enquiry_gateway'
    AND length(p_certificate_id) BETWEEN 1 AND 80
    AND length(p_recipient_name) BETWEEN 1 AND 150
    AND c.status='issued'
    AND c.certificate_id=upper(btrim(p_certificate_id))
    AND lower(regexp_replace(btrim(c.recipient_name),'[[:space:]]+',' ','g')) =
        lower(regexp_replace(btrim(p_recipient_name),'[[:space:]]+',' ','g'));
$$;

REVOKE ALL ON FUNCTION public.list_academy_certificates(text,integer), public.import_academy_certificates(jsonb), public.manage_academy_certificate(text,text,text,text,date,text), public.verify_academy_certificate(text,text)
FROM PUBLIC, anon, authenticated, service_role, bynatek_enquiry_gateway;
GRANT EXECUTE ON FUNCTION public.list_academy_certificates(text,integer), public.import_academy_certificates(jsonb), public.manage_academy_certificate(text,text,text,text,date,text) TO authenticated;
GRANT EXECUTE ON FUNCTION public.verify_academy_certificate(text,text) TO bynatek_enquiry_gateway;
NOTIFY pgrst, 'reload schema';
COMMIT;
