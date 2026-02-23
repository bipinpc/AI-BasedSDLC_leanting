# Escalation Service API - Complete Contract Documentation

**Version**: 1.0.0  
**Last Updated**: January 2024  
**Status**: Production-Ready  
**Framework**: OpenAPI 3.0.0

---

## Table of Contents

1. [Overview](#overview)
2. [Quick Start](#quick-start)
3. [API Endpoints](#api-endpoints)
4. [Request/Response Examples](#requestresponse-examples)
5. [Authentication & Security](#authentication--security)
6. [Error Handling](#error-handling)
7. [State Machine](#state-machine)
8. [SLA Specifications](#sla-specifications)
9. [Rate Limiting](#rate-limiting)
10. [Integration Guide](#integration-guide)
11. [Deployment Considerations](#deployment-considerations)

---

## Overview

The **Escalation Service API** manages intelligent AI-to-human escalation for insurance claims conversations. It detects escalation triggers, routes to appropriate adjuster queues, and maintains complete audit trails.

### Key Capabilities

| Feature | Description |
|---------|-------------|
| **Trigger Detection** | Explicit requests, sentiment analysis, system failures, fraud indicators |
| **Intelligent Routing** | Queue-based assignment with load balancing and skill-based matching |
| **Event Sourcing** | Immutable audit trail with compliance support (HIPAA, SOX, GDPR) |
| **SLA Monitoring** | Real-time deadline tracking and breach detection |
| **Context Preservation** | Conversation history and metadata passed to human adjuster |

### Architecture Integration

```
┌─────────────┐
│   Chatbot   │
│   Engine    │
└──────┬──────┘
       │
       ├─── POST /escalations/evaluate
       │    (trigger detection)
       │
       ├─── POST /escalations/confirm
       │    (routing & assignment)
       │
       └─── GET /escalations/{id}
            (status polling)

┌─────────────────────────────────┐
│   Escalation Service (This API)  │
│                                 │
│ - Event Sourcing (PostgreSQL)   │
│ - Kafka Message Broker          │
│ - Redis Cache (300s TTL)        │
│ - Elasticsearch (context search)|
└─────────────────────────────────┘
       │
       └─── Handoff Service
            (context delivery to adjuster)
```

---

## Quick Start

### 1. Evaluate Escalation

**Scenario**: Chatbot detects potential escalation trigger and requests evaluation.

```bash
curl -X POST https://api.claims.insuranceco.com/api/v1/escalations/evaluate \
  -H "Authorization: Bearer {JWT_TOKEN}" \
  -H "Content-Type: application/json" \
  -d '{
    "conversationId": "550e8400-e29b-41d4-a716-446655440000",
    "userId": "660e8400-e29b-41d4-a716-446655440001",
    "claimId": "770e8400-e29b-41d4-a716-446655440002",
    "claimType": "auto-collision",
    "conversationState": {
      "messageCount": 15,
      "lastMessage": "I need to speak to a human immediately!",
      "explicitEscalationRequest": true,
      "sentimentHistory": ["neutral", "neutral", "negative", "frustrated", "frustrated"],
      "unrecognizedIntents": 0
    }
  }'
```

**Response** (200 OK):
```json
{
  "escalationId": "550e8400-e29b-41d4-a716-446655440100",
  "conversationId": "550e8400-e29b-41d4-a716-446655440000",
  "status": "initiated",
  "triggerType": "explicit_request",
  "triggerConfidence": 0.99,
  "priority": "high",
  "shouldEscalate": true,
  "processingTime": 245
}
```

### 2. Confirm & Route Escalation

**Scenario**: After evaluation succeeds, initiate routing to adjuster queue.

```bash
curl -X POST https://api.claims.insuranceco.com/api/v1/escalations/confirm \
  -H "Authorization: Bearer {JWT_TOKEN}" \
  -H "Content-Type: application/json" \
  -d '{
    "escalationId": "550e8400-e29b-41d4-a716-446655440100",
    "queuePreference": "auto-collision-high-priority",
    "assignmentStrategy": "round-robin"
  }'
```

**Response** (200 OK):
```json
{
  "escalationId": "550e8400-e29b-41d4-a716-446655440100",
  "status": "routed",
  "assignedQueueId": "770e8400-e29b-41d4-a716-446655440003",
  "assignedQueueName": "auto-collision-high-priority",
  "estimatedWaitTime": 240,
  "processingTime": 380
}
```

### 3. Monitor Status

```bash
curl -X GET https://api.claims.insuranceco.com/api/v1/escalations/550e8400-e29b-41d4-a716-446655440100 \
  -H "Authorization: Bearer {JWT_TOKEN}"
```

**Response** (200 OK):
```json
{
  "escalationId": "550e8400-e29b-41d4-a716-446655440100",
  "status": "assigned",
  "assignedAdjusterId": "880e8400-e29b-41d4-a716-446655440004",
  "assignedQueueId": "770e8400-e29b-41d4-a716-446655440003",
  "escalationTime": "2024-01-15T14:25:00Z",
  "acknowledgedTime": "2024-01-15T14:26:45Z",
  "slaDeadline": "2024-01-15T14:35:00Z",
  "slaBreach": false
}
```

---

## API Endpoints

### Core Escalation Operations

#### `POST /escalations/evaluate`
- **Purpose**: Determine if escalation is needed
- **SLA**: 2 seconds (P99)
- **Input**: Conversation state, sentiment, intent recognition status
- **Output**: Escalation decision with trigger type and confidence score
- **Idempotency**: Safe to retry (duplicate escalations deduplicated by conversationId)

#### `POST /escalations/confirm`
- **Purpose**: Confirm evaluation and initiate routing
- **SLA**: 500ms (P99)
- **Prerequisites**: Escalation must exist in `initiated` state
- **Precondition Check**: Database validates state machine transition
- **Output**: Queue assignment with estimated wait time

#### `GET /escalations/{escalationId}`
- **Purpose**: Retrieve current escalation state
- **Auth**: read:escalations scope
- **Cache**: 30-second Redis cache
- **Response Time**: <100ms (typically 10-50ms from cache)

#### `PATCH /escalations/{escalationId}/status`
- **Purpose**: Transition escalation to new status
- **Valid Transitions**:
  - initiated → routed
  - routed → assigned
  - assigned → acknowledged
  - acknowledged → completed
  - any → failed (terminal state)
  - any → cancelled (terminal state)
- **Auth**: write:escalations scope
- **Prerequisite**: Database checks state machine constraints

#### `POST /escalations/{escalationId}/assign`
- **Purpose**: Assign escalation to specific adjuster
- **Auth**: admin:assignment scope
- **Validation**: Checks adjuster availability and queue capacity
- **Conflict Handling**: Returns 409 if adjuster at capacity

### Query & Audit Operations

#### `GET /escalations/{escalationId}/events`
- **Purpose**: Fetch immutable event audit trail
- **Ordering**: Chronological (ascending timestamps)
- **Compliance**: Supports HIPAA, SOX, GDPR requirements
- **Filtering**: Optional `eventType` query parameter
- **Pagination**: Limit (max 1000), offset
- **Response Time**: <200ms

#### `POST /escalations/search`
- **Purpose**: Complex filtering and search across escalations
- **Filters**: status, priority, trigger type, claim type, time range, SLA breach
- **Sorting**: Multiple fields with ascending/descending order
- **Pagination**: Limit (max 1000), offset
- **Example Use Cases**:
  - "Find all pending escalations from last 24 hours"
  - "Find SLA-breached escalations by priority"
  - "Find escalations by fraud indicators"

#### `GET /escalations/queue/{queueId}`
- **Purpose**: Retrieve queue metrics and current assignments
- **Metrics**: Total capacity, current load, capacity %, avg wait time, active escalation count
- **Auth**: read:queues scope

### Health Operations

#### `GET /health`
- **Purpose**: Liveness probe (service running?)
- **Auth**: None required
- **SLA**: <50ms response time
- **Response**: `{"status": "healthy", "uptime": 3456789}`

#### `GET /health/ready`
- **Purpose**: Readiness probe (can accept requests?)
- **Checks**: Database connectivity, Redis cache, Kafka brokers
- **Response**: Detailed health per dependency

---

## Request/Response Examples

### Trigger Types & Confidence Scores

#### Example 1: Explicit Request (High Confidence)

**Request**:
```json
{
  "conversationId": "550e8400-e29b-41d4-a716-446655440000",
  "userId": "660e8400-e29b-41d4-a716-446655440001",
  "claimId": "770e8400-e29b-41d4-a716-446655440002",
  "claimType": "auto-collision",
  "conversationState": {
    "messageCount": 8,
    "lastMessage": "I need to speak to a human agent about this claim",
    "explicitEscalationRequest": true,
    "sentimentHistory": ["neutral", "neutral", "negative", "frustrated"],
    "unrecognizedIntents": 0
  }
}
```

**Response**:
```json
{
  "escalationId": "550e8400-e29b-41d4-a716-446655440100",
  "conversationId": "550e8400-e29b-41d4-a716-446655440000",
  "status": "initiated",
  "triggerType": "explicit_request",
  "triggerConfidence": 0.99,
  "priority": "high",
  "shouldEscalate": true,
  "processingTime": 150,
  "metadata": {
    "requestSource": "chatbot-engine",
    "evaluationMethod": "rule_based"
  }
}
```

#### Example 2: Sentiment-Based Escalation (Medium Confidence)

**Request**:
```json
{
  "conversationId": "550e8400-e29b-41d4-a716-446655440000",
  "userId": "660e8400-e29b-41d4-a716-446655440001",
  "claimId": "770e8400-e29b-41d4-a716-446655440002",
  "claimType": "property-damage",
  "conversationState": {
    "messageCount": 15,
    "lastMessage": "This is unacceptable! I've explained this three times already!",
    "explicitEscalationRequest": false,
    "sentimentHistory": ["neutral", "neutral", "neutral", "negative", "negative", "frustrated", "frustrated"],
    "unrecognizedIntents": 3
  }
}
```

**Response**:
```json
{
  "escalationId": "550e8400-e29b-41d4-a716-446655440100",
  "conversationId": "550e8400-e29b-41d4-a716-446655440000",
  "status": "initiated",
  "triggerType": "sentiment_detected",
  "triggerConfidence": 0.87,
  "priority": "high",
  "shouldEscalate": true,
  "processingTime": 1240,
  "metadata": {
    "sentimentScore": 0.87,
    "sentimentTrend": "declining",
    "frustrationIndicators": ["repeated_explanations", "escalating_tone"],
    "evaluationMethod": "ml_based"
  }
}
```

#### Example 3: System Failure Detection

**Request**:
```json
{
  "conversationId": "550e8400-e29b-41d4-a716-446655440000",
  "userId": "660e8400-e29b-41d4-a716-446655440001",
  "claimId": "770e8400-e29b-41d4-a716-446655440002",
  "claimType": "homeowners",
  "conversationState": {
    "messageCount": 12,
    "lastMessage": "I still don't understand my claim status...",
    "explicitEscalationRequest": false,
    "sentimentHistory": ["neutral", "neutral", "neutral", "neutral"],
    "unrecognizedIntents": 8
  }
}
```

**Response**:
```json
{
  "escalationId": "550e8400-e29b-41d4-a716-446655440100",
  "conversationId": "550e8400-e29b-41d4-a716-446655440000",
  "status": "initiated",
  "triggerType": "system_failure",
  "triggerConfidence": 0.92,
  "priority": "urgent",
  "shouldEscalate": true,
  "processingTime": 580,
  "metadata": {
    "unrecognizedIntentCount": 8,
    "threshold": 5,
    "systemFailureType": "intent_recognition_exhausted",
    "evaluationMethod": "rule_based"
  }
}
```

#### Example 4: Fraud Detection

**Request**:
```json
{
  "conversationId": "550e8400-e29b-41d4-a716-446655440000",
  "userId": "660e8400-e29b-41d4-a716-446655440001",
  "claimId": "770e8400-e29b-41d4-a716-446655440002",
  "claimType": "auto-collision",
  "conversationState": {
    "messageCount": 5,
    "lastMessage": "The accident happened at 2am in a remote location",
    "explicitEscalationRequest": false,
    "sentimentHistory": ["neutral", "neutral"],
    "unrecognizedIntents": 0,
    "fraudIndicators": [
      "claim_location_inconsistent",
      "temporal_anomaly",
      "coverage_mismatch"
    ]
  }
}
```

**Response**:
```json
{
  "escalationId": "550e8400-e29b-41d4-a716-446655440100",
  "conversationId": "550e8400-e29b-41d4-a716-446655440000",
  "status": "initiated",
  "triggerType": "fraud_indicator",
  "triggerConfidence": 0.78,
  "priority": "urgent",
  "shouldEscalate": true,
  "processingTime": 890,
  "metadata": {
    "fraudFlags": [
      "claim_location_inconsistent",
      "temporal_anomaly",
      "coverage_mismatch"
    ],
    "fraudRiskScore": 0.78,
    "evaluationMethod": "fraud_detection_system",
    "recommendedAction": "immediate_adjuster_review"
  }
}
```

#### Example 5: No Escalation Needed

**Request**:
```json
{
  "conversationId": "550e8400-e29b-41d4-a716-446655440000",
  "userId": "660e8400-e29b-41d4-a716-446655440001",
  "claimId": "770e8400-e29b-41d4-a716-446655440002",
  "claimType": "auto-collision",
  "conversationState": {
    "messageCount": 4,
    "lastMessage": "Thank you for the information. That was very helpful.",
    "explicitEscalationRequest": false,
    "sentimentHistory": ["neutral", "neutral", "positive", "positive"],
    "unrecognizedIntents": 0
  }
}
```

**Response**:
```json
{
  "escalationId": null,
  "conversationId": "550e8400-e29b-41d4-a716-446655440000",
  "status": null,
  "triggerType": null,
  "triggerConfidence": 0.0,
  "priority": null,
  "shouldEscalate": false,
  "processingTime": 120,
  "metadata": {
    "reason": "all_triggers_below_threshold",
    "evaluationMethod": "rule_based"
  }
}
```

---

## Authentication & Security

### OAuth2 Configuration

All endpoints (except `/health`) require Bearer token authentication with RS256 signature verification.

**Token Structure**:
```json
{
  "iss": "https://oauth.insuranceco.com",
  "sub": "service:chatbot-engine",
  "aud": "escalation-service",
  "exp": 1705337400,
  "iat": 1705333800,
  "scope": "evaluate:escalations confirm:escalations read:escalations write:escalations",
  "roles": ["escalation-evaluator", "escalation-router", "auditor"]
}
```

**Token Parameters**:
- **Lifetime**: 1 hour
- **Algorithm**: RS256 (public key verification)
- **Validation**: Issuer, audience, expiration, signature
- **Scopes**:
  - `evaluate:escalations` - POST /escalations/evaluate
  - `confirm:escalations` - POST /escalations/confirm
  - `read:escalations` - GET endpoints
  - `write:escalations` - PATCH /status
  - `admin:assignment` - POST /assign
  - `read:queues` - GET /queues

### Role-Based Access Control (RBAC)

| Role | Permissions |
|------|-------------|
| `escalation-evaluator` | Can evaluate escalation triggers |
| `escalation-router` | Can confirm escalations and route |
| `escalation-moderator` | Can update status and reassign |
| `adjuster` | Can acknowledge and complete escalations |
| `supervisor` | Full management permissions |
| `auditor` | Read-only access to events and history |

### Security Headers

```
Authorization: Bearer {JWT_TOKEN}
X-Request-ID: {UUID}
X-Correlation-ID: {UUID}
```

### Data Protection

- **Encryption in Transit**: TLS 1.3 mandatory
- **Encryption at Rest**: AES-256 (database), TDE (transaction log)
- **PII Handling**: Conversation content encrypted, searchable via tokenization
- **Compliance**: HIPAA, SOX, GDPR implemented via audit trail isolation

---

## Error Handling

### Standard Error Response Format

All errors return consistent JSON structure:

```json
{
  "code": "ERROR_CODE",
  "message": "Human-readable description",
  "details": {
    "field": "errorDetails"
  },
  "timestamp": "2024-01-15T14:30:00Z",
  "requestId": "req-550e8400-e29b-41d4-a716-446655440000"
}
```

### Common Error Codes

| Status | Code | Scenario |
|--------|------|----------|
| 400 | INVALID_REQUEST | Malformed JSON, missing required fields |
| 400 | VALIDATION_FAILED | Invalid field values (e.g., triggerConfidence > 1.0) |
| 401 | UNAUTHORIZED | Missing or invalid OAuth2 token |
| 401 | INSUFFICIENT_SCOPE | Token lacks required scope for operation |
| 404 | NOT_FOUND | Escalation/queue ID does not exist |
| 409 | STATUS_TRANSITION_INVALID | Cannot transition from current state (e.g., `completed` → `routed`) |
| 409 | RESOURCE_CONFLICT | Adjuster unavailable, queue full |
| 429 | RATE_LIMIT_EXCEEDED | Too many requests |
| 500 | INTERNAL_SERVER_ERROR | Database error, unexpected exception |
| 503 | SERVICE_UNAVAILABLE | Dependencies down (database, cache, Kafka) |

### Example Error Responses

**Invalid Status Transition** (409):
```json
{
  "code": "STATUS_TRANSITION_INVALID",
  "message": "Cannot transition from 'completed' to 'routed'",
  "details": {
    "currentStatus": "completed",
    "requestedStatus": "routed",
    "validTransitions": ["failed", "cancelled"]
  },
  "timestamp": "2024-01-15T14:30:00Z",
  "requestId": "req-550e8400-e29b-41d4-a716-446655440000"
}
```

**Adjuster Unavailable** (409):
```json
{
  "code": "RESOURCE_CONFLICT",
  "message": "Adjuster unavailable or queue at capacity",
  "details": {
    "adjusterId": "880e8400-e29b-41d4-a716-446655440004",
    "currentLoad": 8,
    "maxCapacity": 8,
    "suggestedAlternatives": [
      "770e8400-e29b-41d4-a716-446655440005",
      "770e8400-e29b-41d4-a716-446655440006"
    ]
  },
  "timestamp": "2024-01-15T14:30:00Z",
  "requestId": "req-550e8400-e29b-41d4-a716-446655440000"
}
```

---

## State Machine

Escalations flow through a strict state machine with database-enforced constraints:

```
┌─────────────────────────────┐
│      initiated              │
│  (escalation created)       │
└──────────┬──────────────────┘
           │
           ├─ confirm() ──→ ┌─────────┐
           │                │ routed  │
           └─ cancel()  ──→ │(queued) │
                            └────┬────┘
                                 │
                    ┌────────────┼────────────┐
                    │                         │
                    │                 assign()├──→ ┌──────────┐
                    ↓                         │    │ assigned │
             ┌────────────┐                   │    │(pending) │
             │   failed   │                   │    └────┬─────┘
             │ (terminal) │                   │         │
             └────────────┘                   │    ┌────┴─────┐
                    ↑                         │    │           │
                    │                         │    │
          SLA deadline ──────────────────────  ack()│
           missed trigger                      │    │
                                               │  ┌─┴───────────┐
                                               │  │acknowledged │
                                               │  │(in progress)│
                                               │  └──────┬──────┘
                                               │         │
                                               │   complete()
                                               │         │
                                               └────┬────┘
                                                    ↓
                                            ┌──────────────┐
                                            │  completed   │
                                            │  (terminal)  │
                                            └──────────────┘

Any State ──cancel()──→ cancelled (terminal)
Any State ──SLA miss──→ failed (terminal)
```

### State Definitions

| State | Duration | Description |
|-------|----------|-------------|
| **initiated** | ~30s | Escalation created, pending routing decision |
| **routed** | ~5-60s | Assigned to queue, adjuster selection pending |
| **assigned** | 1-30min | Assigned to adjuster, awaiting acknowledgment |
| **acknowledged** | 1-30min | Adjuster acknowledged, actively working |
| **completed** | N/A | Escalation resolved (terminal) |
| **failed** | N/A | SLA deadline missed (terminal) |
| **cancelled** | N/A | Escalation cancelled by user/system (terminal) |

### Allowed Transitions

```
initiated  → routed (via confirm())
initiated  → cancelled (user cancel)
initiated  → failed (SLA breach)

routed     → assigned (via assign())
routed     → cancelled (queue cancel)
routed     → failed (SLA breach)

assigned   → acknowledged (via status update)
assigned   → cancelled (adjuster cancel)
assigned   → failed (SLA breach)

acknowledged → completed (via status update)
acknowledged → failed (SLA breach)

Any state → failed (SLA deadline)
Any state → cancelled (user/system cancel)
```

---

## SLA Specifications

### Service Level Agreements

| Operation | Target SLA | P99 | Exception |
|-----------|-----------|-----|-----------|
| `/evaluate` | 2s | 2s | Complex fraud detection may extend to 3s |
| `/confirm` | 500ms | 500ms | Queue unavailable: 503 response |
| `/status` (GET) | 100ms | 100ms | Database slow: returned from cache (may be 30s stale) |
| `/events` | 200ms | 200ms | Large event lists paginated |

### Escalation Deadline (SLA Deadline)

- **Calculation**: escalationTime + 10 minutes
- **Monitoring**: Real-time SLA deadline tracking (Redis)
- **Breach Handling**: Automatic status → `failed` transition
- **Notification**: Published to Kafka topic `escalation.sla_breached`

### Query SLA (for status checks)

- **Rate Limit**: 10,000 req/min per service
- **Cache**: 30-second TTL (OK to be slightly stale)
- **Fallback**: Database read if cache miss

---

## Rate Limiting

### Burst vs Sustained Limits

| Endpoint | Sustained | Burst | Window |
|----------|-----------|-------|--------|
| `/evaluate` | 1,000 req/min | 50 req/sec | sliding window |
| `/confirm` | 500 req/min | 25 req/sec | sliding window |
| `/status` (GET) | 10,000 req/min | unlimited | - |
| `/assign` | 200 req/min | 10 req/sec | sliding window |

### Rate Limit Headers

```
X-RateLimit-Limit: 1000
X-RateLimit-Remaining: 987
X-RateLimit-Reset: 1705337400
X-RateLimit-RetryAfter: 45
```

### Exceeding Limits

```json
HTTP 429 Too Many Requests

{
  "code": "RATE_LIMIT_EXCEEDED",
  "message": "Rate limit exceeded: 1000 requests per minute",
  "details": {
    "limit": 1000,
    "window": "minute",
    "retryAfter": 45
  },
  "timestamp": "2024-01-15T14:30:00Z"
}
```

---

## Integration Guide

### Step 1: Chatbot Integration

**When to Call `/evaluate`:**
- User explicitly requests agent
- Sentiment becomes negative/frustrated
- Intent recognition fails repeatedly
- Fraud detection system flags issue

**Implementation Pattern**:
```typescript
async function evaluateEscalation(conversationState: ConversationState) {
  try {
    const response = await fetch(
      `${API_BASE}/escalations/evaluate`,
      {
        method: 'POST',
        headers: {
          'Authorization': `Bearer ${JWT_TOKEN}`,
          'Content-Type': 'application/json',
          'X-Request-ID': generateUUID(),
        },
        body: JSON.stringify({
          conversationId: conversationState.id,
          userId: conversationState.userId,
          claimId: conversationState.claimId,
          claimType: conversationState.claimType,
          conversationState: {
            messageCount: conversationState.messages.length,
            lastMessage: conversationState.lastMessage,
            explicitEscalationRequest: conversationState.hasExplicitRequest,
            sentimentHistory: conversationState.sentiments,
            unrecognizedIntents: conversationState.failedIntents,
          },
        }),
      }
    );

    if (!response.ok) {
      logger.error(`Evaluation failed: ${response.status}`, await response.json());
      return { shouldEscalate: false };
    }

    const result = await response.json();
    return result;
  } catch (error) {
    logger.error('Evaluation error', error);
    return { shouldEscalate: false }; // Safe default
  }
}
```

### Step 2: Confirm & Route

**When to Call `/confirm`:**
Only after `/evaluate` returns `shouldEscalate: true`

```typescript
async function confirmEscalation(escalationId: string) {
  const response = await fetch(
    `${API_BASE}/escalations/confirm`,
    {
      method: 'POST',
      headers: {
        'Authorization': `Bearer ${JWT_TOKEN}`,
        'Content-Type': 'application/json',
      },
      body: JSON.stringify({
        escalationId,
        queuePreference: determineQueue(claimType),
        assignmentStrategy: 'round-robin',
      }),
    }
  );

  if (response.status === 202) {
    // Async processing
    const { trackingId, statusUrl } = await response.json();
    pollStatusUntilAssigned(statusUrl);
  } else {
    return await response.json();
  }
}
```

### Step 3: Monitor Status

**Polling Pattern** (for chatbot UX):
```typescript
async function monitorEscalation(escalationId: string) {
  let status = 'routed';
  const maxWaitTime = 5 * 60 * 1000; // 5 minutes
  const startTime = Date.now();

  while (status !== 'assigned' && Date.now() - startTime < maxWaitTime) {
    const response = await fetch(
      `${API_BASE}/escalations/${escalationId}`,
      {
        headers: { 'Authorization': `Bearer ${JWT_TOKEN}` },
      }
    );

    const escalation = await response.json();
    status = escalation.status;

    if (status === 'assigned') {
      // Ready to handoff to adjuster
      notifyHandoffService(escalation);
      break;
    }

    // Wait 2 seconds before next poll
    await new Promise(resolve => setTimeout(resolve, 2000));
  }

  if (status !== 'assigned') {
    logger.warn(`Escalation assignment timeout: ${escalationId}`);
  }
}
```

### Step 4: Handoff Service Integration

**When escalation reaches `assigned` state:**

The Escalation Service publishes Kafka event:
```json
{
  "eventType": "escalation_assigned",
  "eventId": "990e8400-e29b-41d4-a716-446655440012",
  "escalationId": "550e8400-e29b-41d4-a716-446655440100",
  "assignedAdjusterId": "880e8400-e29b-41d4-a716-446655440004",
  "conversationId": "550e8400-e29b-41d4-a716-446655440000",
  "timestamp": "2024-01-15T14:26:15Z"
}
```

**Handoff Service Consumer**:
```typescript
kafka.subscribe({
  topic: 'escalation.assigned',
  onMessage: async (event) => {
    // Retrieve conversation context
    const context = await escalationService.getEscalationDetails(event.escalationId);
    
    // Prepare handoff to adjuster UI
    await handoffService.createHandoffSession({
      escalationId: event.escalationId,
      adjusterId: event.assignedAdjusterId,
      conversationHistory: context.conversationContext,
      claimMeta: context.claimMetadata,
    });
  }
});
```

### Step 5: Update Status from Adjuster

**When adjuster acknowledges**:
```typescript
async function acknowledgeEscalation(escalationId: string, adjusterId: string) {
  await fetch(
    `${API_BASE}/escalations/${escalationId}/status`,
    {
      method: 'PATCH',
      headers: {
        'Authorization': `Bearer ${JWT_TOKEN}`,
        'Content-Type': 'application/json',
      },
      body: JSON.stringify({
        newStatus: 'acknowledged',
        actorType: 'adjuster',
        actorId: adjusterId,
        notes: 'Taking over conversation with customer',
      }),
    }
  );
}
```

**When escalation completed**:
```typescript
async function completeEscalation(
  escalationId: string,
  adjusterId: string,
  resolutionSummary: string
) {
  await fetch(
    `${API_BASE}/escalations/${escalationId}/status`,
    {
      method: 'PATCH',
      headers: { 'Authorization': `Bearer ${JWT_TOKEN}` },
      body: JSON.stringify({
        newStatus: 'completed',
        actorType: 'adjuster',
        actorId: adjusterId,
        notes: resolutionSummary,
      }),
    }
  );
}
```

---

## Deployment Considerations

### Infrastructure Requirements

| Component | Recommendation | Reason |
|-----------|---|-----|
| **Load Balancing** | AWS ALB with sticky sessions | SLA monitoring requires state consistency |
| **Database** | PostgreSQL 14+ with 3-node HA | Event sourcing requires ACID guarantees |
| **Caching** | Redis 6+ cluster (6 nodes) | 300-second TTL for context, 30-second for status |
| **Message Broker** | Kafka 3.0+ (3 brokers) | Event publishing, guaranteed delivery |
| **Search** | Elasticsearch 7.10+ (3 nodes) | Full-text conversation search for auditors |
| **Monitoring** | Prometheus + Grafana | Real-time SLA tracking, alerting |

### Deployment Topology

```
┌─────────────────────────────────────────────┐
│           API Gateway / ALB                  │
│       (TLS 1.3, rate limiting)              │
└────────────┬────────────────────────────────┘
             │
      ┌──────┴──────┬──────────┐
      │             │          │
  ┌───▼──┐     ┌───▼──┐  ┌───▼──┐
  │ Pod  │     │ Pod  │  │ Pod  │  (Kubernetes HPA)
  │  1   │     │  2   │  │  3   │  (min: 3, max: 10)
  └───┬──┘     └───┬──┘  └───┬──┘
      │             │        │
      └─────────────┼────────┘
                    │
      ┌─────────────┴─────────────┐
      │                           │
  ┌───▼──────────────┐    ┌──────▼──────┐
  │  PostgreSQL HA   │    │ Redis Cache  │
  │  (3-node)        │    │  (6-node)    │
  └──────────────────┘    └──────────────┘
      │
  ┌───▼──────────────┐    ┌──────────────┐
  │  Kafka Topics    │    │ Elasticsearch│
  │  (3 brokers)     │    │  (3 nodes)   │
  └──────────────────┘    └──────────────┘
```

### Monitoring & Alerting

**Key Metrics to Monitor**:
- Request latency (p50, p95, p99)
- Error rate by endpoint
- SLA breach rate
- Queue depth and wait times
- Database connection pool utilization
- Cache hit ratio

**Critical Alerts**:
- Latency p99 > 2s for `/evaluate`
- Error rate > 1%
- SLA breach rate > 5%
- Database unavailable
- Kafka lag > 5 minutes

### Database Maintenance

**Indexes** (from schema):
```sql
-- All created automatically during schema setup
-- Strategic indexes for <10ms query performance
```

**Nightly Maintenance**:
- VACUUM (reclaim dead rows)
- ANALYZE (update query plans)
- Autovacuum enabled with aggressive settings

**Backup Strategy**:
- Continuous WAL archiving to S3
- Point-in-time recovery (30-day retention)
- Daily snapshots for faster recovery

### Security Checklist

- [ ] TLS 1.3 enforced on all endpoints
- [ ] OAuth2 token validation with RS256 signature
- [ ] Rate limiting enabled and monitored
- [ ] Conversation PII encrypted at rest
- [ ] Audit trail immutable and tamper-evident
- [ ] WAF rules for common attacks (SQLi, XSS)
- [ ] DDoS protection enabled
- [ ] Encryption in transit (TLS) and at rest (AES-256)
- [ ] Key rotation every 90 days
- [ ] Compliance: HIPAA, SOX, GDPR verified

---

## Tools & Code Generation

### OpenAPI Code Generation

**Generate TypeScript Client**:
```bash
npx openapi-generator-cli generate \
  -i escalation-service-api-v1.0.yaml \
  -g typescript-axios \
  -o ./generated/escalation-service-client
```

**Generate Python Client**:
```bash
openapi-generator-cli generate \
  -i escalation-service-api-v1.0.yaml \
  -g python \
  -o ./generated/escalation-service-python
```

**Generate Server Stubs (Node.js/Express)**:
```bash
npx openapi-generator-cli generate \
  -i escalation-service-api-v1.0.yaml \
  -g nodejs-express-server \
  -o ./generated/escalation-service-server
```

**Mock Server** (for testing):
```bash
npx prism mock escalation-service-api-v1.0.yaml -p 3001
# Open http://localhost:3001/api/v1/escalations/evaluate
```

### Validation Tools

**Lint OpenAPI Spec**:
```bash
npx spectacle -i escalation-service-api-v1.0.yaml
```

**API Documentation Website**:
```bash
npx redoc-cli build -o index.html escalation-service-api-v1.0.yaml
```

---

## Changelog & Versioning

### Version 1.0.0 (Current)

**Release Date**: January 2024

**Features**:
- Core escalation evaluation endpoint
- Escalation confirmation and routing
- Status management and transitions
- Event audit trail
- Advanced search and filtering
- Queue management
- Health checks

**SLA**: 2s evaluate, 500ms confirm, <100ms status queries

---

## Support & Resources

**Documentation**: https://docs.claims.insuranceco.com/escalation-service/  
**API Playground**: https://api-sandbox.claims.insuranceco.com/  
**Issue Tracking**: https://jira.insuranceco.com/projects/EST/  
**Slack Channel**: #escalation-service-dev  
**On-Call**: escalation-service-oncall@insuranceco.com
