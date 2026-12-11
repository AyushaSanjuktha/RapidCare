# RapidCare Features

## Overview
RapidCare is an AI-powered emergency healthcare platform that reduces response time during medical emergencies. It enables SOS triggering, GPS location capture, AI-based severity classification, automatic responder assignment, ETA calculation, and hospital pre-briefing.

---

## ✅ Complete Features

### Backend API (FastAPI)

| Feature | Endpoint | Description |
|---------|----------|-------------|
| **SOS Emergency Dispatch** | `POST /sos` | Creates an emergency case, runs AI severity classification server-side, returns case ID and severity info |
| **Dispatch Responder** | `POST /dispatch/{case_id}` | Finds nearest available responder via OpenRouteService, assigns them, marks busy, creates accepted dispatch request |
| **Accept Dispatch Request** | `POST /dispatch-request/{request_id}/accept` | Manually accepts a pending dispatch request, assigns responder, marks busy |
| **Find Nearest Hospital** | `POST /hospital/{case_id}` | Finds nearest emergency-capable hospital, saves hospital ID to case |
| **Case Status Update** | `POST /case/{case_id}/status` | Updates case status (arrived/completed/cancelled), makes responder available again on completion/cancellation |
| **Responder En-Route** | `POST /case/{case_id}/en-route` | Marks case as en-route (valid from "active" or "assigned" status) |
| **Hospital Pre-Brief** | `GET /hospital-prebrief/{case_id}` | Returns case details, responder info, transport ETA, and hospital info for hospital preparation |
| **Analytics** | `GET /analytics` | Returns total cases, severity distribution, and status distribution |
| **Emergency Fallback** | `GET /emergency-fallback/{case_id}` | Returns emergency case info plus available responders for fallback scenarios |
| **Classify Injury** | `POST /classify-injury` | Uploads injury photo, returns wound type classification with confidence and per-class probabilities |
| **Test Database** | `GET /test-db` | Verifies Supabase connection |
| **Route Test** | `GET /route-test` | Tests OpenRouteService API key and calculates route distance/ETA |

### Frontend (Flutter)

| Feature | Description |
|---------|-------------|
| **Home Screen** | Main screen with SOS button, service status indicator, and quick action tiles |
| **Emergency Details Screen** | Form to select emergency type, enter symptoms, upload injury photo, send SOS with GPS location |
| **Severity Screen** | Displays AI severity assessment (SeverityCard), responder dispatch results with distance and ETA |
| **Severity Card Widget** | Visual widget showing AI-assisted severity assessment with proper "AI-ASSISTED" disclaimer |
| **Location Service** | GPS location capture with fallback to Vizianagaram coordinates when permission denied |
| **Injury Classification** | Photo upload via camera/gallery, runs backend classifier, shows injury type and confidence |
| **Quick Action Tiles** | Emergency Contacts, My Profile, Medical Information, Emergency History (tap targets) |
| **SOS Confirmation Dialog** | Confirms before sending emergency SOS, per brief requirements |
| **Responder Card** | Displays assigned responder name, distance, ETA, and dispatch status |
| **Theme & Colors** | Navy/white palette with emergency red accents, severity colors (low/medium/high/critical) |

---

## ⏳ Pending / Incomplete Features

### Backend API (FastAPI) - Endpoints exist in code but may not be fully wired, or are documented as future work

| Feature | Endpoint | Status |
|---------|----------|--------|
| **Accept Dispatch Request** (alternative route) | `POST /dispatch-request/{request_id}/accept` | ✅ Implemented and working |
| **Set Responder En-Route** | `POST /case/{case_id}/en-route` | Partially implemented; needs status validation review |
| **Select Hospital** | `POST /hospital/{case_id}` | ✅ Implemented |
| **Get Hospital Pre-Brief** | `GET /hospital-prebrief/{case_id}` | ✅ Implemented |
| **Update Case Status** | `POST /case/{case_id}/status` | ✅ Implemented |
| **Get Analytics** | `GET /analytics` | ✅ Implemented |
| **Get Emergency Fallback** | `GET /emergency-fallback/{case_id}` | ✅ Implemented |
| **Case History/Retrieval** | Not explicitly defined | ❌ Not implemented — "Emergency History" quick action shows placeholder |
| **User Authentication/Profile** | Not implemented | ❌ Demo uses fixed user UUID; real auth not wired |
| **Responder Management** | Not fully implemented | ❌ No CRUD for responders beyond availability status |
| **Hospital Management** | Not fully implemented | ❌ No CRUD for hospitals beyond emergency availability flag |
| **SMS/Offline Fallback** | Referenced in README | ❌ Mentioned but not implemented in backend or frontend |
| **Error/Exception Endpoints** | Various | ❌ Some error paths not fully covered |

### Frontend (Flutter) - UI placeholders and missing screens

| Feature | Status |
|---------|--------|
| **Emergency History Screen** | Placeholder only — text says "will appear once the case-history endpoint is built" |
| **Emergency Contacts Management** | Placeholder — tapping "Emergency Contacts" shows ComingSoonPlaceholder |
| **My Profile Management** | Placeholder — tapping "My Profile" shows ComingSoonPlaceholder |
| **Medical Information Management** | Placeholder — tapping "Medical Information" shows ComingSoonPlaceholder |
| **Onboarding/First-run Flow** | Not implemented |
| **Responder Phone Call Integration** | "Call Responder" button shows SnackBar placeholder — "wire to real responder phone once available" |
| **Hospital Selection UI** | Not built — backend `POST /hospital/{case_id}` exists but no UI to trigger it |
| **Hospital Pre-Brief UI** | Not built — backend `GET /hospital-prebrief/{case_id}` exists but no UI screen |
| **Case Timeline/Status History UI** | Not built — `POST /case/{case_id}/status` exists but no history screen |
| **Offline/SMS SOS Fallback** | Referenced in README but no UI implementation |
| **Analytics/Stats UI** | Backend `GET /analytics` exists but no dashboard screen in frontend |
| **Push Notifications** | Not implemented |
| **Background Location Tracking** | Not implemented — LocationService only fetches once at SOS time |

### ML/Training Pipeline

| Feature | Status |
|---------|--------|
| **Model Training** | `python ml/train.py` — fully implemented with oversampling and strong augmentation by default |
| **Model Evaluation** | `python ml/evaluate.py` — fully implemented with confusion matrix and per-class reports |
| **Single Image Prediction** | `python ml/predict.py` — fully implemented with optional TTA |
| **Dataset Discovery** | `ml/dataset.py` — fully implemented with corrupt image filtering |
| **Class Imbalance Oversampling** | Implemented in training pipeline |
| **Transfer Learning (MobileNetV2)** | Implemented and trained |

---

## Feature Status Summary

| Category | Complete | Pending |
|----------|----------|---------|
| Backend API | 12 endpoints | ~8 endpoints needing full verification or additional wiring |
| Frontend UI | 8 screens/widgets | ~12 UI screens/placeholders |
| ML Pipeline | 3 scripts | — |
| Documentation/Readme | Feature list in README | features.md (this file) |

---

## How to Contribute New Features

1. **Backend**: Add the FastAPI route in `backend/main.py`, implement the logic, and add the endpoint to `FrontEnd/lib/services/api_service.dart`
2. **Frontend**: Create the Flutter screen/widget, add the API method in `ApiService`, and wire it from the appropriate existing screen
3. **ML**: Retrain or fine-tune the model via `ml/train.py`, evaluate with `ml/evaluate.py`, and test predictions with `ml/predict.py`
4. **Testing**: Run the existing test `FrontEnd/test/severity_card_test.dart` to verify UI behavior