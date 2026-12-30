-- Migration: SMS notifications table for Twilio delivery tracking.

CREATE TABLE IF NOT EXISTS sms_notifications (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  case_id UUID REFERENCES cases(id) ON DELETE CASCADE,
  recipient TEXT NOT NULL,
  provider TEXT NOT NULL DEFAULT 'twilio',
  provider_sid TEXT,
  message_status TEXT NOT NULL DEFAULT 'queued',
  attempts INTEGER NOT NULL DEFAULT 0,
  error_code TEXT,
  idempotency_key TEXT,
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  sent_at TIMESTAMPTZ,
  delivered_at TIMESTAMPTZ,
  updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE INDEX IF NOT EXISTS idx_sms_notifications_case_id ON sms_notifications(case_id);
CREATE INDEX IF NOT EXISTS idx_sms_notifications_status ON sms_notifications(message_status);
CREATE UNIQUE INDEX IF NOT EXISTS uq_sms_idempotency
  ON sms_notifications (idempotency_key)
  WHERE idempotency_key IS NOT NULL;

-- Responder lifecycle: validated status transitions handled in application code,
-- but add a check constraint for allowed case statuses.
DO $$ BEGIN
  IF NOT EXISTS (SELECT 1 FROM pg_constraint WHERE conname = 'chk_case_status' AND conrelid = 'cases'::regclass) THEN
    ALTER TABLE cases ADD CONSTRAINT chk_case_status
      CHECK (status IN ('active','assigned','accepted','en_route','arrived','completed','cancelled'));
  END IF;
END $$;
