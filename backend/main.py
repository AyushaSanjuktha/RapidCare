from fastapi import FastAPI, WebSocket, WebSocketDisconnect, HTTPException, UploadFile, File, Request
from fastapi.middleware.cors import CORSMiddleware
from fastapi.responses import JSONResponse
from pydantic import BaseModel, Field
from supabase import create_client
from dotenv import load_dotenv
import os
import openrouteservice
import io
import math
from datetime import datetime, timezone
from PIL import Image
from triage import predict_severity
from classify_injury import classify_injury
from services.routing_service import (
    calculate_responder_to_patient_eta,
    calculate_patient_to_hospital_eta,
    compare_responders,
)
from services.notification_service import send_sms, is_configured as sms_configured, validate_webhook_signature, map_twilio_status
from services.clinical_safety_service import evaluate_safety, record_safety_decision
from services.dispatch_service import select_best_responder, atomic_assign

BASE_DIR = os.path.dirname(os.path.abspath(__file__))

load_dotenv(
    os.path.join(BASE_DIR, ".env")
)

SUPABASE_URL = os.getenv("SUPABASE_URL")
SUPABASE_KEY = os.getenv("SUPABASE_KEY")


class MissingSupabaseConfig(RuntimeError):
    """Raised when the DB is used but SUPABASE_URL / SUPABASE_KEY are unset."""


class _LazySupabase:
    """
    Create the Supabase client on first use rather than at import time.

    This lets the model-only endpoints (/classify-injury and the triage model)
    run without Supabase credentials configured, while endpoints that actually
    touch the database still fail with a clear message when .env is missing.
    """

    def __init__(self):
        self._client = None

    def __getattr__(self, name):
        if self._client is None:
            if not SUPABASE_URL or not SUPABASE_KEY:
                raise MissingSupabaseConfig(
                    "Missing SUPABASE_URL and/or SUPABASE_KEY. "
                    "Copy .env.example to .env and fill in the required values."
                )
            self._client = create_client(SUPABASE_URL, SUPABASE_KEY)
        return getattr(self._client, name)


supabase = _LazySupabase()

def _db_ok():
    try:
        supabase.table("cases").select("id").limit(1).execute()
        return True
    except Exception:
        return False

app = FastAPI(title="RapidCare API")


@app.exception_handler(MissingSupabaseConfig)
async def missing_supabase_config_handler(request, exc):
    """Return an actionable message when the DB is used without credentials."""
    return JSONResponse(status_code=500, content={"detail": str(exc)})


app.add_middleware(
    CORSMiddleware,
    allow_origins=["*"],
    allow_credentials=False,
    allow_methods=["*"],
    allow_headers=["*"],
)


from starlette.middleware.base import BaseHTTPMiddleware
from starlette.responses import Response


class SecurityHeadersMiddleware(BaseHTTPMiddleware):
    async def dispatch(self, request, call_next):
        response = await call_next(request)
        response.headers["X-Content-Type-Options"] = "nosniff"
        response.headers["X-Frame-Options"] = "DENY"
        response.headers["Referrer-Policy"] = "no-referrer"
        response.headers["X-XSS-Protection"] = "1; mode=block"
        return response


app.add_middleware(SecurityHeadersMiddleware)


class SOSRequest(BaseModel):
    user_id: str
    latitude: float = Field(ge=-90, le=90, allow_inf_nan=False)
    longitude: float = Field(ge=-180, le=180, allow_inf_nan=False)
    emergency_type: str
    symptoms: str | None = None


def calculate_distance(lat1, lon1, lat2, lon2):
    """
    Calculate straight-line distance between two GPS coordinates.
    Returns distance in kilometers.
    """

    R = 6371

    lat1 = math.radians(lat1)
    lat2 = math.radians(lat2)
    lon1 = math.radians(lon1)
    lon2 = math.radians(lon2)

    delta_lat = lat2 - lat1
    delta_lon = lon2 - lon1

    a = (
        math.sin(delta_lat / 2) ** 2
        + math.cos(lat1)
        * math.cos(lat2)
        * math.sin(delta_lon / 2) ** 2
    )

    c = 2 * math.atan2(math.sqrt(a), math.sqrt(1 - a))

    return R * c


@app.post("/sos")
def create_sos(request: SOSRequest):

    if not _db_ok():
        raise HTTPException(
            status_code=503,
            detail="Database unavailable. Supabase connection required."
        )

    # Predict severity from symptoms (AI-assisted, not a diagnosis)
    severity = None
    severity_confidence = None
    safety_decision = None

    if request.symptoms:
        prediction = predict_severity(request.symptoms)

        severity_class = prediction["severity_class"]
        severity_confidence = prediction["confidence"]

        severity_mapping = {
            1: "High",
            2: "Medium-High",
            3: "Medium",
            4: "Low-Medium",
            5: "Low"
        }

        severity = severity_mapping.get(
            severity_class,
            "Unknown"
        )

    # Missing symptoms also require human review; do not invent a prediction.
    safety_decision = evaluate_safety(
        request.symptoms, severity, severity_confidence
    )
    severity = safety_decision["final_severity"]

    case_data = {
        "user_id": request.user_id,
        "latitude": request.latitude,
        "longitude": request.longitude,
        "emergency_type": request.emergency_type,
        "symptoms": request.symptoms,
        "severity": severity,
        "status": "active"
    }

    response = (
        supabase
        .table("cases")
        .insert(case_data)
        .execute()
    )
    case_rows = response.data

    if not case_rows:
        raise HTTPException(
            status_code=500,
            detail="Failed to create SOS case in database"
        )

    if case_rows and safety_decision:
        try:
            record_safety_decision(case_rows[0]["id"], safety_decision)
        except Exception:
            pass

    return {
        "message": "SOS created successfully",
        "severity": severity,
        "severity_confidence": severity_confidence,
        "safety": safety_decision,
        "case": case_rows
    }
def _existing_assignment_response(case_id, responder_id, message, *, duplicate=False):
    """Return the same responder fields used by a new dispatch response."""
    rows = (supabase.table("responders").select("id,name,phone")
            .eq("id", responder_id).execute().data or [])
    dispatches = (supabase.table("dispatch_requests")
                  .select("distance_km,eta_minutes,status")
                  .eq("case_id", case_id).eq("responder_id", responder_id)
                  .in_("status", ["pending", "accepted", "assigned", "en_route"])
                  .limit(1).execute().data or [])
    responder = rows[0] if rows else {"id": responder_id}
    if dispatches:
        responder = {**responder, **dispatches[0]}
    return {
        "message": message, "case_id": case_id, "responder_id": responder_id,
        "responder_assigned": True, "responder": responder, "duplicate": duplicate,
    }


@app.post("/dispatch/{case_id}")
def dispatch_responder(case_id: str, idempotency_key: str | None = None):

    if not _db_ok():
        raise HTTPException(
            status_code=503,
            detail="Database unavailable. Supabase connection required."
        )

    # 1. Get the emergency case
    case_response = (
        supabase
        .table("cases")
        .select("*")
        .eq("id", case_id)
        .execute()
    )

    if not case_response.data:
        raise HTTPException(
            status_code=404,
            detail="Emergency case not found"
        )

    case = case_response.data[0]

    # If a responder is already assigned, don't assign another one
    if case.get("responder_id"):
        return _existing_assignment_response(case_id, case["responder_id"], "Responder already assigned")

    patient_lat = case["latitude"]
    patient_lon = case["longitude"]

    # 2. Get available responders
    responders_response = (
        supabase
        .table("responders")
        .select("*")
        .eq("availability_status", "available")
        .execute()
    )

    responders = responders_response.data or []

    if not responders:
        return {
            "message": "No available responders found",
            "case_id": case_id,
            "responder_assigned": False
        }

    # 3. Select best responder using routing service (road ETA, fallback to distance)
    best_responder, best_info = select_best_responder(responders, patient_lat, patient_lon)
    if best_responder is None:
        return {
            "message": "Unable to assign responder",
            "case_id": case_id,
            "responder_assigned": False
        }

    best_distance = best_info["distance_km"]
    best_eta = best_info.get("duration_min")
    responder_id = best_responder["id"]

    # 4. Atomic assignment via the transactional database RPC.
    result = atomic_assign(
        supabase, case_id, best_responder, best_distance, best_eta, idempotency_key
    )

    if result.get("status") == "duplicate":
        existing = (supabase.table("dispatch_requests").select("case_id")
                    .eq("id", result.get("dispatch_id")).execute().data or [])
        if not existing or str(existing[0]["case_id"]) != case_id:
            raise HTTPException(status_code=409, detail="Idempotency key belongs to another case")
        return _existing_assignment_response(case_id, result["responder_id"],
                                             "Duplicate dispatch request", duplicate=True)

    if result.get("status") == "already_assigned":
        return _existing_assignment_response(case_id, result["responder_id"], "Responder already assigned")

    if result.get("status") != "assigned":
        if result.get("status") == "case_not_found":
            raise HTTPException(status_code=404, detail="Emergency case not found")
        raise HTTPException(status_code=409, detail="Case or responder is no longer available for dispatch")

    return {
        "message": "Responder automatically assigned",
        "case_id": case_id,
        "responder_assigned": True,
        "responder": {
            "id": responder_id,
            "name": best_responder.get("name"),
            "phone": best_responder.get("phone"),
            "distance_km": best_distance,
            "eta_minutes": best_eta,
            "status": "accepted"
        },
        "routing": best_info,
        "dispatch_result": result,
    }
@app.post("/dispatch-request/{request_id}/accept")
def accept_dispatch_request(request_id: str):

    if not _db_ok():
        raise HTTPException(
            status_code=503,
            detail="Database unavailable. Supabase connection required."
        )

    result = supabase.rpc("accept_dispatch_atomic", {"p_request_id": request_id}).execute().data
    error = result.get("error")
    if error:
        code = 404 if error in {"request_not_found", "case_not_found"} else 409
        raise HTTPException(status_code=code, detail=error)
    return {"message": "Responder accepted the emergency", **result}
@app.post("/hospital/{case_id}")
async def find_nearest_hospital(case_id: str):

    if not _db_ok():
        raise HTTPException(
            status_code=503,
            detail="Database unavailable. Supabase connection required."
        )

    # 1. Get emergency case
    case_response = (
        supabase
        .table("cases")
        .select("*")
        .eq("id", case_id)
        .execute()
    )

    if not case_response.data:
        raise HTTPException(
            status_code=404,
            detail="Emergency case not found"
        )

    case = case_response.data[0]

    patient_lat = case["latitude"]
    patient_lon = case["longitude"]

    # 2. Find hospitals with emergency service
    hospitals_response = (
        supabase
        .table("hospitals")
        .select("*")
        .eq("emergency_available", True)
        .execute()
    )

    hospitals = hospitals_response.data

    if not hospitals:
        return {
            "message": "No emergency hospitals available",
            "case_id": case_id
        }

    # 3. Calculate road distance to each hospital (separate from responder ETA)
    hospital_distances = []

    for hospital in hospitals:

        info = calculate_patient_to_hospital_eta(
            patient_lat,
            patient_lon,
            hospital["latitude"],
            hospital["longitude"],
        )

        hospital_distances.append({
            "hospital": hospital,
            "distance_km": info["distance_km"],
            "eta_minutes": info.get("duration_min"),
            "routing": info,
        })

    # 4. Select nearest hospital by road ETA when available, else by distance.
    def _hospital_key(x):
        eta = x.get("eta_minutes")
        if eta is not None:
            return (0, eta)
        return (1, x["distance_km"])

    nearest = min(
        hospital_distances,
        key=_hospital_key
    )

    selected_hospital = nearest["hospital"]
    distance = nearest["distance_km"]
    eta = nearest.get("eta_minutes")

    # 5. Save hospital in the emergency case
    supabase.table("cases").update({
        "hospital_id": selected_hospital["id"]
    }).eq("id", case_id).execute()

    # 6. Broadcast hospital assignment via WebSocket for real-time dashboard
    try:
        await _manager.broadcast({
            "type": "hospital_assigned",
            "case_id": case_id,
            "hospital_id": selected_hospital["id"],
            "hospital_name": selected_hospital.get("name"),
            "hospital_latitude": selected_hospital.get("latitude"),
            "hospital_longitude": selected_hospital.get("longitude"),
            "distance_km": distance,
            "eta_minutes": eta,
            "timestamp": datetime.now(timezone.utc).isoformat()
        })
    except Exception:
        pass  # WebSocket not configured yet

    return {
        "message": "Nearest hospital selected successfully",
        "case_id": case_id,
        "hospital": selected_hospital,
        "distance_km": distance,
        "eta_minutes": eta,
    }
@app.get("/hospital-prebrief/{case_id}")
def hospital_prebrief(case_id: str):

    if not _db_ok():
        raise HTTPException(
            status_code=503,
            detail="Database unavailable. Supabase connection required."
        )

    case_response = (
        supabase.table("cases")
        .select("*")
        .eq("id", case_id)
        .execute()
    )

    if not case_response.data:
        raise HTTPException(status_code=404, detail="Emergency case not found")

    case = case_response.data[0]

    # Get responder
    responder = None
    eta_minutes = None

    if case.get("responder_id"):

        responder_response = (
            supabase.table("responders")
            .select("*")
            .eq("id", case["responder_id"])
            .execute()
        )

        if responder_response.data:
            responder = responder_response.data[0]

        # Get accepted dispatch request and ETA
        dispatch_response = (
            supabase.table("dispatch_requests")
            .select("eta_minutes, distance_km")
            .eq("case_id", case_id)
            .eq("responder_id", case["responder_id"])
            .in_("status", ["accepted", "assigned", "en_route"])
            .execute()
        )

        if dispatch_response.data:
            eta_minutes = dispatch_response.data[0]["eta_minutes"]

    # Get hospital
    hospital = None

    if case.get("hospital_id"):

        hospital_response = (
            supabase.table("hospitals")
            .select("*")
            .eq("id", case["hospital_id"])
            .execute()
        )

        if hospital_response.data:
            hospital = hospital_response.data[0]

    return {
        "message": "Hospital pre-brief generated successfully",

        "case": {
            "case_id": case["id"],
            "emergency_type": case["emergency_type"],
            "symptoms": case["symptoms"],
            "severity": case["severity"],
            "status": case.get("status", "active"),
            "patient_location": {
                "latitude": case["latitude"],
                "longitude": case["longitude"]
            }
        },

        "responder": responder,

        "transport": {
            "eta_minutes": eta_minutes
        },

        "hospital": hospital
    }


@app.get("/")
def home():
    return {
        "message": "RapidCare Backend is running!"
    }


@app.get("/test-db")
def test_database():

    if not _db_ok():
        raise HTTPException(
            status_code=503,
            detail="Database unavailable. Supabase connection required."
        )

    return {"message": "Supabase connection successful"}

@app.websocket("/ws/hospital/{case_id}")
async def hospital_websocket(websocket: WebSocket, case_id: str):
    await _manager.connect(websocket, case_id)
    try:
        while True:
            # Keep connection alive, wait for client messages or just maintain
            data = await websocket.receive_json()
            # Could handle specific client requests here
    except Exception:
        await _manager.disconnect(websocket)


@app.get("/route-test")
def route_test():
    api_key = os.getenv("OPENROUTESERVICE_API_KEY")

    if not api_key:
        raise HTTPException(
            status_code=500,
            detail="OpenRouteService API key not loaded"
    )

    ors_client = openrouteservice.Client(
    key=api_key
)

    # Example coordinates
    # [longitude, latitude]
    patient = (83.3956, 18.1066)
    responder = (83.41, 18.12)

    try:
        
        
        route = ors_client.directions(
            coordinates=[
                responder,
                patient
            ],
            profile="driving-car",
            format="geojson"
        )

        summary = route["features"][0]["properties"]["summary"]

        distance_km = round(
            summary["distance"] / 1000,
            2
        )

        duration_minutes = round(
            summary["duration"] / 60,
            1
        )

        return {
            "message": "Route calculated successfully",
            "distance_km": distance_km,
            "eta_minutes": duration_minutes
        }

    except Exception as e:
        raise HTTPException(
            status_code=500,
            detail=str(e)
        )
@app.post("/case/{case_id}/en-route")
async def responder_en_route(case_id: str):
    return await _transition_case(case_id, "en_route")


async def _transition_case(case_id: str, status: str):
    if not _db_ok():
        raise HTTPException(status_code=503, detail="Database unavailable. Supabase connection required.")
    result = supabase.rpc("transition_case_atomic", {
        "p_case_id": case_id, "p_status": status,
    }).execute().data
    if result.get("error") == "case_not_found":
        raise HTTPException(status_code=404, detail="Emergency case not found")
    if result.get("error"):
        raise HTTPException(status_code=400, detail=f"Illegal transition from {result.get('current_status')} to {status}")
    await _manager.broadcast({
        "type": "status_update", "case_id": case_id, "status": status,
        "timestamp": datetime.now(timezone.utc).isoformat(),
    })
    return {"message": f"Case status updated to {status}", **result}
@app.post("/case/{case_id}/status")
async def update_case_status(case_id: str, status: str):

    allowed_statuses = {
        "arrived",
        "completed",
        "cancelled"
    }

    if status not in allowed_statuses:
        raise HTTPException(
            status_code=400,
            detail=f"Invalid status. Use: {', '.join(allowed_statuses)}"
        )

    return await _transition_case(case_id, status)
class SMSNotifyRequest(BaseModel):
    case_id: str
    recipient: str | None = None


@app.post("/sms-notify")
def send_sms_notification(request: SMSNotifyRequest):
    """Send SMS notification with case details and persist a record."""
    if not _db_ok():
        raise HTTPException(
            status_code=503,
            detail="Database unavailable. Supabase connection required."
        )
    case_id = request.case_id
    if not case_id:
        raise HTTPException(status_code=400, detail="case_id required")

    case_response = (
        supabase.table("cases").select("*").eq("id", case_id).execute()
    )
    if not case_response.data:
        raise HTTPException(status_code=404, detail="Case not found")
    case = case_response.data[0]

    recipient = request.recipient or os.getenv("TWILIO_RECIPIENT_NUMBER")
    if not recipient or not recipient.startswith("+"):
        raise HTTPException(status_code=400, detail="A valid international recipient number is required")
    if not sms_configured():
        raise HTTPException(status_code=503, detail="SMS provider is not configured")
    body = (
        f"Emergency case {case_id}: {case.get('severity')} severity. "
        f"Coords: {case.get('latitude')}, {case.get('longitude')}"
    )

    # Claim the case before contacting the provider. A unique constraint on
    # idempotency_key serializes concurrent requests; uncertain attempts are
    # never retried automatically because the provider may have accepted them.
    try:
        claim = supabase.table("sms_notifications").insert({
            "case_id": case_id,
            "recipient": recipient,
            "provider": "twilio",
            "message_status": "submitting",
            "idempotency_key": case_id,
            "updated_at": datetime.now(timezone.utc).isoformat(),
        }).execute()
    except Exception:
        try:
            previous = (supabase.table("sms_notifications")
                        .select("recipient,provider,provider_sid,message_status")
                        .eq("idempotency_key", case_id).execute().data or [])
        except Exception:
            previous = []
        if not previous:
            raise HTTPException(status_code=503, detail="Could not reserve SMS submission")
        if previous[0]["recipient"] != recipient:
            raise HTTPException(status_code=409, detail="An SMS was already requested for a different recipient")
        return {"message": "SMS submission already requested", "provider": previous[0]["provider"],
                "status": previous[0]["message_status"], "provider_sid": previous[0]["provider_sid"],
                "duplicate": True, "requires_manual_setup": False}
    if not claim.data:
        raise HTTPException(status_code=503, detail="Could not reserve SMS submission")

    result = send_sms(recipient, body, idempotency_key=case_id)
    try:
        supabase.table("sms_notifications").update({
            "provider_sid": result.get("provider_sid"),
            "message_status": result.get("status", "unknown"),
            "updated_at": datetime.now(timezone.utc).isoformat(),
        }).eq("id", claim.data[0]["id"]).execute()
    except Exception:
        # Do not repeat the submission: its outcome may be unknown.
        raise HTTPException(status_code=503, detail="SMS outcome could not be recorded; do not retry automatically")

    return {
        "message": "SMS submission executed",
        "provider": result.get("provider"),
        "status": result.get("status"),
        "reason": result.get("reason"),
        "provider_sid": result.get("provider_sid"),
        "requires_manual_setup": not sms_configured(),
    }


@app.post("/sms/webhook")
async def twilio_webhook(request: Request):
    """Twilio delivery status callback."""
    form = await request.form()
    params = dict(form)
    signature = request.headers.get("X-Twilio-Signature", "")
    url = str(request.url)
    if not validate_webhook_signature(url, params, signature):
        raise HTTPException(status_code=403, detail="Invalid webhook signature")
    msg_sid = params.get("MessageSid")
    status = map_twilio_status(params.get("MessageStatus", ""))
    # Best-effort DB update
    try:
        if _db_ok() and msg_sid:
            supabase.table("sms_notifications").update({
                "message_status": status,
                "updated_at": datetime.now(timezone.utc).isoformat(),
            }).eq("provider_sid", msg_sid).execute()
    except Exception:
        pass
    return {"status": "received"}


@app.get("/analytics")
def get_analytics():
    if not _db_ok():
        raise HTTPException(
            status_code=503,
            detail="Database unavailable. Supabase connection required."
        )

    cases_response = (
        supabase
        .table("cases")
        .select("id, severity, status, created_at")
        .execute()
    )
    cases = cases_response.data or []

    if not cases:
        return {
            "message": "Analytics generated successfully",
            "total_cases": 0,
            "severity_distribution": {
                "High": 0,
                "Medium-High": 0,
                "Medium": 0,
                "Low-Medium": 0,
                "Low": 0,
            },
            "status_distribution": {},
        }

    total_cases = len(cases)

    severity_counts = {
        "High": 0,
        "Medium-High": 0,
        "Medium": 0,
        "Low-Medium": 0,
        "Low": 0,
    }

    status_counts = {}

    for case in cases:
        severity = case.get("severity")
        status = case.get("status")

        if severity in severity_counts:
            severity_counts[severity] += 1

        if status:
            status_counts[status] = status_counts.get(status, 0) + 1

    return {
        "message": "Analytics generated successfully",
        "total_cases": total_cases,
        "severity_distribution": severity_counts,
        "status_distribution": status_counts,
    }

@app.get("/responder/{responder_id}/cases")
async def get_responder_cases(responder_id: str):

    if not _db_ok():
        raise HTTPException(
            status_code=503,
            detail="Database unavailable. Supabase connection required."
        )

    response = (
        supabase
        .table("cases")
        .select("id, severity, status, emergency_type, symptoms, latitude, longitude, created_at")
        .eq("responder_id", responder_id)
        .not_.in_("status", ["completed", "cancelled"])
        .execute()
    )
    cases = response.data or []
    return {"cases": cases}


@app.get("/emergency-fallback/{case_id}")
def emergency_fallback(case_id: str):

    if not _db_ok():
        raise HTTPException(
            status_code=503,
            detail="Database unavailable. Supabase connection required."
        )

    case_response = (
        supabase.table("cases")
        .select("*")
        .eq("id", case_id)
        .execute()
    )

    if not case_response.data:
        raise HTTPException(
            status_code=404,
            detail="Emergency case not found"
        )

    case = case_response.data[0]

    # Get available responders
    responders_response = (
        supabase.table("responders")
        .select("name, phone, latitude, longitude, responder_type")
        .eq("availability_status", "available")
        .execute()
    )

    responders = responders_response.data

    return {
        "message": "Emergency fallback information generated",
        "case_id": case_id,
        "emergency_type": case["emergency_type"],
        "severity": case["severity"],
        "patient_location": {
            "latitude": case["latitude"],
            "longitude": case["longitude"]
        },
        "emergency_contacts": responders
    }




# WebSocket management for real-time hospital/dashboard tracking
class manager:
    def __init__(self):
        self.active_connections: dict = {}

    async def connect(self, websocket, case_id):
        await websocket.accept()
        self.active_connections[websocket] = case_id

    async def disconnect(self, websocket):
        self.active_connections.pop(websocket, None)

    async def broadcast(self, message: dict):
        for connection, case_id in list(self.active_connections.items()):
            if case_id != message.get("case_id"):
                continue
            try:
                await connection.send_json(message)
            except Exception:
                await self.disconnect(connection)

_manager = manager()

def _is_image(image_bytes: bytes) -> bool:
    """True if the bytes actually decode as an image Pillow understands."""
    try:
        with Image.open(io.BytesIO(image_bytes)) as probe:
            probe.verify()
        return True
    except Exception:
        return False


@app.post("/classify-injury")
async def classify_injury_endpoint(file: UploadFile = File(...)):
    """
    Accept an image file, run the wound/injury classifier, and return
    the predicted injury type with confidence score and per-class probabilities.
    """
    max_image_bytes = 10 * 1024 * 1024
    image_bytes = await file.read(max_image_bytes + 1)
    if len(image_bytes) > max_image_bytes:
        raise HTTPException(status_code=413, detail="Image exceeds the 10 MB limit")

    if not image_bytes:
        raise HTTPException(status_code=400, detail="Uploaded file is empty")

    # Validate the bytes themselves rather than the declared content type:
    # several multipart clients (e.g. Dart's http MultipartFile.fromPath) send
    # "application/octet-stream" for real photos, so the header is unreliable.
    if not _is_image(image_bytes):
        raise HTTPException(status_code=400, detail="Uploaded file must be an image")

    try:
        result = classify_injury(image_bytes)
        return {
            "message": "Classification successful",
            **result,
        }
    except FileNotFoundError as exc:
        raise HTTPException(status_code=500, detail=str(exc))
    except Exception as exc:
        raise HTTPException(status_code=500, detail=f"Classification failed: {exc}")
