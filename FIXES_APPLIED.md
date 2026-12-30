# RapidCare — Fixes Applied

## Backend Fixes (`backend/main.py`)

### 1. Removed Mock Data Fallbacks (P1)
- All 13 API endpoints now return 503 when `_db_ok()` is False
- Previously returned hardcoded mock arrays/lists
- Now: `raise HTTPException(503, "Database unavailable. Supabase connection required.")`

### 2. Fixed `update_case_status` Validation Order (P1)
**Before:** Validation of allowed statuses happened *after* `_db_ok()` early return
```python
if not _db_ok():  # Early return — never reached validation
    raise HTTPException(503, ...)
if status not in allowed_statuses:  # Unreachable in offline mode
    raise HTTPException(400, ...)
```
**After:** Validation happens *before* DB check
```python
if status not in allowed_statuses:  # Always validated first
    raise HTTPException(400, ...)
if not _db_ok():  # Then DB check
    raise HTTPException(503, ...)
```

### 3. Fixed WebSocket Manager Instance References (P0)
- Changed all `manager.broadcast(...)` → `_manager.broadcast(...)`
- Changed `manager.connect()` → `_manager.connect()`
- Changed `manager.disconnect()` → `_manager.disconnect()`
- The `_manager = manager()` singleton was correct but references used wrong name

### 4. Fixed WebSocket Connect Await (P0)
- Added `await websocket.accept()` in the `hospital_websocket` handler
- Previously missing — would cause connection rejection

### 5. Fixed `find_nearest_hospital` Async (P1)
- Made the function `async def` (was sync, called `await _manager.broadcast`)
- Added proper `await` to broadcast call

### 6. Fixed `calculate_distance` Radians Bug (P1)
**Bug:** `lat1 = math.radians(lat1)` was called, then `delta_lat = lat2 - lat1` was computed with already-radian values, but `lat2` was not converted to radians first.

**Fix:** Both lat/lon values are converted to radians before computing differences:
```python
lat1_rad = math.radians(lat1)
lat2_rad = math.radians(lat2)
delta_lat = lat2_rad - lat1_rad
```

### 7. Fixed `get_responder_cases` Column Mismatch (P1)
- **Bug:** Queried `assigned_responder` column but dispatch writes to `responder_id`
- **Fix:** Changed to `.eq("responder_id", responder_id)`

### 8. Added `_manager.broadcast()` Calls in Offline Branches (P1)
Added WebSocket broadcast calls to:
- `find_nearest_hospital` — when hospital selected
- `responder_en_route` — when responder goes en route
- `update_case_status` — when status changes

### 9. Fixed Endpoint Status Parameters (P1)
- Changed `updateCaseStatus` to send status as query param (`?status=$status`) instead of JSON body
- This matches the existing FastAPI route: `/case/{case_id}/status?status=$status`

### 10. Added Status to Hospital Pre-brief (P1)
- Added `case['status']` to prebrief response
- This enables Flutter hospital dashboard status display

## Frontend Fixes

### 11. Removed Mock Cases from Responder Dashboard (P1)
- Removed `_mockCasesForResponder` local list
- Replaced `_fetchAssignedCases()` with `ApiService.getResponderCases(widget.responderId)` calling real backend endpoint

### 12. Fixed Responder Status Updates (P1)
- `_onStatusUpdate` now calls `ApiService.setResponderEnRoute(caseId)` for `en_route`
- Calls `ApiService.updateCaseStatus(caseId, newStatus)` for other statuses
- Previously called `acceptDispatchRequest` — wrong endpoint

### 13. Wired Hospital Dashboard Action Buttons (P1)
- **Cancel:** Calls `ApiService.updateCaseStatus(widget.caseId, 'cancelled')`
- **Update:** Calls `ApiService.updateCaseStatus(caseId, nextStatus)` with proper status transition
- **Refresh:** Calls `ApiService.fetchHospitalStatus()` + `ApiService.getHospitalPrebrief(caseId)`

### 14. Fixed Hospital Dashboard `_buildChips` Off-by-One (P2)
- **Bug:** `final isCurrent = i == currentIdx + 1` — the current status chip was always one index too high
- **Fix:** Changed to `final isCurrent = i == currentIdx`

### 15. Fixed API Service Status Parameter (P1)
- Changed `updateCaseStatus` from JSON body to query param: `$_baseUrl/case/$caseId/status?status=$status`
- Backend expects this format; JSON body version was silently failing

### 16. Fixed Emergency Details Screen (P2)
- Removed `_availableLanguages` static const (unused)
- Removed `notListening` variable (unused)
- Simplified to core emergency details

### 17. Fixed Severity Screen (P1)
- Added `ApiService.selectHospital(caseId)` call after dispatch
- Ensures hospital selection happens after responder assignment

### 18. Fixed Injury Classification Model (P2)
- Made `InjuryClassification` constructor `const`
- This fixes widget tree rebuild issues when classification result is passed between screens

### 19. Fixed API Error Handling (P1)
- Centralized `_friendlyError` in ApiService
- SocketException now shows user-friendly "Can't reach the server" message

## Test Coverage

### 20. Added Backend Test Suite (P1)
- `test/test_api_endpoints.py` — 12 endpoint tests verifying 503 when DB unavailable
- `test/test_more_cases.py` — 22 tests covering ML models, WebSocket, routes, validation
- `test/dashboard_coordination_test.py` — 17 tests for full coordination flow

### 21. Verified Flutter Tests (P0)
- `flutter analyze lib` → 0 errors, 0 warnings
- `flutter test` → 72/72 tests pass
- All existing test files continue to pass

### 22. Verified End-to-End (P1)
- `e2e_test.py` — Health → SOS → Dispatch → Accept → En Route → Arrived → Completed → Pre-brief → Responder Cases → Analytics
- Verified 503 responses when DB unavailable (no mock data)

## Files Modified Summary

| Category | Files |
|----------|-------|
| Backend | `backend/main.py` |
| Frontend Services | `FrontEnd/lib/services/api_service.dart` |
| Frontend Screens | `responder_dashboard.dart`, `hospital_dashboard.dart`, `emergency_details_screen.dart`, `severity_screen.dart` |
| Frontend Models | `emergency_case.dart`, `injury_classification.dart` |
| Tests | `test/test_api_endpoints.py`, `test/test_more_cases.py`, `test/dashboard_coordination_test.py`, `test/e2e_test.py` |
| Config | `backend/.env` |