BEGIN;

CREATE FUNCTION public.issue_academy_certificates(p_rows jsonb, p_issue_date date)
RETURNS integer
LANGUAGE plpgsql SECURITY DEFINER SET search_path='' AS $$
DECLARE
  selected record;
  current_certificate private.academy_certificates%ROWTYPE;
  issued integer := 0;
BEGIN
  PERFORM private.require_certificate_manager();
  IF p_issue_date IS NULL OR p_issue_date > (now() AT TIME ZONE 'Africa/Lagos')::date
    OR p_rows IS NULL OR jsonb_typeof(p_rows) IS DISTINCT FROM 'array' THEN
    RAISE EXCEPTION 'Invalid bulk issuance details' USING ERRCODE='22023';
  END IF;
  IF jsonb_array_length(p_rows) NOT BETWEEN 1 AND 50 OR
    (SELECT count(DISTINCT x.certificate_id) FROM jsonb_to_recordset(p_rows) AS x(certificate_id text)) <> jsonb_array_length(p_rows) THEN
    RAISE EXCEPTION 'Select 1 to 50 distinct certificates' USING ERRCODE='22023';
  END IF;
  -- Acquire locks in certificate-ID order. All changes and audit events share this transaction.
  FOR selected IN SELECT * FROM jsonb_to_recordset(p_rows) AS x(certificate_id text,recipient_name text,programme text,register_date date) ORDER BY x.certificate_id
  LOOP
    SELECT * INTO current_certificate FROM private.academy_certificates c WHERE c.certificate_id=selected.certificate_id FOR UPDATE;
    IF NOT FOUND OR current_certificate.status <> 'pending'
      OR current_certificate.recipient_name IS DISTINCT FROM selected.recipient_name
      OR current_certificate.programme IS DISTINCT FROM selected.programme
      OR current_certificate.register_date IS DISTINCT FROM selected.register_date THEN
      RAISE EXCEPTION 'Certificate details or status changed; refresh the register' USING ERRCODE='22023';
    END IF;
    PERFORM public.manage_academy_certificate(selected.certificate_id,'issue',NULL,NULL,p_issue_date,NULL);
    issued := issued + 1;
  END LOOP;
  RETURN issued;
END $$;

REVOKE ALL ON FUNCTION public.issue_academy_certificates(jsonb,date) FROM PUBLIC, anon, authenticated, service_role, bynatek_enquiry_gateway;
GRANT EXECUTE ON FUNCTION public.issue_academy_certificates(jsonb,date) TO authenticated;
NOTIFY pgrst, 'reload schema';
COMMIT;
