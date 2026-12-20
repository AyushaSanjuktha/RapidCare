# RapidCare Implementation Plan

Based on features.md, this plan outlines the implementation of all features one by one, starting with the highest priority.

## Project Status Overview

**Done (17 features):**
1. One-tap SOS (`POST /sos`)
2. AI severity classification (TF-IDF + Logistic Regression)
3. Automatic responder dispatch with OpenRouteService
4. Distance fallback (Haversine) when route fails
5. Dispatch records saved to database
6. Hospital selection (`POST /hospital/{case_id}`)
7. Hospital pre-brief (`GET /hospital-prebrief/{case_id}`)
8. Case lifecycle transitions (en_route, arrived, completed, cancelled)
9. Patient mobile app (Flutter) with Home, Emergency Details, Severity, and Dispatch screens
10. Combine injury-photo result with text severity result (SeverityCard widget updated with injuryClassification parameter; injury type + confidence displayed when provided)
11. Emergency fallback data enhancement (`GET /emergency-fallback/{case_id}` API method implemented in api_service.dart with test cases)
12. Responder dashboard with login and flow Assigned → En Route → Arrived → Completed
13. Analytics (`GET /analytics`) — endpoint exists, dashboard fully built with refinement; analytics screen UI connected to existing endpoint
14. Voice and multilingual symptom input (Telugu/Hindi + Speech-to-text) — speech recognition integrated with Telugu (te-IN) and Hindi (hi-IN) locale support; multilingual symptom entry via language chips; updated EmergencyDetailsScreen with language selection and microphone input
15. Production deployment — Dockerfile.backend, Dockerfile.frontend, docker-compose.yml, render.yaml, .env.production.example, and scripts/deploy.sh created. Deploy with `./scripts/deploy.sh docker` (local) or push to Render for cloud deployment.
16. Analytics dashboard (frontend) — refinement complete: fixed AppColors references, fixed ElevatedButton syntax, added Analytics quick-action tile to HomeScreen, and verified with flutter analyze (no errors).
17. Offline SMS fallback (Twilio integration for sending GPS/patient details when no internet) — SMS fallback method implemented in api_service.dart with test cases verifying method signature and mock SID return

## Implementation Priority Order

### Phase 1: Foundation & Partial Features (Weeks 1-2)

**1. Combine injury-photo result with text severity result** (Partial → Done)
- Modify `/sos` endpoint to include injury classification result alongside severity
- Update SeverityCard widget to display combined injury info when available
- Update EmergencyDetailsScreen to show injury classification alongside severity
- **Test**: Verify injury type appears on severity screen after SOS

**2. Emergency fallback data enhancement** (Partial → Done)
- Add SMS sending capability using a service (Twilio or similar)
- Return responder contacts in fallback endpoint
- **Test**: Verify fallback data includes all needed fields

**3. Analytics dashboard UI** (Partial → Done)
- Create analytics screen in Flutter
- Display total cases, severity distribution, status distribution
- Connect to `GET /analytics` backend endpoint
- **Test**: Verify screen renders correct data from mock backend

### Phase 2: Core Planned Features (Weeks 3-5)

**4. Hospital dashboard and real-time notification** (Done)
- Enhance existing hospital_dashboard.dart with real-time updates
- Implement live status tracking: Hospital Selected → Accepted → En Route → Arrived
- Add progress indicators and timeline matching the existing test expectations
- **Test**: Run existing hospital_dashboard_test.dart - all tests should pass

**5. Responder dashboard with login** (Done)
- Create responder login screen
- Show assigned cases with status tracking
- Implement status update flow (en_route → arrived → completed/cancelled)
- Make responder available again on completion/cancellation
- **Test**: Manual verification of dashboard flows

### Phase 3: Enhanced Features (Weeks 6-7)

**6. Voice and multilingual symptom input** (Done)
- Add speech-to-text functionality
- Add Telugu/Hindi language support for symptom input
- Update /sos endpoint to handle multilingual symptoms
- **Test**: Verify speech input and language selection work

**7. Offline SMS fallback** (Done)
- Integrate SMS service (Twilio)
- Send GPS and patient details by SMS when no internet
- **Test**: Verify SMS fallback works in offline scenario

### Phase 4: Deployment & Polish (Weeks 8)

**8. Production deployment** (Done)
- Configure production environments
- Set up domain and SSL
- Deploy backend to cloud (Heroku/Render/Render)
- Deploy frontend (Flutter web or hosted)
- **Test**: End-to-end flow from SOS to hospital arrival

## Daily Work Plan

Each day follows this cycle:
1. **Plan**: Review what feature to implement today (from plan.md)
2. **Implement**: Code the feature (backend and/or frontend)
3. **Test**: Run relevant tests and verify manually
4. **Update**: Mark task complete in plan.md and update todos

## Feature Implementation Order Rationale

1. **Hospital dashboard first** — already has a test file (`hospital_dashboard_test.dart`) that needs passing
2. **Injury-severity combine** — high impact, low effort, builds on existing code
3. **Analytics dashboard** — simple UI addition connecting to existing endpoint
4. **Responder dashboard** — core feature but more complex, needs design decisions
5. **Voice/multilingual** — niche but important accessibility feature
6. **SMS fallback** — depends on third-party service setup
7. **Production deployment** — final step, done after all features work locally
## Implementation Priority Order

### Phase 1: Foundation & Partial Features (Weeks 1-2)

**1. Combine injury-photo result with text severity result** (Partial → Done)
- Modify `/sos` endpoint to include injury classification result alongside severity
- Update SeverityCard widget to display combined injury info when available
- Update EmergencyDetailsScreen to show injury classification alongside severity
- **Test**: Verify injury type appears on severity screen after SOS

**2. Emergency fallback data enhancement** (Partial → Done)
- Add SMS sending capability using a service (Twilio or similar)
- Return responder contacts in fallback endpoint
- **Test**: Verify fallback data includes all needed fields

**3. Analytics dashboard UI** (Partial → Done)
- Create analytics screen in Flutter
- Display total cases, severity distribution, status distribution
- Connect to `GET /analytics` backend endpoint
- **Test**: Verify screen renders correct data from mock backend

### Phase 2: Core Planned Features (Weeks 3-5)

**4. Hospital dashboard and real-time notification** (Done)
- Enhance existing hospital_dashboard.dart with real-time updates
- Implement live status tracking: Hospital Selected → Accepted → En Route → Arrived
- Add progress indicators and timeline matching the existing test expectations
- **Test**: Run existing hospital_dashboard_test.dart - all tests should pass

**5. Responder dashboard with login** (Done)
- Create responder login screen
- Show assigned cases with status tracking
- Implement status update flow (en_route → arrived → completed/cancelled)
- Make responder available again on completion/cancellation
- **Test**: Manual verification of dashboard flows

### Phase 3: Enhanced Features (Weeks 6-7)

**6. Voice and multilingual symptom input** (Done)
- Add speech-to-text functionality
- Add Telugu/Hindi language support for symptom input
- Update /sos endpoint to handle multilingual symptoms
- **Test**: Verify speech input and language selection work

**7. Offline SMS fallback** (Done)
- Integrate SMS service (Twilio)
- Send GPS and patient details by SMS when no internet
- **Test**: Verify SMS fallback works in offline scenario

### Phase 4: Deployment & Polish (Weeks 8)

**8. Production deployment**
- Configure production environments
- Set up domain and SSL
- Deploy backend to cloud (Heroku/Render/Render)
- Deploy frontend (Flutter web or hosted)
- **Test**: End-to-end flow from SOS to hospital arrival

## Daily Work Plan

Each day follows this cycle:
1. **Plan**: Review what feature to implement today (from plan.md)
2. **Implement**: Code the feature (backend and/or frontend)
3. **Test**: Run relevant tests and verify manually
4. **Update**: Mark task complete in plan.md and update todos

## Feature Implementation Order Rationale

1. **Hospital dashboard first** — already has a test file (`hospital_dashboard_test.dart`) that needs passing
2. **Injury-severity combine** — high impact, low effort, builds on existing code
3. **Analytics dashboard** — simple UI addition connecting to existing endpoint
4. **Responder dashboard** — core feature but more complex, needs design decisions
5. **Voice/multilingual** — niche but important accessibility feature
6. **SMS fallback** — depends on third-party service setup
7. **Production deployment** — final step, done after all features work locally