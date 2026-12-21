-- Migration: Atomic responder assignment with row locking
-- Provides an RPC function for transactional dispatch assignment.

-- Unique active assignment per case: only one active dispatch per case.
CREATE UNIQUE INDEX IF NOT EXISTS uq_active_dispatch_per_case
  ON dispatch_requests (case_id)
  WHERE status IN ('pending', 'accepted', 'assigned', 'en_route');

-- Unique active assignment per responder: only one active assignment per responder.
CREATE UNIQUE INDEX IF NOT EXISTS uq_active_assignment_per_responder
  ON dispatch_requests (responder_id)
  WHERE status IN ('pending', 'accepted', 'assigned', 'en_route');

-- Idempotency keys for dispatch requests.
ALTER TABLE dispatch_requests
  ADD COLUMN IF NOT EXISTS idempotency_key TEXT;

CREATE UNIQUE INDEX IF NOT EXISTS uq_dispatch_idempotency
  ON dispatch_requests (idempotency_key)
  WHERE idempotency_key IS NOT NULL;

-- RPC: atomically assign the nearest available responder to a case.
CREATE OR REPLACE FUNCTION assign_responder_atomic(
  p_case_id UUID,
  p_responder_id UUID,
  p_distance_km NUMERIC,
  p_eta_minutes NUMERIC,
  p_idempotency_key TEXT DEFAULT NULL
) RETURNS JSONB
LANGUAGE plpgsql
AS $$
DECLARE
  v_case RECORD;
  v_responder RECORD;
  v_existing RECORD;
  v_dispatch_id UUID;
BEGIN
  -- 1. Idempotency: if a dispatch with this key already exists, return it.
  IF p_idempotency_key IS NOT NULL THEN
    SELECT * INTO v_existing
    FROM dispatch_requests
    WHERE idempotency_key = p_idempotency_key;
    IF FOUND THEN
      RETURN jsonb_build_object(
        'status', 'duplicate',
        'dispatch_id', v_existing.id,
        'responder_id', v_existing.responder_id
      );
    END IF;
  END IF;

  -- 2. Lock the case row.
  SELECT * INTO v_case
  FROM cases
  WHERE id = p_case_id
  FOR UPDATE;

  IF NOT FOUND THEN
    RAISE EXCEPTION 'case not found';
  END IF;

  -- 3. Recheck case assignment status.
  IF v_case.responder_id IS NOT NULL THEN
    RETURN jsonb_build_object('status', 'already_assigned', 'responder_id', v_case.responder_id);
  END IF;

  -- 4. Lock the responder row.
  SELECT * INTO v_responder
  FROM responders
  WHERE id = p_responder_id
  FOR UPDATE;

  IF NOT FOUND THEN
    RAISE EXCEPTION 'responder not found';
  END IF;

  -- 5. Recheck responder availability.
  IF v_responder.availability_status <> 'available' THEN
    RAISE EXCEPTION 'responder not available';
  END IF;

  -- 6. Create dispatch record.
  INSERT INTO dispatch_requests (case_id, responder_id, status, distance_km, eta_minutes, idempotency_key, responded_at)
  VALUES (p_case_id, p_responder_id, 'accepted', p_distance_km, p_eta_minutes, p_idempotency_key, NOW())
  RETURNING id INTO v_dispatch_id;

  -- 7. Mark responder busy.
  UPDATE responders SET availability_status = 'busy' WHERE id = p_responder_id;

  -- 8. Update case.
  UPDATE cases SET responder_id = p_responder_id, status = 'assigned', updated_at = NOW()
  WHERE id = p_case_id;

  RETURN jsonb_build_object(
    'status', 'assigned',
    'dispatch_id', v_dispatch_id,
    'responder_id', p_responder_id
  );
END;
$$;