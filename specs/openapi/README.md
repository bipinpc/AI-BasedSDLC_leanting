# OpenAPI Specification Index
**Insurance Claims - Speak to Human Adjuster**  
**Generated:** 23 February 2026  
**Version:** 1.0.0

---

## Overview

This directory contains OpenAPI 3.0.0 specifications for the core microservices supporting the AI-to-human escalation system. These specifications are machine-readable, implementation-ready contracts defining request/response formats, authentication, error handling, and SLA requirements.

**Service Coverage:**

- ✅ EscalationService - POST /escalations/evaluate, POST /escalations/confirm
- ✅ HandoffService (AdjusterContextService) - GET /cases/{caseId}/unified-context, GET /cases/{caseId}/unified-context?search=

**Not Yet Documented:**

- ConversationLogService (internal service - event store read/write)
- Claims Database Service (internal data access)
- Fraud Detection Service (external dependency)

---

## Service Specifications

### 1. [escalation-service-api.yaml](escalation-service-api.yaml)

**Purpose:** Orchestrate AI-to-human escalation

**Maps to:** Feature F1 (Intelligent Escalation & Conversation Handoff Service)

**Priority:** HIGHEST  
**Phase:** Phase 1 (Weeks 1-8)

**Endpoints:**
| Method | Path | Purpose | SLA |
|--------|------|---------|-----|
| `POST` | `/api/v1/escalations/evaluate` | Determine if conversation should escalate | 2s (P99) |
| `POST` | `/api/v1/escalations/confirm` | Confirm adjuster assignment and publish events | 500ms (P99) |
| `GET` | `/health` | Service healthcheck | Immediate |
| `GET` | `/health/ready` | Kubernetes readiness probe | Immediate |

**Key Responsibilities:**

- Real-time escalation trigger detection (explicit request, sentiment, system failures)
- Adjuster queue routing based on claim complexity
- Event publishing for audit and operations visibility
- Authorization enforcement (OAuth2 + RBAC)

**Dependencies:**

- **Internal:** ConversationLogService, ClaimsDatabase
- **External:** Sentiment analysis model, Adjuster availability service, Kafka message broker

**Example Flow - Trigger Evaluation:**
```
1. Chatbot → POST /escalations/evaluate
   {conversationId, userId, claimId, conversationState}
   
2. Service evaluates:
   - Explicit escalation request in last message?
   - Sentiment trend (frustrated, negative)?
   - System failures (intent recognition fails 3+ times)?
   
3. Returns escalationId + triggers + recommendedQueue + priority
   {shouldEscalate: true, priority: "urgent", triggers: [{type: "explicit_request", confidence: 0.99}]}
```

**Security:**

- **Auth:** OAuth2 Bearer Token (JWT, RS256)
- **Auth Level:** Service-to-service calls
- **Token Lifetime:** 1 hour
- **Validation Point:** API Gateway + Service-level checks

**Scaling:**

- **Type:** Horizontal (3-10 instances, auto-scale on queue depth)
- **Load Balancer:** Round-robin
- **SLA Targets:** 99.9% availability, <2s P99 latency, <0.01% error rate

---

### 2. [handoff-service-api.yaml](handoff-service-api.yaml)

**Purpose:** Provide unified case context for human adjuster assessment

**Maps to:** Feature F2 (Adjuster Unified Case Display & Context API)

**Priority:** HIGH  
**Phase:** Phase 2 (Weeks 9-14)  
**Depends On:** F1 (Escalation Service), ConversationLogService

**Endpoints:**
| Method | Path | Purpose | SLA (Cached) | SLA (Uncached) |
|--------|------|---------|------|---|
| `GET` | `/api/v1/cases/{caseId}/unified-context` | Retrieve complete case context | 500ms (P99) | 2s (P99) |
| `GET` | `/api/v1/cases/{caseId}/unified-context?search=keyword` | Full-text search conversation | N/A | 1s (P99) |
| `GET` | `/health` | Service healthcheck | Immediate | - |
| `GET` | `/health/ready` | Kubernetes readiness probe | Immediate | - |

**Key Responsibilities:**

- Unified read-optimized case view (conversation + claim + escalation metadata)
- Data pre-extraction and validation
- Full-text conversation search (Elasticsearch)
- Adjuster experience enhancements (sentiment markers, key data points, frustration indicators)

**Dependencies:**

- **Internal:** ConversationLogService, ClaimsDatabase, FraudDetectionService
- **External:** Redis cache (300s TTL), Elasticsearch full-text index

**Example Response - Unified Context:**
```json
{
  "caseId": "770e8400-e29b-41d4-a716-446655440002",
  "policyholder": {
    "name": "John Smith",
    "policyId": "POL-2024-123456",
    "accountStatus": "active"
  },
  "claim": {
    "type": "auto-collision",
    "status": "pending_assessment",
    "reportedDamageAmount": 8500.00,
    "deductible": 1000
  },
  "escalationMetadata": {
    "escalationReason": "Customer frustration with response time",
    "priority": "urgent",
    "assignedAdjuster": "James Smith"
  },
  "conversation": {
    "messageCount": 18,
    "sentimentTrend": "declining",
    "extractedData": {...},
    "transcript": [...]
  },
  "fraudSignals": {
    "riskLevel": "low",
    "overallConfidence": 0.95,
    "indicators": []
  }
}
```

**Example Search Query:**
```
GET /api/v1/cases/{caseId}/unified-context?search=repair timeline

Response: 3 matching messages with relevance scores, highlights, and context snippets
```

**Security:**
- **Auth:** OAuth2 Bearer Token (JWT, RS256)
- **Scopes Required:** `claims:read`, `conversation:read`
- **Roles Required:** adjuster, supervisor, or operations
- **RBAC Enforcement:** Adjuster must be assigned to case's escalation queue
- **Audit:** All case accesses logged with timestamp, actor, action

**Caching Strategy:**
- **Pattern:** Cache-aside
- **Store:** Redis
- **TTL:** 300 seconds (5 minutes)
- **Invalidation:** Event-driven (on conversation.updated event)
- **Cache Key:** `case_{caseId}_unified_context`

**Scaling:**
- **Type:** Horizontal (2-6 instances, auto-scale on API request rate)
- **Load Balancer:** Round-robin
- **Cache Hit Rate Target:** 85%+
- **SLA Targets:** 99.5% availability, 500ms cached / 2s uncached, <0.05% error rate

---

## Architecture Integration

### Message Flow: Escalation → Handoff

```
STEP 1: ESCALATION EVALUATION (F1 - EscalationService)
┌─────────────────────┐
│  Chatbot Platform   │
└──────────┬──────────┘
           │
           │ POST /escalations/evaluate
           ▼
┌─────────────────────────────────────┐
│  EscalationService                  │
│  - Analyze conversation state       │
│  - Evaluate escalation triggers     │
│  - Check adjuster availability      │
│  - Select best queue                │
└──────────┬──────────────────────────┘
           │
           │ escalationId + shouldEscalate + recommendedQueue
           ▼
┌─────────────────────┐
│  Chatbot UI         │
│  "Connecting to..." │
└─────────────────────┘

STEP 2: ESCALATION CONFIRMATION & ROUTING
┌─────────────────────┐
│  Escalation Router  │
│  (AI Orchestrator)  │
└──────────┬──────────┘
           │
           │ POST /escalations/confirm
           │ {escalationId, adjusterAssignment, timestamp}
           ▼
┌──────────────────────────────────────┐
│  EscalationService                   │
│  - Assign to adjuster                │
│  - Publish escalation.assigned event │
└──────────┬──────────────────────────┘
           │
           │ Event: escalation.assigned
           ▼
┌────────────────────────────────────┐
│  Kafka Message Broker              │
│  Topic: escalation.assigned        │
│  Partition key: adjusterId         │
└──────────┬───────────────────────────┘
           │
           ├──► SLA Tracker (monitoring)
           ├──► Email Notifier (send invite)
           └──► Operations Dashboard
                (queue visibility)

STEP 3: HANDOFF & CONTEXT RETRIEVAL (F2 - HandoffService)
┌─────────────────────────────┐
│  Adjuster Dashboard         │
│  (Escalation Queue View)    │
└──────────┬──────────────────┘
           │
           │ GET /cases/{caseId}/unified-context
           │ Header: Authorization: Bearer <JWT>
           ▼
┌────────────────────────────────────────┐
│  API Gateway                           │
│  - Validate JWT signature              │
│  - Check rate limits                   │
│  - Verify RBAC (adjuster role)        │
│  - Route to HandoffService             │
└──────────┬─────────────────────────────┘
           │
           ▼
┌────────────────────────────────────┐
│  HandoffService                    │
│  - Check Redis cache               │
│  - If MISS: Aggregate from sources │
│    ├─► ConversationLogService      │
│    ├─► Claims Database             │
│    ├─► Fraud Detection Service     │
│    └─► Escalation metadata         │
│  - Apply sentiment/markers         │
│  - Return unified view             │
└──────────┬───────────────────────┘
           │
           │ Complete context + transcript + fraud signals
           ▼
┌──────────────────────────────┐
│  Adjuster UI                 │
│  - Conversation transcript   │
│  - Claim details             │
│  - Escalation metadata       │
│  - Search capability         │
└──────────────────────────────┘
```

### Event-Driven Communication

```
ESCALATION EVENTS → Kafka Topics → Multiple Subscribers

escalation.initiated
├─► subscribers: [operations_dashboard, sla_tracker, audit_logger]
├─► partition_key: userId
├─► retention: 30 days
└─► use_case: Real-time escalation monitoring, SLA tracking

escalation.assigned
├─► subscribers: [email_notifier, operations_dashboard]
├─► partition_key: adjusterId
├─► retention: 30 days
└─► use_case: Adjuster notifications, queue assignment tracking

escalation.acknowledged
├─► subscribers: [sla_tracker, audit_logger]
├─► partition_key: escalationId
├─► retention: 30 days
└─► use_case: Acknowledgment confirmation, SLA measurement

conversation.updated
├─► subscribers: [adjuster_context_service, search_indexer]
├─► partition_key: conversationId
├─► retention: 90 days
└─► use_case: Cache invalidation, Elasticsearch re-indexing

dead-letter
├─► subscribers: [operations_alerts]
├─► partition_key: none
├─► retention: 180 days
└─► use_case: Failed message handling, troubleshooting
```

---

## Data Models Referenced

### conversation_events (Event Store - Immutable)
```
Fields:
- eventId (UUID PK) - Unique event ID
- conversationId (UUID) - Groups messages
- eventType (ENUM) - message|analysis|escalation
- timestamp (TIMESTAMP) - Event occurred
- actor (ENUM) - policyholder|chatbot|system
- content (TEXT) - Message/event content
- contentHash (SHA-256) - Immutability guarantee
- metadata (JSONB) - Optional extra data
- createdAt (TIMESTAMP) - Record created
- createdBy (VARCHAR) - System/service created

Constraints:
- UNIQUE(eventId, contentHash) - Prevents tampering
- INDEX (conversationId, timestamp) - Fast retrieval
```

### escalations (Transactional)
```
Fields:
- escalationId (UUID PK)
- claimId (UUID FK)
- userId (UUID) - Policyholder
- conversationId (UUID) - To conversation_events
- triggerType (ENUM) - explicit_request|sentiment|system_failure|fraud
- triggerConfidence (DECIMAL 0-1.0)
- escalationTime (TIMESTAMP) - When it happened
- assignedQueue (VARCHAR) - Which queue
- assignedAdjusterId (UUID) - Assigned human
- assignmentTime (TIMESTAMP) - When assigned
- acknowledgedTime (TIMESTAMP) - When human saw it
- status (ENUM) - initiated|routed|assigned|acknowledged|completed|failed
- priority (ENUM) - urgent|high|normal|low
- createdAt (TIMESTAMP)
- updatedAt (TIMESTAMP)

Indexes:
- (claimId) - Claim lookup
- (userId) - User history
- (assignedAdjusterId) - Adjuster queue
- (status) - Status queries
```

### claims (Transactional)
```
Fields:
- claimId (UUID PK)
- policyId (VARCHAR) - Policy
- userId (UUID) - Policyholder
- claimType (ENUM) - auto_collision|property_damage|injury
- reportedDate (TIMESTAMP)
- incidentDate (DATE)
- incidentLocation (JSONB) - Address + GPS
- reportedDamageAmount (DECIMAL)
- coverageType (VARCHAR)
- status (ENUM) - pending_assessment|investigating|approved|denied|paid
- escalationId (UUID FK) - Link to escalations
- assignedAdjusterId (UUID) - Current adjuster
- createdAt (TIMESTAMP)
- updatedAt (TIMESTAMP)
```

---

## Authentication & Authorization

### OAuth2 + JWT Flow

1. **Token Issuance**
   - Issuer: `https://auth.insuranceco.com`
   - Algorithm: RS256 (RSA 2048-bit + SHA-256)
   - Audience: `insurance-api`
   - Lifetime: 1 hour
   - Refresh Token: 7 days

2. **JWT Payload Example**
   ```json
   {
     "iss": "https://auth.insuranceco.com",
     "aud": "insurance-api",
     "sub": "adjuster-unit-2-james-smith",
     "roles": ["adjuster"],
     "scopes": ["claims:read", "conversation:read"],
     "claimTypes": ["auto-collision", "property-damage"],
     "queues": ["complex-auto-claims"],
     "iat": 1708699445,
     "exp": 1708703045
   }
   ```

3. **Token Validation**
   - **Point:** API Gateway (first line)
   - **Checks:**
     - Signature verification (RS256)
     - Expiration (iat + 1 hour)
     - Audience match ("insurance-api")
     - Required scopes present

4. **RBAC Levels**
   - **API Gateway:** Route authorization
   - **Service Level:** Resource-specific checks (adjuster can only see assigned cases)
   - **Database Level:** Row-level security (queries filtered by adjusterId)

---

## Usage Examples

### Using Escalation Service API

**Evaluate Escalation Trigger:**
```bash
curl -X POST https://api.claims.insuranceco.com/api/v1/escalations/evaluate \
  -H "Authorization: Bearer <service_token>" \
  -H "Content-Type: application/json" \
  -d '{
    "conversationId": "550e8400-e29b-41d4-a716-446655440000",
    "userId": "660e8400-e29b-41d4-a716-446655440001",
    "claimId": "770e8400-e29b-41d4-a716-446655440002",
    "claimType": "auto-collision",
    "conversationState": {
      "messageCount": 8,
      "sentimentHistory": ["neutral", "neutral", "negative", "frustrated"],
      "lastMessage": "I need to speak to a human agent",
      "explicitEscalationRequest": true,
      "unrecognizedIntents": 0
    }
  }'

Response:
{
  "escalationId": "880e8400-e29b-41d4-a716-446655440003",
  "shouldEscalate": true,
  "triggers": [
    {"type": "explicit_request", "confidence": 0.99},
    {"type": "sentiment_frustrated", "confidence": 0.87}
  ],
  "recommendedQueue": {
    "queueId": "complex-auto-claims",
    "specialization": "auto-collision-complex",
    "currentWaitMinutes": 3
  },
  "priority": "urgent",
  "traceId": "990e8400-e29b-41d4-a716-446655440004",
  "timestamp": "2026-02-23T14:30:45Z"
}
```

**Confirm Escalation:**
```bash
curl -X POST https://api.claims.insuranceco.com/api/v1/escalations/confirm \
  -H "Authorization: Bearer <adjuster_token>" \
  -H "Content-Type: application/json" \
  -d '{
    "escalationId": "880e8400-e29b-41d4-a716-446655440003",
    "adjusterAssignment": "adjuster-unit-2-james-smith",
    "timestamp": "2026-02-23T14:31:15Z"
  }'

Response:
{
  "escalationId": "880e8400-e29b-41d4-a716-446655440003",
  "status": "assigned",
  "event": {
    "eventId": "aa0e8400-e29b-41d4-a716-446655440005",
    "escalationId": "880e8400-e29b-41d4-a716-446655440003",
    "eventType": "escalation_assigned",
    "timestamp": "2026-02-23T14:31:15Z"
  }
}
```

### Using Handoff Service API

**Retrieve Unified Case Context:**
```bash
curl -X GET https://api.claims.insuranceco.com/api/v1/cases/770e8400-e29b-41d4-a716-446655440002/unified-context \
  -H "Authorization: Bearer <adjuster_token>" \
  -H "X-Correlation-ID: 99999999-9999-4999-9999-999999999999"

Response:
{
  "caseId": "770e8400-e29b-41d4-a716-446655440002",
  "policyholder": {
    "name": "John Smith",
    "email": "john.smith@email.com",
    "policyId": "POL-2024-123456",
    "accountStatus": "active"
  },
  "claim": {
    "type": "auto-collision",
    "status": "pending_assessment",
    "reportedDamageAmount": 8500.00,
    "deductible": 1000
  },
  "escalationMetadata": {
    "priority": "urgent",
    "assignedAdjuster": "James Smith",
    "assignmentTime": "2026-02-23T14:31:15Z"
  },
  "conversation": {
    "messageCount": 18,
    "sentimentTrend": "declining",
    "transcript": [...]
  },
  "fraudSignals": {
    "riskLevel": "low",
    "overallConfidence": 0.95
  }
}
```

**Search Conversation Transcript:**
```bash
curl -X GET "https://api.claims.insuranceco.com/api/v1/cases/770e8400-e29b-41d4-a716-446655440002/unified-context/search?search=repair%20timeline&limit=10" \
  -H "Authorization: Bearer <adjuster_token>"

Response:
{
  "query": "repair timeline",
  "totalResults": 3,
  "results": [
    {
      "messageId": "msg-008",
      "timestamp": "2026-02-21T10:15:30Z",
      "actor": "policyholder",
      "content": "When can I expect the repair to be completed?",
      "sentiment": "neutral",
      "relevanceScore": 0.95,
      "context": "...When can I expect the <mark>repair</mark> to be completed?..."
    }
  ],
  "processingTimeMs": 250
}
```

---

## Error Handling

### Error Response Format

All services return consistent error responses:

```json
{
  "error": "error_code",
  "message": "Human-readable description",
  "traceId": "unique-request-id-for-debugging",
  "details": {
    "field": "optional additional context"
  }
}
```

### Common Error Codes

| Code | HTTP | Meaning | Example |
|------|------|---------|----------|
| `invalid_request` | 400 | Request validation failed | Missing required field |
| `unauthenticated` | 401 | JWT missing or invalid | Token expired |
| `authorization_denied` | 403 | Insufficient role/scope | Adjuster not authorized for claim type |
| `case_not_found` | 404 | Resource doesn't exist | caseId doesn't match any case |
| `escalation_not_found` | 404 | Escalation not found | escalationId doesn't exist |
| `escalation_already_confirmed` | 409 | Conflict with current state | Can't confirm already-confirmed escalation |
| `internal_error` | 500 | Service failure | Sentiment service unavailable |

### Retry Logic

**Retryable Errors (with exponential backoff):**
- 500 Internal Server Error
- 503 Service Unavailable
- 429 Rate Limited (Too Many Requests)

**Non-Retryable:**
- 400 Bad Request
- 401 Unauthorized
- 403 Forbidden
- 404 Not Found

**Recommendation:** Implement exponential backoff with jitter
```
Attempt 1: Wait 100ms + random(0-50ms)
Attempt 2: Wait 200ms + random(0-100ms)
Attempt 3: Wait 400ms + random(0-200ms)
Max Attempts: 3
```

---

## Rate Limiting

### API Gateway Rate Limits

| Role | Requests/Second | Burst | Throttle Response |
|------|-----------------|-------|-------------------|
| system_service | 1000 | 100 | 429 (Retry-After: 5s) |
| adjuster | 100 | 20 | 429 (Retry-After: 2s) |
| supervisor | 200 | 40 | 429 (Retry-After: 2s) |

### Rate Limit Headers

```
X-RateLimit-Limit: 100
X-RateLimit-Remaining: 95
X-RateLimit-Reset: 1708704000
```

---

## Monitoring & Observability

### Key Metrics to Instrument

**EscalationService:**
- `escalation.evaluate.latency_ms` (histogram, P50/P95/P99)
- `escalation.evaluate.triggers_detected` (counter by trigger type)
- `escalation.confirm.latency_ms` (histogram)
- `escalation.event_published_to_kafka` (counter by topic)
- `escalation.errors` (counter by error code)

**HandoffService:**
- `handoff.unified_context.latency_ms` (histogram, split by cache hit/miss)
- `handoff.cache_hit_rate` (gauge)
- `handoff.elasticsearch_search.latency_ms` (histogram)
- `handoff.authorization_denied` (counter)
- `handoff.errors` (counter by error code)

### Logging Requirements

**Log Levels:**
- **ERROR:** Failed requests, authorization denied, dependency failures
- **WARN:** Slow requests (>1s), cache misses, retries
- **INFO:** Request summary (method, path, status, latency, actor_id)
- **DEBUG:** Trigger evaluation details, cache operations (for troubleshooting)

**Log Fields:**
- `timestamp` (ISO-8601)
- `trace_id` (UUID)
- `request_id` (UUID)
- `service` (escalation|handoff)
- `method` (GET|POST)
- `path` (/escalations/evaluate|etc.)
- `status_code` (200|400|etc.)
- `latency_ms` (integer)
- `actor` (service|adjuster_id|etc.)
- `resource` (escalationId|caseId|etc.)
- `error` (if applicable)

---

## Deployment Prerequisites

### Before Deploying EscalationService (Phase 1)
- [ ] Kafka brokers configured (5 topics created)
- [ ] OAuth2 authorization server operational
- [ ] Sentiment analysis model deployed
- [ ] ConversationLogService ready
- [ ] Database schemas created (escalations, conversation_events)
- [ ] Load balancer configured (3+ instance capacity)
- [ ] Monitoring/alerting setup (Prometheus + Grafana)

### Before Deploying HandoffService (Phase 2)
- [ ] EscalationService stable (>99.9% uptime)
- [ ] Redis cluster configured (300s TTL policy)
- [ ] Elasticsearch cluster configured (conversation index)
- [ ] Database schemas verified (all 3 tables)
- [ ] Load balancer configured (2+ instance capacity)
- [ ] Cache preload strategy defined
- [ ] Search index warming plan ready

---

## CI/CD Integration

### Validation in CI Pipeline

```yaml
# Pre-deployment checks
- validate-openapi-syntax
- check-security-schemes
- test-auth-examples
- test-error-responses
- measure-response-time-examples
- validate-schema-references
- check-example-correctness
```

### Code Generation

These specs can be used to generate:
- **Server:** Spring Boot, Node.js Express, Flask stubs
- **Client:** Python SDK, Java SDK, JavaScript/TypeScript SDK
- **Documentation:** Interactive Swagger/Redoc
- **Contract Tests:** Pact/Dredd test suites

**Recommended Tools:**
- `openapi-generator-cli` (generate server stubs)
- `prism` (mock server for testing)
- `dredd` (test against OpenAPI specs)

---

## Version History

| Version | Date | Changes |
|---------|------|---------|
| 1.0.0 | 2026-02-23 | Initial OpenAPI 3.0.0 specs for F1 & F2 services |

---

## Support & Questions

- **Documentation:** [docs.insuranceco.com](https://docs.insuranceco.com)
- **Slack:** #escalation-service, #handoff-service
- **Issues:** Submit via internal issue tracker
- **On-Call:** PagerDuty escalation-service-oncall
