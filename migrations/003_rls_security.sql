-- Migration: Row Level Security policies (enable RLS; policies added per role).
-- Note: Enable RLS on all tables. Policies must be tailored to auth roles.

ALTER TABLE cases ENABLE ROW LEVEL SECURITY;
ALTER TABLE responders ENABLE ROW LEVEL SECURITY;
ALTER TABLE hospitals ENABLE ROW LEVEL SECURITY;
ALTER TABLE dispatch_requests ENABLE ROW LEVEL SECURITY;
ALTER TABLE sms_notifications ENABLE ROW LEVEL SECURITY;

-- Example policy: service role has full access (backend uses service key).
-- Authenticated users can read their own cases.
DROP POLICY IF EXISTS "service_role_full_access_cases" ON cases;
CREATE POLICY "service_role_full_access_cases"
  ON cases FOR ALL
  TO service_role
  USING (true) WITH CHECK (true);

DROP POLICY IF EXISTS "users_read_own_cases" ON cases;
CREATE POLICY "users_read_own_cases"
  ON cases FOR SELECT
  TO authenticated
  USING (user_id = auth.uid()::text);
