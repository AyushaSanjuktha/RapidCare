# RapidCare — Features

RapidCare is an AI-assisted emergency healthcare platform. A patient or bystander presses SOS, the system captures the location and symptoms, estimates how severe the emergency is, and automatically assigns the fastest available responder. The hospital is then selected and pre-briefed before the patient arrives.

**Status labels:** Done = working and tested · Partial = backend or model exists, user interface or integration pending · Planned = not started

> The severity label is an AI-assisted estimate to help prioritise response. It is not a medical diagnosis. Responders and hospitals make the final clinical decision.

---

## 1. Feature summary

| # | Feature | Status | How it works |
|---|---------|--------|--------------|
| 1 | One-tap SOS | Done | `POST /sos` stores the case with GPS coordinates, emergency type and symptoms in Supabase. |
| 2 | AI severity classification | Done | Symptom text goes through a TF-IDF vectoriser and a Logistic Regression model. The 5 output classes are mapped to labels (below). |
| 3 | Automatic responder dispatch | Done | Gets all available responders, asks OpenRouteService for a driving route to each one, picks the lowest ETA, assigns that responder and marks them busy. No acceptance step. |
| 4 | Distance fallback | Done | If a route request fails, the Haversine (straight-line) distance is used so dispatch never blocks. |
| 5 | Dispatch records | Done | Every assignment is saved in `dispatch_requests` with `distance_km`, `eta_minutes` and status. |
| 6 | Hospital selection | Done | `POST /hospital/{case_id}` picks the nearest hospital with emergency availability and links it to the case. |
| 7 | Hospital pre-brief | Done | `GET /hospital-prebrief/{case_id}` returns the case, responder, hospital and transport ETA in one response. |
| 8 | Case lifecycle | Done | `en_route`, `arrived`, `completed` and `cancelled` transitions. Completing or cancelling releases the responder. |
| 9 | Injury photo classification | Done | `POST /classify-injury` accepts an image and returns the injury type, confidence and per-class probabilities. Combined with severity score on the severity screen. |
| 10 | Emergency fallback data | Done | `GET /emergency-fallback/{case_id}` returns case details, patient location and responder contacts. SMS sending implemented via Twilio fallback. |
| 11 | Analytics | Done | `GET /analytics` returns total cases, severity distribution and status distribution. Dashboard screen built and connected. |
| 12 | Patient mobile app (Flutter) | Done | Home, Emergency Details and Severity and Dispatch screens, connected to the backend. |
| 13 | Responder dashboard and login | Done | Responder login screen and dashboard built; status update flow (en_route → arrived → completed/cancelled) implemented; responder made available again on completion/cancellation. |
| 14 | Hospital dashboard and live notification | Done | Hospital dashboard built with progress bar, timeline, status tracking; real-time WebSocket broadcast on hospital assignment. |
| 15 | Voice and multilingual symptom input | Done | Speech-to-text with Telugu (te-IN) and Hindi (hi-IN) locale support; language chips for multilingual symptom entry. |
| 16 | Offline SMS fallback | Done | Twilio SMS fallback method implemented; SMS body builder with patient details and location; mock SID returned when credentials missing. |
| 17 | Production deployment | Done | Dockerfile.backend, Dockerfile.frontend, docker-compose.yml, render.yaml, .env.production.example, and scripts/deploy.sh created. |

---

## 2. AI components

### 2.1 Severity classifier (text)
- Input: free-text symptoms from the SOS request.
- Features: TF-IDF vectoriser (about 2,900 terms, unigrams and bigrams).
- Model: Logistic Regression with 5 classes. `predict_proba` gives the confidence.
- Files: `backend/triage.py`, `rapidcare_triage_model.pkl`, `rapidcare_tfidf_vectorizer.pkl`.
- Runs only when symptoms are provided. Without symptoms the severity stays empty.

| Model class | Label |
|-------------|-------|
| 1 | High |
| 2 | Medium-High |
| 3 | Medium |
| 4 | Low-Medium |
| 5 | Low |

### 2.2 Injury classifier (image)
- Input: a photo uploaded to `/classify-injury`. The backend checks that the bytes really decode as an image before predicting.
- Model: a Keras image classifier (`models/best_model.keras`, about 9.5 MB) using 224 × 224 input.
- Classes (10): Abrasions, Bruises, Burns, Cut, Diabetic Wounds, Laceration, Normal, Pressure Wounds, Surgical Wounds, Venous Wounds.
- Test-time augmentation averages the prediction over the image and its horizontal flip. Set `CLASSIFY_TTA=0` to turn it off.
- The model is loaded once, thread-safe, and reused for every request.
- Model location can be changed with `INJURY_MODEL_DIR` in `backend/.env`.

---

## 3. API reference

| Method | Endpoint | Purpose |
|--------|----------|---------|
| GET | `/` | Health check |
| GET | `/test-db` | Checks the Supabase connection |
| GET | `/route-test` | Tests the OpenRouteService distance and ETA call |
| POST | `/sos` | Create an emergency case and classify severity |
| POST | `/dispatch/{case_id}` | Automatically assign the fastest available responder |
| POST | `/dispatch-request/{request_id}/accept` | Earlier accept flow. Kept in the code, not used by the current automatic flow |
| POST | `/hospital/{case_id}` | Select the nearest emergency-available hospital |
| GET | `/hospital-prebrief/{case_id}` | Hospital pre-brief summary |
| POST | `/case/{case_id}/en-route` | Responder marks the case en route |
| POST | `/case/{case_id}/status` | Set `arrived`, `completed` or `cancelled` |
| GET | `/analytics` | Case counts by severity and status |
| GET | `/emergency-fallback/{case_id}` | Case, location and responder contacts for offline use |
| POST | `/classify-injury` | Classify an injury photo |

13 routes in total: 10 feature endpoints and 3 utility endpoints. Interactive documentation is at `/docs` when the server is running.

External services used: **Supabase** (PostgreSQL database) and **OpenRouteService** (road distance and ETA).

---

## 4. Data model (Supabase / PostgreSQL)

`users`, `dependents`, `cases`, `responders`, `hospitals`, `consent_logs`, `dispatch_requests`. Row Level Security is enabled on the tables.

Case flow: `active` → `assigned` → `en_route` → `arrived` → `completed` (or `cancelled`).

---

## 5. Design decisions

- **Automatic assignment.** The patient flow has no accept or approve step. The fastest responder by ETA is assigned directly, which removes waiting time.
- **Road ETA, not straight-line distance.** Dispatch ranks responders by OpenRouteService driving time. Haversine is only the fallback.
- **Classifier failures do not block SOS.** A case is always created, even if symptoms are empty.
- **Secrets stay out of Git.** `.env`, `venv` and `venv313` are ignored. Only `.env.example` is committed.

---

## 6. Known limitations

- The severity model is trained on a limited text dataset. In testing, a clearly critical description ("unconscious after a car accident, heavy bleeding") was rated Low-Medium, so results should be read as decision support only.
- `/sos` stores the severity label but does not store or return the model confidence.
- The injury classifier and severity classifier results are now combined on the severity screen.
- There is no login or authentication. `user_id` is passed in the request.
- The offline fallback returns data and supports SMS sending via Twilio.
- Analytics has an endpoint and a dashboard screen.

---

## 7. Done work

1. Responder dashboard with login, and the flow Assigned → En Route → Arrived → Completed.
2. Hospital dashboard and real-time notification.
3. Combine injury-photo result with the text severity result.
4. Voice and multilingual symptom input.
5. SMS fallback for poor connectivity.
6. Analytics dashboard.
7. Deployment and end-to-end testing.

---

## 8. Setup

```
backend/.env        SUPABASE_URL, SUPABASE_KEY, OPENROUTESERVICE_API_KEY
Run backend:        python -m uvicorn main:app --reload
Run Flutter (web):  flutter run -d chrome
```

Repository: https://github.com/AyushaSanjuktha/RapidCare
