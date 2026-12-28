-- Transactional lifecycle operations. Apply after migrations 001-003.
CREATE OR REPLACE FUNCTION assign_responder_atomic(
  p_case_id UUID, p_responder_id UUID, p_distance_km NUMERIC,
  p_eta_minutes NUMERIC, p_idempotency_key TEXT DEFAULT NULL
) RETURNS JSONB LANGUAGE plpgsql AS $$
DECLARE
  v_case cases%ROWTYPE;
  v_responder responders%ROWTYPE;
  v_existing dispatch_requests%ROWTYPE;
  v_dispatch_id UUID;
BEGIN
  IF p_idempotency_key IS NOT NULL THEN
    SELECT * INTO v_existing FROM dispatch_requests WHERE idempotency_key = p_idempotency_key;
    IF FOUND THEN RETURN jsonb_build_object('status', 'duplicate', 'dispatch_id', v_existing.id,
                                            'responder_id', v_existing.responder_id); END IF;
  END IF;
  SELECT * INTO v_case FROM cases WHERE id = p_case_id FOR UPDATE;
  IF NOT FOUND THEN RETURN jsonb_build_object('status', 'case_not_found'); END IF;
  IF v_case.responder_id IS NOT NULL THEN
    RETURN jsonb_build_object('status', 'already_assigned', 'responder_id', v_case.responder_id);
  END IF;
  IF v_case.status IS DISTINCT FROM 'active' THEN RETURN jsonb_build_object('status', 'case_unavailable'); END IF;
  SELECT * INTO v_responder FROM responders WHERE id = p_responder_id FOR UPDATE;
  IF NOT FOUND OR v_responder.availability_status IS DISTINCT FROM 'available' THEN
    RETURN jsonb_build_object('status', 'responder_unavailable');
  END IF;
  INSERT INTO dispatch_requests (case_id, responder_id, status, distance_km, eta_minutes, idempotency_key, responded_at)
    VALUES (p_case_id, p_responder_id, 'accepted', p_distance_km, p_eta_minutes, p_idempotency_key, NOW())
    RETURNING id INTO v_dispatch_id;
  UPDATE responders SET availability_status = 'busy' WHERE id = p_responder_id;
  UPDATE cases SET responder_id = p_responder_id, status = 'assigned', updated_at = NOW() WHERE id = p_case_id;
  RETURN jsonb_build_object('status', 'assigned', 'dispatch_id', v_dispatch_id, 'responder_id', p_responder_id);
END;
$$;

CREATE OR REPLACE FUNCTION accept_dispatch_atomic(p_request_id UUID)
RETURNS JSONB LANGUAGE plpgsql AS $$
DECLARE
  v_request dispatch_requests%ROWTYPE;
  v_case cases%ROWTYPE;
  v_responder responders%ROWTYPE;
BEGIN
  SELECT * INTO v_request FROM dispatch_requests WHERE id = p_request_id;
  IF NOT FOUND THEN RETURN jsonb_build_object('error', 'request_not_found'); END IF;

  SELECT * INTO v_case FROM cases WHERE id = v_request.case_id FOR UPDATE;
  IF NOT FOUND THEN RETURN jsonb_build_object('error', 'case_not_found'); END IF;
  SELECT * INTO v_request FROM dispatch_requests WHERE id = p_request_id FOR UPDATE;
  IF NOT FOUND OR v_request.status <> 'pending' THEN
    RETURN jsonb_build_object('error', 'request_not_pending');
  END IF;
  IF v_case.responder_id IS NOT NULL OR v_case.status IS DISTINCT FROM 'active' THEN
    RETURN jsonb_build_object('error', 'case_unavailable');
  END IF;
  SELECT * INTO v_responder FROM responders WHERE id = v_request.responder_id FOR UPDATE;
  IF NOT FOUND OR v_responder.availability_status IS DISTINCT FROM 'available' THEN
    RETURN jsonb_build_object('error', 'responder_unavailable');
  END IF;

  UPDATE cases SET responder_id = v_request.responder_id, status = 'assigned', updated_at = NOW()
    WHERE id = v_request.case_id;
  UPDATE responders SET availability_status = 'busy' WHERE id = v_request.responder_id;
  UPDATE dispatch_requests SET status = 'accepted', responded_at = NOW() WHERE id = p_request_id;
  UPDATE dispatch_requests SET status = 'cancelled'
    WHERE case_id = v_request.case_id AND status = 'pending' AND id <> p_request_id;
  RETURN jsonb_build_object('case_id', v_request.case_id, 'responder_id', v_request.responder_id,
                            'status', 'accepted');
END;
$$;

CREATE OR REPLACE FUNCTION transition_case_atomic(p_case_id UUID, p_status TEXT)
RETURNS JSONB LANGUAGE plpgsql AS $$
DECLARE
  v_case cases%ROWTYPE;
  v_allowed BOOLEAN;
BEGIN
  SELECT * INTO v_case FROM cases WHERE id = p_case_id FOR UPDATE;
  IF NOT FOUND THEN RETURN jsonb_build_object('error', 'case_not_found'); END IF;
  v_allowed := CASE v_case.status
    WHEN 'active' THEN p_status = 'cancelled' OR (p_status = 'en_route' AND v_case.responder_id IS NOT NULL)
    WHEN 'assigned' THEN p_status IN ('en_route', 'cancelled')
    WHEN 'accepted' THEN p_status IN ('en_route', 'cancelled')
    WHEN 'en_route' THEN p_status IN ('arrived', 'completed', 'cancelled')
    WHEN 'arrived' THEN p_status IN ('completed', 'cancelled')
    ELSE FALSE END;
  IF NOT COALESCE(v_allowed, FALSE) OR (p_status = 'en_route' AND v_case.responder_id IS NULL) THEN
    RETURN jsonb_build_object('error', 'illegal_transition', 'current_status', v_case.status);
  END IF;

  IF v_case.responder_id IS NOT NULL THEN
    PERFORM 1 FROM responders WHERE id = v_case.responder_id FOR UPDATE;
  END IF;
  UPDATE cases SET status = p_status, updated_at = NOW() WHERE id = p_case_id;
  IF p_status IN ('en_route', 'completed', 'cancelled') THEN
    UPDATE dispatch_requests SET status = p_status
      WHERE case_id = p_case_id AND status IN ('pending', 'accepted', 'assigned', 'en_route');
  END IF;
  IF p_status IN ('completed', 'cancelled') AND v_case.responder_id IS NOT NULL
     AND NOT EXISTS (SELECT 1 FROM cases WHERE responder_id = v_case.responder_id
                     AND id <> p_case_id AND status NOT IN ('completed', 'cancelled')) THEN
    UPDATE responders SET availability_status = 'available' WHERE id = v_case.responder_id;
  END IF;
  RETURN jsonb_build_object('case_id', p_case_id, 'responder_id', v_case.responder_id, 'status', p_status);
END;
$$;

REVOKE ALL ON FUNCTION accept_dispatch_atomic(UUID) FROM PUBLIC, anon, authenticated;
REVOKE ALL ON FUNCTION transition_case_atomic(UUID, TEXT) FROM PUBLIC, anon, authenticated;
REVOKE ALL ON FUNCTION assign_responder_atomic(UUID, UUID, NUMERIC, NUMERIC, TEXT) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION accept_dispatch_atomic(UUID) TO service_role;
GRANT EXECUTE ON FUNCTION transition_case_atomic(UUID, TEXT) TO service_role;
GRANT EXECUTE ON FUNCTION assign_responder_atomic(UUID, UUID, NUMERIC, NUMERIC, TEXT) TO service_role;
