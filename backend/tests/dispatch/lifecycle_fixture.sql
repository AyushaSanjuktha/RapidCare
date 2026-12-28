CREATE ROLE anon;
CREATE ROLE authenticated;
CREATE ROLE service_role;
CREATE TABLE cases (id UUID PRIMARY KEY, responder_id UUID, status TEXT, updated_at TIMESTAMPTZ);
CREATE TABLE responders (id UUID PRIMARY KEY, availability_status TEXT);
CREATE TABLE dispatch_requests (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(), case_id UUID, responder_id UUID,
  status TEXT, distance_km NUMERIC, eta_minutes NUMERIC, idempotency_key TEXT,
  responded_at TIMESTAMPTZ
);
\ir ../../../migrations/001_atomic_dispatch.sql
\ir ../../../migrations/004_atomic_lifecycle.sql
INSERT INTO cases (id, status) VALUES
 ('00000000-0000-0000-0000-000000000001', 'active'),
 ('00000000-0000-0000-0000-000000000002', 'active');
INSERT INTO responders (id, availability_status) VALUES
 ('10000000-0000-0000-0000-000000000001', 'available'),
 ('10000000-0000-0000-0000-000000000002', 'available');
INSERT INTO dispatch_requests (id, case_id, responder_id, status) VALUES
 ('20000000-0000-0000-0000-000000000001', '00000000-0000-0000-0000-000000000001',
  '10000000-0000-0000-0000-000000000001', 'pending');
DO $$ DECLARE result JSONB; BEGIN
  result := accept_dispatch_atomic('20000000-0000-0000-0000-000000000001');
  IF result->>'status' <> 'accepted' THEN RAISE EXCEPTION 'accept failed: %', result; END IF;
  result := transition_case_atomic('00000000-0000-0000-0000-000000000001', 'en_route');
  IF result->>'status' <> 'en_route' THEN RAISE EXCEPTION 'en route failed: %', result; END IF;
  result := transition_case_atomic('00000000-0000-0000-0000-000000000001', 'completed');
  IF result->>'status' <> 'completed' THEN RAISE EXCEPTION 'completion failed: %', result; END IF;
  IF (SELECT availability_status FROM responders WHERE id='10000000-0000-0000-0000-000000000001') <> 'available'
  THEN RAISE EXCEPTION 'responder not released'; END IF;
  result := transition_case_atomic('00000000-0000-0000-0000-000000000001', 'cancelled');
  IF result->>'error' <> 'illegal_transition' THEN RAISE EXCEPTION 'terminal transition accepted'; END IF;
  result := transition_case_atomic('00000000-0000-0000-0000-000000000002', 'cancelled');
  result := assign_responder_atomic('00000000-0000-0000-0000-000000000002',
            '10000000-0000-0000-0000-000000000002', 1, 1, NULL);
  IF result->>'status' <> 'case_unavailable' THEN RAISE EXCEPTION 'cancelled case assigned'; END IF;
END $$;
