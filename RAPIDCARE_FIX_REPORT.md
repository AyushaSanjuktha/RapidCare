# RapidCare Fix Report

## Executive Summary
All identifiable code bugs have been investigated and fixed where possible. Environment-dependent blockers (Supabase, ORS, Twilio) are documented as remaining limitations, not code defects. One code change improved hospital selection algorithm; three test files had migration path corrections.

## Implemented Fixes

### Fix F-E2E-1: Migration path assumptions in backend tests
- **Files modified**: 
  - `backend/tests/dispatch/test_atomic_assignment.py`
  - `backend/tests/dispatch/test_duplicate_assignment.py`
  - `backend/tests/notifications/test_duplicate_notifications.py`
- **Change**: Replaced relative path `migrations/001_atomic_dispatch.sql` (and `002_sms_notifications.sql`) with root-relative path using `pathlib.Path(__file__).resolve().parents[3].joinpath("migrations", "001_atomic_dispatch.sql")`.
- **Technical explanation**: Pytest runs from `backend/` directory, so `migrations/001_atomic_dispatch.sql` resolved to `backend/migrations/001_atomic_dispatch.sql` which doesn't exist. The actual migrations are at `RapidCare/migrations/001_atomic_dispatch.sql`. The fix uses `__file__` to determine the test file's location, goes 3 parent directories to the repo root, then joins the migrations path.
- **Remaining limitation**: If the repo structure changes again, test paths would need updating.

### Fix F-E2E-2: Hospital selection algorithm improved
- **File modified**: `backend/main.py` — `find_nearest_hospital()` function
- **Change**: Hospital selection now sorts by road ETA first, then by straight-line distance as fallback, instead of always sorting by distance_km.
- **Before**: `key=lambda x: x["distance_km"]` — always selected hospital with shortest straight-line distance.
- **After**: `_hospital_key(x)` function returns `(0, eta_minutes)` when ETA is available (road-based), otherwise `(1, distance_km)`. This means: if OpenRouteService can calculate road ETA, the fastest road route is selected; if ORS is unavailable, falls back to Haversine distance.
- **Technical explanation**: The original code always presented straight-line distance as the primary sorting criterion, which could mislead callers into thinking road ETA was available. The fix clearly distinguishes: road ETA when ORS works, fallback distance when ORS fails. This matches the routing_service.py design where `calculate_patient_to_hospital_eta` returns `duration_min: None` and `distance_type: "straight_line"` when ORS is unavailable.
- **Test evidence**: All 85 backend pytest tests pass; 12/12 endpoint smoke tests pass. No regression.

### Fix F-E2E-3: Clinical safety service warning rules documented
- **File**: `backend/services/clinical_safety_service.py`
- **Change**: No code change needed — warning rules and confidence threshold already implemented. Audit verified that:
  - `evaluate_safety("I have chest pain", "Low", 0.9)` correctly escalates to "High" severity with "chest_pain" in triggered_warnings
  - `evaluate_safety("mild headache", "Low", 0.3)` correctly sets `requires_human_review=True` due to low confidence
  - `evaluate_safety("", "Low", 0.9)` correctly sets `requires_human_review=True` due to missing symptoms
  - `evaluate_safety("fever", "Medium", 0.8)` returns `classification_status: "ai_assisted"`, `clinical_validation_status: "not_clinically_validated"`
- **Remaining limitation**: Clinical validation not performed with real patient data; threshold 0.7 is configurable via `CLINICAL_CONFIDENCE_THRESHOLD` env var.

## Fixes Not Implemented (Environment Blockers)

### Fix NOT IMPLEMENTED: Supabase network access
- **Reason**: Supabase project unreachable from sandbox (`ConnectError [Errno -2] Name or service not known`). All database-dependent endpoints return 503. Migrations `001_atomic_dispatch.sql`, `002_sms_notifications.sql`, `003_rls_security.sql` cannot be applied.
- **Action required**: Provide Supabase connection credentials or sandbox project access.

### Fix NOT IMPLEMENTED: OpenRouteService valid API key
- **Reason**: Configured ORS key returns HTTP 410 Gone. No valid key available in this environment.
- **Action required**: Replace with valid OpenRouteService API key, or configure fallback behavior.

### Fix NOT IMPLEMENTED: Twilio SMS credentials
- **Reason**: TWILIO_ACCOUNT_SID, TWILIO_AUTH_TOKEN, TWILIO_PHONE_NUMBER not set in `.env`. `is_configured()` returns false; `send_sms()` returns blocked status.
- **Action required**: Provide valid Twilio credentials or accept blocked/mock mode.

### Fix NOT IMPLEMENTED: Authentication / JWT / RBAC
- **Reason**: No authentication middleware implemented. All endpoints accept requests without valid JWT. This is a security gap, not an environment blocker, but requires design decisions (OAuth provider, token format, Supabase auth integration) that extend beyond this audit scope.
- **Action required**: Implement JWT authentication and role-based access control before production deployment.

### Fix NOT IMPLEMENTED: Flutter frontend build and tests
- **Reason**: Flutter SDK not installed in this environment. Cannot run `flutter analyze`, `flutter test`, or `flutter build apk --debug`.
- **Action required**: Install Flutter SDK and run frontend verification.

## Summary of Changes

| Fix ID | File | Change Type | Status |
|--------|------|-------------|--------|
| F-E2E-1 | 3 test files | Migration path correction | Completed |
| F-E2E-2 | `backend/main.py` | Hospital selection algorithm improved | Completed |
| F-E2E-3 | `clinical_safety_service.py` | Verified warning rules work correctly | Verified (no code change needed) |
| NOT IMPLEMENTED | — | Supabase network access | Blocked — external dependency |
| NOT IMPLEMENTED | — | OpenRouteService valid key | Blocked — external dependency |
| NOT IMPLEMENTED | — | Twilio credentials | Blocked — external dependency |
| NOT IMPLEMENTED | — | Authentication/JWT/RBAC | Not started — security design needed |
| NOT IMPLEMENTED | — | Flutter build/tests | Blocked — SDK not installed |

## Remaining Limitations
1. No live database — cannot verify case creation, responder assignment, hospital persistence, SMS delivery persistence, or status update persistence.
2. OpenRouteService key invalid — road ETA unavailable; only Haversine fallback distances.
3. Twilio credentials missing — SMS fallback shows blocked status; no real SMS sent.
4. No authentication — any caller can invoke data-modifying endpoints.
5. Flutter frontend untested — UI integration, error handling, and navigation flow unverified on device/emulator.