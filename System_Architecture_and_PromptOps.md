# Insurance Claims – Speak to Human Adjuster
## System Architecture & PromptOps Governance v2.0

**Version:** 2.0  
**Use Case:** Insurance Claims – Speak to Human Adjuster  
**Learning Focus:** AI-Assisted Software Architecture & PromptOps  
**Date:** 23 February 2026  
**Frameworks:** COSTAR, RASCEF, RICE, SOLID, DRY, YAGNI, KISS  

---

## TABLE OF CONTENTS
1. [COSTAR Discovery & Context](#costar-discovery--context)
2. [Scope Validation (RASCEF)](#scope-validation-rascef)
3. [Feature Definitions](#feature-definitions)
4. [System Architecture](#system-architecture)
5. [Prompt System Architecture](#prompt-system-architecture)
6. [GitHub Governance & Branching](#github-governance--branching)
7. [Prompt v1.0 Template](#prompt-v10-template)
8. [Playbook Meta-Framework](#playbook-meta-framework)
9. [RICE Prioritization](#rice-prioritization)

---

## COSTAR DISCOVERY & CONTEXT

### Context
**Situation:** Policyholders file insurance claims through a virtual assistant chatbot. Emotional distress, automation limitations, and fraud concerns require seamless escalation to human adjusters. Current state: information is repeated, context is lost, escalation feels disjointed.

**Complication:** 
- AI cannot reliably detect all fraud indicators
- Conversation context must survive system boundaries
- Multiple stakeholders (policyholder, adjuster, compliance, operations) have competing visibility needs
- Prompt governance is ad-hoc; reusability and maintainability suffer
- GitHub workflows lack structure for AI artifact management

### Objective
Design enterprise-grade backend architecture supporting trustworthy AI-to-human escalation AND establish governed, reusable prompt system with clear versioning, branching, and quality standards.

### Strategy
**Architecture Level:**
1. Decouple concerns using microservices (chatbot, escalation, conversation storage, adjuster interface)
2. Implement event-driven patterns for reliable handoff messaging
3. Create immutable conversation records with audit trails
4. Design stateless AI services for horizontal scaling
5. Enforce authentication & authorization at API boundaries

**PromptOps Level:**
1. Centralize prompt & playbook artifacts in GitHub
2. Define version-based branching strategy (feature, develop, main, hotfix)
3. Establish quality gates: SOLID compliance, RASCEF scope validation, DRY principle enforcement
4. Create reusable prompt templates avoiding duplication
5. Implement governance controls: PR reviews, impact assessments, audit trails

### Tactics
- API Gateway pattern for service orchestration
- Event sourcing for conversation immutability
- CQRS for separation of write-intensive chat from read-optimized adjuster views
- Saga pattern for multi-service escalation transactions
- GitHub branch protection rules + mandatory code owners
- Prompt evaluation checklist enforced in PR templates

### Action
Implement microservices, establish event-driven backbone, design API contracts, build prompt repository infrastructure, define branching governance, create PR enforcement templates.

### Result (Expected)
- Reliable, auditable, scalable escalation workflow
- Context preservation with zero information loss
- Consistent, governed prompt artifacts enabling rapid AI feature iteration
- Clear ownership and accountability via GitHub RASCEF mapping
- Reduced incident response time through event-driven visibility

---

## SCOPE VALIDATION (RASCEF)

### RASCEF Accountability Matrix

| Role | Responsibility | Accountability |
|---|---|---|
| **Responsible** | Platform Architects, Engineering Lead | Design & refine architecture & prompt governance |
| **Accountable** | Chief Architect, CTO | Approve design decisions; own technical debt |
| **Supportive** | Backend Engineers, DevOps, Security | Implement architecture; establish GitHub workflows |
| **Consulted** | Compliance, Fraud Team, Claims Operations | Validate regulatory alignment; define audit requirements |
| **Informed** | Executive Leadership, Product Management | Track progress; provide business context updates |
| **Execute** | Backend services, API contracts, Prompt library | Deliverables |
| **Feedback** | Post-launch performance metrics, escalation success rate | Monitor effectiveness |

### Scope Boundaries

**FULLY IN SCOPE:**
- High-level system architecture (services, responsibilities)
- Service interaction patterns (sync/async, event-driven)
- API design (contracts, versioning, error handling)
- Data models (conversation logs, claim data, escalation records)
- Security layers (authentication, authorization, audit logging)
- Scalability strategies (horizontal scaling, async processing, caching)
- Prompt system architecture (repository structure, versioning, governance)
- GitHub branching strategy and PR requirements
- SOLID principle application to architecture and prompt design

**OUT OF SCOPE:**
- UI/UX wireframes (covered in v1.0 UX requirements)
- SLA definitions and KPI targets
- Cloud-specific implementation (AWS/Azure/GCP details)
- Vendor-locked AI services (Anthropic-specific, OpenAI-specific)
- Database schema implementation details
- Kubernetes manifests or deployment automation
- Cost modeling or infrastructure sizing
- Training curriculum for human adjusters

---

## FEATURE DEFINITIONS

### Feature 1: Intelligent Escalation & Conversation Handoff Service

**Feature Name:**  
Intelligent Escalation & Conversation Handoff Service

**Feature Description:**  
A backend microservice that orchestrates AI-to-human escalation by (1) detecting escalation triggers in real-time via sentiment analysis, (2) capturing complete conversation context with metadata, (3) validating escalation readiness, (4) routing to appropriate adjuster queue, and (5) publishing escalation events for audit and operations visibility. The service abstracts escalation logic from the chatbot, enabling reusable, testable, event-driven handoff workflows.

**User Stories:**

#### Story 1.1: Real-Time Escalation Trigger Detection
**As a** chatbot platform  
**I want** the escalation service to evaluate conversation state in real-time  
**So that** escalation logic is decoupled from chatbot concerns and can be tested independently

**Acceptance Criteria:**
- Escalation service exposes `/evaluate-escalation` REST endpoint accepting conversation state
- Service returns trigger classification (explicit, sentiment-based, system-based) with confidence score
- Response includes routing recommendation (queue, priority, adjuster type)
- API response includes trace ID for audit logging
- Service remains stateless; no conversation context persisted in service memory

---

#### Story 1.2: Immutable Conversation Capture
**As a** human adjuster receiving escalated case  
**I want** access to complete, unmodified conversation history with metadata  
**So that** I can trust conversation integrity and understand exact user intent at escalation point

**Acceptance Criteria:**
- Escalation service receives complete conversation payload from chatbot
- Service writes conversation to immutable log (with timestamp, hash, actor)
- Conversation stored separately from transactional claim data (CQRS pattern)
- Storage includes: user messages, bot responses, system actions, confidence scores
- Adjuster reads conversation via read-optimized view (eventual consistency acceptable)
- Conversation cannot be edited post-escalation; only annotations allowed

---

#### Story 1.3: Escalation Event Publishing
**As a** claims operations team  
**I want** to receive real-time events when escalations occur  
**So that** I can monitor queue status, detect bottlenecks, and trigger automated SLA tracking

**Acceptance Criteria:**
- Escalation service publishes `escalation.initiated` event to message broker (Kafka/RabbitMQ)
- Event payload includes: policyholder ID, claim type, trigger reason, priority, timestamp
- Operations can subscribe to events without tight coupling to escalation service
- Event includes correlation ID linking to conversation record
- Failed event publishing triggers alerting (dead letter queue pattern)

---

#### Story 1.4: Adjuster Queue Routing
**As a** escalation service  
**I want** to determine correct adjuster queue based on claim complexity and specialist availability  
**So that** cases reach most qualified adjuster without manual routing

**Acceptance Criteria:**
- Service consults claim data and adjuster availability service
- Routing logic considers: claim type, fraud risk, specialist skill requirements
- Service returns queue assignment with next available adjuster
- If current queue exceeds capacity, service recommends alternative queue and updates event
- Routing decision logged with justification for audit purposes
- Service handles graceful fallback if adjuster service unavailable (default queue)

---

#### Story 1.5: Security & Authorization
**As a** compliance officer  
**I want** escalation service to enforce role-based access controls  
**So that** only authorized adjusters can access escalated conversations

**Acceptance Criteria:**
- All endpoints require JWT token with claims: adjuster_id, adjuster_role, approved_claim_types
- Service validates token signature and expiration
- RBAC checks prevent adjuster from accessing claims outside assigned scope
- Failed authorization attempts logged to audit trail with user, timestamp, attempted action
- Service rejects requests lacking appropriate audit headers (correlation ID, request ID)

---

### Feature 2: Adjuster Unified Case Display & Context API

**Feature Name:**  
Adjuster Unified Case Display & Context API

**Feature Description:**  
A backend service and API design providing human adjusters unified, real-time visibility into escalated cases with complete conversation history, pre-extracted claim data, system insights, and escalation metadata. The service retrieves data from multiple sources (conversation log, claim database, fraud detection system) and presents via unified API, eliminating adjuster context-switching and enabling rapid claim assessment.

**User Stories:**

#### Story 2.1: Unified Case Context Retrieval
**As a** human adjuster opening an escalated case  
**I want** to request case context via single API call  
**So that** I receive conversation history, claim data, and escalation metadata without multiple queries

**Acceptance Criteria:**
- API endpoint: `GET /cases/{caseId}/unified-context` with adjuster authorization
- Single response includes:
  - Policyholder identity (name, policy ID, contact info)
  - Claim summary (type, reported date, damage amount, coverage questions)
  - Complete conversation transcript with timestamps
  - Escalation metadata (trigger reason, sentiment signal, priority)
  - Fraud indicators (if any, with confidence)
  - Documents pending (photos, receipts)
- Response uses HAL or JSON:API format enabling adjuster client flexibility
- API caches read-optimized view (no live queries to transaction log)

---

#### Story 2.2: Conversation Context with Adjuster Markers
**As a** human adjuster reviewing conversation  
**I want** the transcript clearly marked with moments of user frustration, key data points, and adjuster-relevant annotations  
**So that** I can quickly understand conversation inflection points and customer sentiment

**Acceptance Criteria:**
- Conversation transcript includes:
  - Sentiment signal per message (positive, neutral, negative, frustrated)
  - Key data extraction annotations (e.g., "User stated damage: $5,000")
  - Chatbot confidence scores for critical responses
  - Timestamps and sequential ordering preserved
  - Clear visual/structural separation of user vs. bot messages
  - Highlighted keyword phrases indicating escalation reason
- Adjuster can filter transcript by keyword, sentiment, or data type
- Adjuster cannot edit conversation; only add private annotations

---

#### Story 2.3: Claim Data Pre-Population
**As a** human adjuster processing claim  
**I want** claim data extracted from conversation to be automatically pre-filled in claims system  
**So that** I avoid redundant data entry and can focus on assessment and resolution

**Acceptance Criteria:**
- Case context API includes extracted claim fields:
  - Incident date, location, claim type
  - Reported damage amount and description
  - Policyholder-confirmed coverage type
  - Photos/documents referenced in conversation
  - Known exceptions or special circumstance flags
- Fields marked with confidence level (high/medium/low) based on extraction certainty
- Fields flagged as "requires confirmation" if extraction confidence < 70%
- Adjuster can accept extracted data in bulk or review field-by-field
- Integration with claims management system enables direct import without re-entry

---

#### Story 2.4: Escalation Metadata & Priority Signals
**As a** human adjuster managing multiple escalated cases  
**I want** clear visibility into why each case was escalated and its priority level  
**So that** I can efficiently sequence work and address highest-priority cases first

**Acceptance Criteria:**
- Case context includes escalation summary:
  - Trigger reason (explicit user request, detected frustration, fraud indicators, system failure)
  - Sentiment trend (e.g., "User frustration increasing over 4 interactions")
  - Sub-triggers (e.g., "User asked about coverage 3x; chatbot response conflicting")
  - Risk assessment (fraud likelihood, regulatory concern)
  - Priority score (urgent, high, normal, low) with justification
  - Time-to-escalation metric (how quickly escalation occurred)
- Adjuster can sort/filter case queue by priority
- API supports streaming priority updates as risk assessment changes

---

#### Story 2.5: Conversation Search & Navigation
**As a** human adjuster needing to reference specific conversation moment  
**I want** full-text search across conversation transcript and indexed metadata  
**So that** I can quickly locate relevant context without manual scrolling

**Acceptance Criteria:**
- Case context API supports `?search=<keyword>` query parameter
- Search indexes: user messages, chatbot responses, extracted data labels
- Results returned with context (surrounding messages for clarity)
- Search results highlighted in conversation display
- Adjuster can navigate between search results bidirectionally
- Conversation URL supports anchor linking (e.g., jump to message #15)
- Search results include match confidence and relevance ranking

---

## SYSTEM ARCHITECTURE

### High-Level Architecture Diagram

```
┌──────────────────────────────────────────────────────────────┐
│                        CLIENT LAYER                          │
├─────────────┬──────────────────────────┬────────────────────┤
│  Policyholder│  Human Adjuster Portal  │  Operations Portal │
│   Chatbot    │  (Web/Desktop)          │   (Dashboard)      │
└─────────────┴──────────────────────────┴────────────────────┘
                          ▼
┌──────────────────────────────────────────────────────────────┐
│                    API GATEWAY / AUTH                        │
│  (OAuth2, JWT validation, Rate limiting, Request logging)   │
└──────────────────────────────────────────────────────────────┘
                          ▼
┌──────────────────────────────────────────────────────────────┐
│                  MICROSERVICES LAYER                         │
├──────────────────┬──────────────────────┬───────────────────┤
│ Chatbot Service  │ Escalation Service   │ Adjuster Context  │
│ (Managed by      │ (Sentiment analysis, │ Service           │
│  Third-party)    │  trigger detection,  │ (Query optimizer, │
│                  │  routing)            │  context assembly)│
└──────────────────┴──────────────────────┴───────────────────┘
         │                    │                     │
         ▼                    ▼                     ▼
┌──────────────────────────────────────────────────────────────┐
│                SERVICE INTEGRATION LAYER                     │
├──────────────────┬──────────────────────┬───────────────────┤
│ Conversation Log │ Claim Database       │ Fraud Detection   │
│ (Event Sourcing) │ (Transactional)      │ Service (LLM)     │
└──────────────────┴──────────────────────┴───────────────────┘
         │                    │                     │
         ▼                    ▼                     ▼
┌──────────────────────────────────────────────────────────────┐
│                   ASYNC / EVENT LAYER                        │
│  (Kafka / RabbitMQ, Dead Letter Queues, Event Handlers)     │
│  Topics: escalation.initiated, escalation.assigned,          │
│          escalation.acknowledged, escalation.completed       │
└──────────────────────────────────────────────────────────────┘
         │
         ▼
┌──────────────────────────────────────────────────────────────┐
│                   OPERATIONAL VISIBILITY                     │
│  (Operations Dashboard, Metrics export, Audit Logging)       │
└──────────────────────────────────────────────────────────────┘
```

### Microservices vs. Monolith Justification

**Chosen: Cloud-Native Microservices**

**Rationale:**
1. **Separation of Concerns (SRP):** Chatbot, escalation logic, and adjuster interface have different scaling profiles, dependencies, and ownership
2. **Independent Deployment:** Escalation logic can be updated without redeploying chatbot
3. **Horizontal Scaling:** Escalation service can scale independently during fraud spikes
4. **Technology Diversity:** Escalation service can use different stack (Python + ML) than chatbot (Node.js)
5. **Failure Isolation:** Chatbot outage doesn't block adjuster operations, and vice versa
6. **Testing & Governance:** Escalation logic testable in isolation; PromptOps governance applies cleanly

**Anti-Pattern Avoided:**  
Monolithic approach would couple chatbot, escalation, and adjuster logic, making prompt governance and independent scaling problematic.

---

### Service Responsibilities (SOLID SRP)

#### Service 1: Escalation Service
**Single Responsibility:**  
Determine if conversation should escalate and route to appropriate adjuster queue.

**Ownership:**
- Evaluate escalation triggers (sentiment, explicit request, system failure)
- Route to queue based on claim type and specialist availability
- Publish escalation events for async workflows
- Enforce authorization and audit logging

**API Contracts:**
```
POST /escalations/evaluate
  Request: { conversationId, conversationState, claimType, userId }
  Response: { shouldEscalate, trigger, queue, priority, traceId }

POST /escalations/confirm
  Request: { escalationId, adjusterAssignment, timestamp }
  Response: { escalationId, status, event }
```

**External Dependencies:**
- Conversation Log (read)
- Claim Database (read)
- Fraud Detection (call)
- Adjuster Availability Service (call)
- Message Broker (publish events)

---

#### Service 2: Adjuster Context Service
**Single Responsibility:**  
Provide unified, read-optimized view of escalated case context without requiring adjuster to query multiple systems.

**Ownership:**
- Aggregate conversation transcript, claim data, escalation metadata
- Optimize for read performance (caching, denormalization)
- Enforce adjuster authorization (RBAC)
- Support search and navigation across context

**API Contracts:**
```
GET /cases/{caseId}/unified-context
  Headers: { Authorization: Bearer <adjuster-token> }
  Response: {
    case: { id, policyholder, claim, escalationMetadata },
    conversation: { transcript, analysis, sentiment },
    adjusterActions: { annotations, assignments }
  }

GET /cases/{caseId}/unified-context?search=<keyword>
  Response: { results: [{ matchId, context, relevance }] }
```

**External Dependencies:**
- Conversation Log (read, eventual consistency)
- Claim Database (read, transactional)
- Fraud Detection (read, cached)
- Cache Layer (Redis/Memcached)

---

#### Service 3: Conversation Log Service
**Single Responsibility:**  
Maintain immutable, append-only record of all conversations and escalation events.

**Ownership:**
- Accept conversation writes from chatbot service
- Store with hash, timestamp, actor tracking
- Provide read access for adjuster and operations visibility
- Support event sourcing semantics (can rebuild state from events)

**Data Model:**
```
ConversationEvent {
  id: UUID (immutable)
  conversationId: UUID
  eventType: "message|analysis|escalation" (immutable)
  timestamp: ISO-8601 (immutable)
  actor: "policyholder|chatbot|system" (immutable)
  content: string (immutable)
  hash: SHA-256(content) (immutable)
  metadata: { sentiment, intent, confidence } (optional)
}
```

---

### API Design

#### Escalation Evaluation Endpoint

```
POST /api/v1/escalations/evaluate
Content-Type: application/json
Authorization: Bearer <service-token>
X-Correlation-ID: <uuid>

{
  "conversationId": "conv-12345",
  "userId": "user-67890",
  "claimType": "auto-collision",
  "claimId": "claim-54321",
  "conversationState": {
    "messageCount": 8,
    "sentimentHistory": ["neutral", "neutral", "negative", "frustrated"],
    "lastMessage": "This is frustrating. I need to talk to someone.",
    "explicitEscalationRequest": true,
    "unrecognizedIntents": 2
  }
}

Response 200 OK:
{
  "escalationId": "esc-11111",
  "shouldEscalate": true,
  "triggers": [
    { "type": "explicit_request", "confidence": 1.0 },
    { "type": "sentiment_negative", "confidence": 0.92 }
  ],
  "recommendedQueue": {
    "queueId": "q-collision-high-priority",
    "specialization": "auto-collision-specialist",
    "currentWaitMinutes": 3
  },
  "priority": "high",
  "traceId": "trace-abc123",
  "timestamp": "2026-02-23T14:30:00Z"
}

Response 400 Bad Request:
{
  "error": "invalid_conversation_state",
  "message": "sentimentHistory length exceeds maximum",
  "traceId": "trace-abc123"
}

Response 401 Unauthorized:
{
  "error": "invalid_token",
  "message": "JWT signature invalid",
  "traceId": "trace-abc123"
}
```

#### Unified Case Context Endpoint

```
GET /api/v1/cases/{caseId}/unified-context
Authorization: Bearer <adjuster-token>
X-Correlation-ID: <uuid>

Response 200 OK:
{
  "caseId": "case-54321",
  "policyholder": {
    "id": "user-67890",
    "name": "Jane Doe",
    "email": "jane@example.com",
    "phone": "+1-555-0123",
    "policyId": "POL-2024-001"
  },
  "claim": {
    "id": "claim-54321",
    "type": "auto-collision",
    "reportedDate": "2026-02-23T08:00:00Z",
    "incidentDate": "2026-02-22T14:30:00Z",
    "location": "San Francisco, CA",
    "reportedDamageAmount": 5000,
    "coverageType": "comprehensive",
    "status": "pending-assessment"
  },
  "escalationMetadata": {
    "escalationId": "esc-11111",
    "escalationReason": "explicit_request + sentiment_negative",
    "priority": "high",
    "assignedAdjuster": "adj-2222",
    "assignedAt": "2026-02-23T14:35:00Z",
    "timeToEscalation": 8 // minutes
  },
  "conversation": {
    "conversationId": "conv-12345",
    "startedAt": "2026-02-23T14:22:00Z",
    "messageCount": 8,
    "escalatedAt": "2026-02-23T14:30:00Z",
    "transcript": [
      {
        "index": 0,
        "actor": "policyholder",
        "timestamp": "2026-02-23T14:22:00Z",
        "content": "I had a car accident. Can you help me file a claim?",
        "sentiment": "neutral",
        "intent": "claim_file_start"
      },
      {
        "index": 1,
        "actor": "chatbot",
        "timestamp": "2026-02-23T14:22:30Z",
        "content": "I'm happy to help. Let's start by collecting some information.",
        "confidence": 0.98
      },
      // ... additional messages ...
      {
        "index": 7,
        "actor": "policyholder",
        "timestamp": "2026-02-23T14:30:00Z",
        "content": "This is frustrating. I need to talk to someone.",
        "sentiment": "frustrated",
        "intent": "escalation_request"
      }
    ],
    "sentimentTrend": "declining",
    "extractedData": {
      "incidentDate": { "value": "2026-02-22", "confidence": 0.95, "source": "user_stated" },
      "damageAmount": { "value": 5000, "confidence": 0.88, "source": "user_estimated" },
      "coverage": { "value": "comprehensive", "confidence": 0.92, "source": "policy_lookup" }
    }
  },
  "fraudSignals": {
    "riskLevel": "low",
    "indicators": [],
    "assessedAt": "2026-02-23T14:33:00Z",
    "model": "fraud-detection-v2.1"
  }
}

Response 403 Forbidden:
{
  "error": "authorization_denied",
  "message": "Adjuster role 'liability-specialist' not authorized for claim type 'auto-collision'",
  "traceId": "trace-abc123"
}

Response 404 Not Found:
{
  "error": "case_not_found",
  "message": "Case ID does not exist or is not visible to requesting adjuster",
  "traceId": "trace-abc123"
}
```

---

### Data Models

#### Conversation Log (Event Sourcing)

```sql
CREATE TABLE conversation_events (
  event_id UUID PRIMARY KEY,
  conversation_id UUID NOT NULL,
  event_type ENUM('message', 'analysis', 'escalation') NOT NULL,
  timestamp TIMESTAMP NOT NULL,
  actor ENUM('policyholder', 'chatbot', 'system') NOT NULL,
  content TEXT NOT NULL,
  content_hash VARCHAR(64) NOT NULL, -- SHA-256
  metadata JSONB, -- sentiment, intent, confidence
  created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
  created_by VARCHAR(255), -- service name
  
  CONSTRAINT content_immutable UNIQUE(event_id, content_hash),
  INDEX idx_conversation_id (conversation_id),
  INDEX idx_timestamp (timestamp),
  INDEX idx_actor (actor)
);

CREATE TABLE conversation_snapshots (
  conversation_id UUID PRIMARY KEY,
  last_event_id UUID NOT NULL,
  last_timestamp TIMESTAMP NOT NULL,
  message_count INT NOT NULL,
  sentiment_trend VARCHAR(50),
  escalation_status ENUM('open', 'escalated', 'resolved'),
  snapshot_data JSONB,
  updated_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP
);
```

**Rationale:** Event sourcing enables audit trails, replay capabilities, and rebuild state from events. Snapshots enable fast reads without replaying full event log.

---

#### Claims Transactional Data

```sql
CREATE TABLE claims (
  claim_id UUID PRIMARY KEY,
  policy_id VARCHAR(255) NOT NULL,
  user_id UUID NOT NULL,
  claim_type ENUM(...) NOT NULL,
  reported_date TIMESTAMP NOT NULL,
  incident_date DATE NOT NULL,
  incident_location JSONB, -- { city, state, lat, lng }
  reported_damage_amount DECIMAL(10, 2),
  coverage_type VARCHAR(100),
  status ENUM('pending_assessment', 'investigating', 'approved', 'denied', 'paid'),
  escalation_id UUID,
  assigned_adjuster_id UUID,
  created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
  updated_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
  
  INDEX idx_user_id (user_id),
  INDEX idx_policy_id (policy_id),
  INDEX idx_status (status),
  FOREIGN KEY (escalation_id) REFERENCES escalations(escalation_id)
);

CREATE TABLE claims_extracted_data (
  claim_id UUID,
  field_name VARCHAR(255),
  field_value TEXT,
  confidence DECIMAL(3, 2), -- 0.0 to 1.0
  source ENUM('user_input', 'policy_lookup', 'system_inference'),
  extracted_at TIMESTAMP,
  
  PRIMARY KEY (claim_id, field_name),
  FOREIGN KEY (claim_id) REFERENCES claims(claim_id)
);
```

---

#### Escalation Records

```sql
CREATE TABLE escalations (
  escalation_id UUID PRIMARY KEY,
  claim_id UUID NOT NULL,
  user_id UUID NOT NULL,
  conversation_id UUID NOT NULL,
  trigger_type ENUM('explicit_request', 'sentiment_detected', 'system_failure', 'fraud_indicator') NOT NULL,
  trigger_confidence DECIMAL(3, 2),
  escalation_time TIMESTAMP NOT NULL,
  assigned_queue VARCHAR(255),
  assigned_adjuster_id UUID,
  assignment_time TIMESTAMP,
  acknowledged_time TIMESTAMP,
  status ENUM('initiated', 'routed', 'assigned', 'acknowledged', 'completed', 'failed'),
  priority ENUM('urgent', 'high', 'normal', 'low'),
  created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
  updated_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
  
  INDEX idx_user_id (user_id),
  INDEX idx_claim_id (claim_id),
  INDEX idx_status (status),
  INDEX idx_assigned_adjuster (assigned_adjuster_id),
  FOREIGN KEY (claim_id) REFERENCES claims(claim_id),
  FOREIGN KEY (conversation_id) REFERENCES conversation_snapshots(conversation_id)
);

CREATE TABLE escalation_audit (
  audit_id UUID PRIMARY KEY,
  escalation_id UUID NOT NULL,
  action ENUM('initiated', 'routed', 'assigned', 'acknowledged', 'failed'),
  timestamp TIMESTAMP NOT NULL,
  actor VARCHAR(255), -- service or user ID
  message TEXT,
  trace_id UUID,
  
  FOREIGN KEY (escalation_id) REFERENCES escalations(escalation_id),
  INDEX idx_escalation_id (escalation_id),
  INDEX idx_timestamp (timestamp)
);
```

---

### Security Architecture

#### Authentication
- **Mechanism:** OAuth2 + JWT
- **Token Claims:** `sub` (user ID), `role` (adjuster, system, chatbot), `scope` (claim types, access level)
- **Token Validation:** Performed at API Gateway; signature validated against public key
- **Token Lifetime:** 1 hour; refresh tokens support extended sessions

#### Authorization (RBAC)
- **Adjuster Access:** Can view cases assigned to their queue; cases within their claim-type specialization
- **Operations Access:** Read-only view of escalation metrics and queue status
- **System Access:** Service-to-service calls validated via OAuth2 client credentials

#### Audit Logging
- All escalation API calls logged with: timestamp, actor, action, request/response summary, trace ID
- Conversation reads logged to detect unauthorized access or data exfiltration
- Audit logs immutable; written to append-only store
- Quarterly audit reports generated for compliance review

---

### Scalability Architecture

#### Horizontal Scaling
- **Stateless Services:** Escalation and Adjuster Context services are stateless; scale horizontally behind load balancer
- **Conversation Log:** Event store partitioned by conversation ID; enables read replicas for adjuster queries
- **Cache Layer:** Redis caches frequently accessed contexts (e.g., last 100 escalations); 5-minute TTL

#### Async Processing
- **Event-Driven Handoff:** Escalation service publishes events; subscribers handle notifications, SLA tracking, analytics
- **Message Broker:** Kafka partitioned by queue ID; enables ordered delivery within queue, parallel processing across queues
- **Dead Letter Queues:** Failed escalation events sent to DLQ; operations alerts on DLQ size > threshold

#### Caching Strategy
- **Read-Optimized Views:** Adjuster Context service maintains cached views of case data updated via event handlers
- **Cache Invalidation:** On conversation updates, invalidate case context cache; on claim updates, invalidate claim cache
- **Cache-Aside Pattern:** Check cache first; if miss, query data store and populate cache

---

## PROMPT SYSTEM ARCHITECTURE

### Objective
Define repository structure, governance rules, and versioning strategy for reusable prompts and playbooks used in insurance claims escalation workflows.

### Repository Structure

```
/repo-root
├── /docs
│   ├── /prompts/
│   │   ├── escalation-trigger-detection-v1.0.md
│   │   ├── sentiment-analysis-prompt-v1.0.md
│   │   ├── fraud-indicator-detection-v1.0.md
│   │   ├── adjuster-summary-generation-v1.0.md
│   │   └── _prompt-template-v1.0.md (template for new prompts)
│   │
│   ├── /playbooks/
│   │   ├── escalation-workflow-playbook-v1.0.md
│   │   ├── adjuster-context-assembly-playbook-v1.0.md
│   │   ├── fraud-risk-assessment-playbook-v1.0.md
│   │   └── _playbook-template-v1.0.md (template for new playbooks)
│   │
│   ├── /architecture/
│   │   ├── prompt-governance-model.md (this document section)
│   │   ├── solid-prompt-principles.md
│   │   └── anti-patterns.md
│   │
│   └── /examples/
│       ├── conversation-escalation-example.json
│       ├── fraud-detection-example.json
│       └── adjuster-summary-example.json
│
├── /schemas/
│   ├── prompt-metadata.schema.json
│   ├── conversation-payload.schema.json
│   └── escalation-event.schema.json
│
├── .github/
│   ├── /workflows/
│   │   ├── prompt-validation.yml
│   │   └── prompt-release.yml
│   │
│   └── pull_request_template.md (includes prompt evaluation checklist)
│
├── GOVERNANCE.md (branching rules, PR requirements)
├── PROMPT_STANDARDS.md (quality guidelines, evaluation criteria)
└── VERSION_HISTORY.md (changelog for all prompt versions)
```

---

### Prompt Library Rules

#### Rule 1: Mandatory Metadata Header
Every prompt MUST include this header (in Markdown YAML front-matter or JSON):

```yaml
---
name: "Escalation Trigger Detection"
version: "1.0"
created_date: "2026-02-23"
last_updated: "2026-02-23"
author: "AI Architecture Team"
domain: "Insurance Claims Escalation"

# DECLARE PURPOSE & SCOPE
purpose: "Determine if insurance claim conversation should be escalated to human adjuster"
scope:
  in: ["Conversation transcript", "User sentiment history", "Claim type"]
  out: ["Escalation decision", "Trigger classification", "Priority level"]
  constraints: ["No policy rules", "No SLA definitions", "Stateless analysis"]

# DECLARE FRAMEWORKS & PRINCIPLES
frameworks: ["COSTAR (Tactical)", "Chain-of-Thought (Controlled)"]
solid_mapping:
  single_responsibility: "Detect and classify escalation triggers only"
  dependency_inversion: "Accepts interfaces (conversation, sentiment); doesn't assume implementation"

# DECLARE DEPENDENCIES & CONTEXT
dependencies:
  - "Conversation Transcript Format (v1.0)"
  - "Sentiment Analysis Output Format (v1.0)"
external_models: []
known_limitations:
  - "Sentiment analysis accuracy ~85%; edge cases may be missed"
  - "Does not detect fraud; fraud detection handled by separate prompt"

# DECLARE INPUTS & OUTPUTS
inputs:
  - name: "conversation_state"
    type: "object"
    schema: "schemas/conversation-payload.schema.json"
  - name: "claim_type"
    type: "string"
    examples: ["auto-collision", "property-damage", "injury"]
outputs:
  - name: "escalation_decision"
    type: "object"
    schema: "schemas/escalation-event.schema.json"

# VERSION HISTORY
version_history:
  - version: "1.0"
    date: "2026-02-23"
    changes: "Initial release"
    breaking: false
---
```

**Rationale:** Metadata enables reusability (downstream systems understand inputs/outputs), governance (version tracking, breaking changes), and DRY principle (no duplicated context repeated in every prompt invocation).

---

#### Rule 2: Single Responsibility Principle (SRP)
Each prompt has ONE clear responsibility, stated in metadata.

**Good Examples:**
- "Detect if conversation should escalate to human" (one responsibility)
- "Classify escalation trigger type" (one responsibility)
- "Extract key claim data from conversation" (one responsibility)

**Anti-Patterns (VIOLATIONS):**
- "Analyze conversation, detect fraud, generate summary, and recommend next steps" (too many)
- "Determine escalation AND assign adjuster queue" (escalation logic is separate from routing)

---

#### Rule 3: No Duplicated Logic (DRY)
Do NOT repeat prompts or logic within the library. Example violation:

```
❌ VIOLATION: Two separate prompts for sentiment analysis
  - sentiment-analysis-insurance-v1.0.md
  - sentiment-analysis-claims-v1.0.md
  
✅ CORRECT: One reusable prompt used in multiple contexts
  - sentiment-analysis-v1.0.md
  - Used by: escalation trigger (insurance), fraud detection (claims), etc.
```

**DRY Implementation:**
- Verify new prompt against existing library (search PR description)
- Reuse existing prompts as dependencies when possible
- Extract common sub-tasks into separate, reusable prompts
- Link prompts in dependency graph (PR template includes this check)

---

#### Rule 4: No Unnecessary Scope (YAGNI)
Do NOT include instructions, context, or outputs that aren't strictly needed for the prompt's single responsibility.

**Good: Minimal, Focused**
```
You are analyzing an insurance claim conversation to determine if escalation is needed.

Analyze the conversation for these signals ONLY:
1. Explicit user request for human assistance
2. Frustration indicators in sentiment
3. Chatbot comprehension failure

Respond with: { shouldEscalate: boolean, triggers: [...], confidence: 0-1.0 }
```

**Bad: Over-Specified, YAGNI Violation**
```
You are analyzing a conversation. You should also:
1. Extract all claim data
2. Assess fraud risk
3. Determine coverage eligibility
4. Recommend next steps
5. Generate a summary for operations
6. Create a notification email
7. Update the database
8. Log to audit trail
9. Notify the adjuster
10. Escalate if...

Respond with: { ... 50 fields ... }
```

---

#### Rule 5: Testable & Reviewable
Each prompt MUST include evaluation criteria in metadata or accompanying playbook.

```yaml
evaluation_criteria:
  - "Correctly identifies explicit escalation requests (100% precision)"
  - "Detects frustration indicators with ≥85% accuracy (validated on test set)"
  - "Classifies triggers correctly ≥90% of the time"
  - "Confidence scores correlate with actual accuracy (calibrated)"
  - "No hallucinated triggers added"
  - "Response time < 2 seconds (latency requirement)"

test_cases:
  - input: "I need to speak to a human now!"
    expected_output: { shouldEscalate: true, triggers: ["explicit_request"], confidence: 0.99 }
  - input: "This is frustrating. I don't understand."
    expected_output: { shouldEscalate: true, triggers: ["sentiment_negative"], confidence: 0.92 }
  - input: "OK, thank you for the help."
    expected_output: { shouldEscalate: false, triggers: [], confidence: 0.95 }
```

---

### Playbook Governance Rules

#### Rule 1: Playbooks Separate from Prompts
Playbooks describe HOW to use and evaluate prompts; they are NOT prompts themselves.

**Playbook Structure:**

```yaml
---
name: "Escalation Workflow Playbook"
version: "1.0"
applies_to_prompt: "escalation-trigger-detection-v1.0.md"

# PURPOSE
purpose: "Guide practitioners in using escalation detection prompt for real-world claim conversations"

# WORKFLOW STEPS
workflow:
  - step: 1
    name: "Prepare Input"
    instructions: "Extract conversation transcript and sentiment history from chatbot logs"
    input_validation: "Verify conversation_state matches schema/conversation-payload.schema.json"
    
  - step: 2
    name: "Invoke Prompt"
    instructions: "Call escalation-trigger-detection-v1.0.md with prepared input"
    timeout: "2 seconds"
    error_handling: "If timeout, escalate immediately; log error"
    
  - step: 3
    name: "Interpret Output"
    instructions: "Parse escalation_decision response; verify triggers are recognized"
    quality_check: "Confidence ≥ 0.85 indicates high reliability; < 0.70 requires manual review"
    
  - step: 4
    name: "Route & Execute"
    instructions: "If escalate=true, route to escalation service; otherwise continue chatbot"
    
# EVALUATION CHECKLIST
evaluation_checklist:
  - "Tested prompt on 100+ real insurance conversations"
  - "Precision ≥ 95% (no false escalations)"
  - "Recall ≥ 85% (captures most genuine escalations)"
  - "Reviewed by domain expert (insurance adjuster)"
  - "Security review passed (no sensitive data exposure)"
  - "Latency acceptable for real-time use (< 2 sec)"
  - "Cost modeling complete (tokens per invocation)"

# UPGRADE PATH & VERSIONING
upgrade_path:
  v1.0_to_v2.0: "If adding fraud detection, create separate prompt; link in playbook dependencies"
  breaking_changes: "v1.0 output format is guaranteed stable; v2.0+ may introduce breaking changes"
  rollback_procedure: "If v2.0 fails, revert to v1.0; no data migration needed (stateless)"

# DEPENDENCIES
dependencies:
  prompts:
    - "escalation-trigger-detection-v1.0.md"
  external:
    - "Conversation Transcript Format Spec (v1.0)"
    - "Sentiment Analysis Service API"

# ANTI-PATTERNS & GOTCHAS
anti_patterns:
  - "DO NOT combine escalation detection + adjuster assignment in same prompt (violates SRP)"
  - "DO NOT reuse this playbook for fraud detection (different responsibility)"
  - "DO NOT skip input validation; malformed conversation_state causes hallucinations"

# APPROVAL & SIGN-OFF
approved_by: ["Architecture Lead", "Insurance Domain Expert"]
approved_date: "2026-02-23"
---
```

#### Rule 2: Approval & Version Control
- Playbooks require approval from Architecture Lead (code owner) before merge to `main`
- Version increments mandatory on changes: minor → v1.1, structural → v2.0, breaking → v3.0
- Changelog updated automatically via GitHub Actions

#### Rule 3: Change Justification & Impact Assessment
Every playbook change must include:
- **What changed:** Specific steps/instructions modified
- **Why changed:** Business or quality driver
- **Impact:** Does this affect downstream systems or other playbooks?
- **Testing:** Validation approach for the change

---

## GITHUB GOVERNANCE & BRANCHING

### Branching Strategy

#### Branch: `main`
**Purpose:** Production-approved prompts and playbooks only  
**Protection Rules:**
- Require pull request review (2 approvals minimum)
- Require status checks to pass (prompt validation, security scan)
- Require code owner review (GitHub CODEOWNERS file)
- Require up-to-date before merge

**Merge Criteria:**
- ✅ Prompt evaluation checklist completed
- ✅ SOLID principles verified
- ✅ RASCEF scope validated
- ✅ No duplicated prompt logic (DRY verified)
- ✅ Version number updated (patch or minor)
- ✅ Approved by: Architecture Lead + Domain Expert
- ✅ Security & privacy review passed

---

#### Branch: `develop`
**Purpose:** Integration branch for validated prompt updates; staging environment  
**Protection Rules:**
- Require pull request review (1 approval)
- Require status checks to pass

**Merge Criteria:**
- ✅ Feature branch tests pass locally
- ✅ Prompt evaluation checklist partially completed (not all criteria needed for develop)
- ✅ No obvious duplications

---

#### Branch: `feature/prompt-*`
**Purpose:** New prompt creation or major updates  
**Naming Convention:** `feature/prompt-{prompt-name}-{date}`  
**Example:** `feature/prompt-escalation-trigger-detection-2026-02-23`

**Workflow:**
1. Create branch from `develop`
2. Add prompt with complete metadata header
3. Add test cases and examples
4. Submit PR to `develop` with evaluation checklist
5. After develop approval, submit PR to `main` for final review

---

#### Branch: `feature/playbook-*`
**Purpose:** Playbook changes or additions  
**Naming Convention:** `feature/playbook-{playbook-name}-{date}`  
**Example:** `feature/playbook-escalation-workflow-2026-02-23`

**Workflow:**
1. Create branch from `develop`
2. Add/update playbook with approval fields
3. Link to corresponding prompt(s)
4. Submit PR to `develop`
5. Require approval from both Architecture Lead and corresponding Domain Expert
6. Merge to `main` only after Architecture Lead sign-off

---

#### Branch: `hotfix/prompt-*`
**Purpose:** Urgent production prompt fixes (e.g., prompt causing data loss, security issue)  
**Naming Convention:** `hotfix/prompt-{issue}-{date}`  
**Example:** `hotfix/prompt-security-pii-exposure-2026-02-23`

**Workflow:**
1. Create branch from `main` (NOT `develop`)
2. Minimal fix; no refactoring or scope expansion
3. Submit PR to `main` with expedited review (1 approval acceptable if urgent)
4. Version increment: patch only (v1.0 → v1.1)
5. After merge to `main`, create PR to merge back to `develop` (reverse merge)

---

### Pull Request Requirements

#### Template: Prompt/Playbook PR

```markdown
## Type
- [ ] New Prompt
- [ ] Prompt Update
- [ ] New Playbook
- [ ] Playbook Update
- [ ] Hotfix

## Description
Provide clear description of what this prompt/playbook does and why it's needed.

## Related Feature(s)
Link to feature or issue: #123

## Prompt Evaluation Checklist
- [ ] Metadata header complete (name, version, purpose, scope, frameworks)
- [ ] Input/output schemas defined and linked
- [ ] Test cases provided (≥3 happy path, ≥2 edge cases)
- [ ] Evaluation criteria specified (accuracy, latency, etc.)
- [ ] No duplicated logic verified (searched existing prompts)
- [ ] SOLID principles applied:
  - [ ] Single Responsibility: Prompt has one clear goal
  - [ ] Open/Closed: Extensible without modification
  - [ ] Liskov Substitution: Can replace prior version without breaking consumers
  - [ ] Interface Segregation: Input/output contracts minimal & focused
  - [ ] Dependency Inversion: Accepts interfaces, not concrete implementations
- [ ] DRY principle enforced: No context repetition
- [ ] YAGNI applied: All scope is necessary and justified

## RASCEF Scope Validation
- [ ] Scope clearly stated (what's in, what's out)
- [ ] Stakeholders identified if relevant
- [ ] Constraints respected (no policy rules, no SLA definitions, etc.)
- [ ] Exceptions documented

## Security & Privacy Review
- [ ] No hardcoded credentials or API keys
- [ ] No sensitive example data (PII, PHI)
- [ ] GDPR/CCPA compliance verified (if applicable)
- [ ] Audit logging requirements addressed

## Impact Assessment
- Affected services/prompts: [list]
- Breaking changes: [yes/no, why]
- Backward compatibility: [yes/no]
- Rollback procedure: [describe how to revert if issues found]

## Testing Done
Describe local testing, prompt evaluation, and validation performed.

## Reviewers & Approvals
Request review from:
- @architecture-lead (mandatory)
- @domain-expert-insurance (if domain-specific)
- @security-team (if privacy/security related)
```

---

### Versioning Rules

| Change Type | Version Bump | Example | Trigger |
|---|---|---|---|
| **Minor Addition** | Patch (v1.0 → v1.1) | Clarify existing instruction; add non-breaking test case | Fully backward compatible |
| **Structural Change** | Minor (v1.0 → v2.0) | Change output format; add new optional field | May require consumer updates |
| **Breaking Logic Change** | Major (v1.0 → v3.0) | Remove field; change core responsibility | Requires consumer migration |

**Version Syntax:** `major.minor.patch` (Semantic Versioning)

---

### Governance Controls

#### Control 1: Audit Log (GitHub)
- GitHub Actions logs all PR merges with: date, author, approvers, commit SHA, changes
- Immutable audit trail available in GitHub repo settings
- Monthly audit reports generated for compliance

#### Control 2: Change Justification
- Every PR must include "Why": business driver, quality improvement, security fix
- Blanks PRs without justification rejected by code owners

#### Control 3: Prompt Impact Assessment
- Document which systems/services use this prompt
- Identify breaking changes and manual migration steps
- Include rollback procedure

#### Control 4: Automated Validation
GitHub Actions workflow triggered on PR:
```yaml
name: Prompt Validation
on: [pull_request]

jobs:
  validation:
    runs-on: ubuntu-latest
    steps:
      - uses: actions/checkout@v3
      
      - name: Validate Prompt Metadata
        run: |
          for file in docs/prompts/*.md; do
            validate_metadata.sh "$file"
          done
      
      - name: Check for Duplicated Logic
        run: |
          check_duplicates.sh docs/prompts/
      
      - name: Lint Markdown
        run: npx markdownlint docs/prompts/ docs/playbooks/
      
      - name: Verify Schemas
        run: |
          validate_schemas.sh docs/ schemas/
      
      - name: Security Scan
        run: |
          grep -r "api_key\|password\|secret" docs/prompts/ && exit 1 || true
      
      - name: Link Validation
        run: |
          validate_links.sh docs/
```

---

## PROMPT v1.0 TEMPLATE

Below is a reusable, SOLID-compliant prompt template for creating new prompts:

```markdown
---
name: "[PROMPT_NAME]"
version: "1.0"
created_date: "2026-02-23"
last_updated: "2026-02-23"
author: "[YOUR_NAME]"
domain: "Insurance Claims Escalation"

# ============================================================
# PURPOSE & RESPONSIBILITY (SOLID SRP)
# ============================================================
purpose: "[State exactly what this prompt does, in one sentence]"

single_responsibility: |
  This prompt has ONE responsibility:
  [Describe the single, atomic task this prompt performs]
  
  NOT responsible for:
  - [list things this prompt doesn't do]
  - [explain why they're separate]

# ============================================================
# SCOPE (RASCEF Boundaries)
# ============================================================
scope:
  in:
    - "[Input type 1, with example]"
    - "[Input type 2, with example]"
  out:
    - "[Output structure 1]"
    - "[Output structure 2]"
  constraints:
    - "[Boundary 1: what this prompt doesn't handle]"
    - "[Boundary 2]"
  exceptions:
    - "[Exception 1: when this prompt should escalate/fail gracefully]"
    - "[Exception 2]"

# ============================================================
# FRAMEWORKS & PRINCIPLES
# ============================================================
frameworks:
  - "COSTAR (Chain-of-Thought component)"
  - "Other frameworks as applicable"

solid_mapping:
  single_responsibility: "[How this prompt isolates one concern]"
  open_closed: "[How this prompt is extensible]"
  liskov_substitution: "[How newer versions are drop-in replacements]"
  interface_segregation: "[Input/output contracts are minimal]"
  dependency_inversion: "[What interfaces this prompt depends on]"

principles:
  dry: "[No duplicated context; references shared specs]"
  yagni: "[All scope is necessary; nothing extra]"
  kiss: "[Clear, simple logic; no unnecessary complexity]"

# ============================================================
# EXTERNAL DEPENDENCIES
# ============================================================
dependencies:
  - name: "[Prompt/Schema Name]"
    version: "[v1.0]"
    reason: "[Why this prompt depends on it]"

models_used: []

known_limitations:
  - "[Limitation 1 and mitigation]"
  - "[Limitation 2]"

# ============================================================
# INPUT DEFINITION (Interface Segregation)
# ============================================================
inputs:
  - name: "input_1"
    description: "[What this input is]"
    type: "object|string|array"
    required: true
    schema: "[Link to schema or inline spec]"
    example: |
      {
        "key": "value"
      }
    notes: "[Any special handling or validation]"

# ============================================================
# OUTPUT DEFINITION (Interface Segregation)
# ============================================================
outputs:
  - name: "output_1"
    description: "[What this output represents]"
    type: "object|string|array"
    schema: "[Link to schema or inline spec]"
    example: |
      {
        "key": "value"
      }
    notes: "[Always present, even on error cases]"

# ============================================================
# EVALUATION & TESTING
# ============================================================
evaluation_criteria:
  - "[Criterion 1: metric method, target]"
  - "[Criterion 2]"

test_cases:
  - name: "Happy Path 1"
    input: "[Example input]"
    expected_output: "[Expected output]"
    why: "[Why this tests the core responsibility]"
  
  - name: "Happy Path 2"
    input: "[Example input]"
    expected_output: "[Expected output]"
    why: "[Why this tests an important case]"
  
  - name: "Edge Case 1"
    input: "[Boundary input]"
    expected_output: "[Graceful handling]"
    why: "[Why this edge case matters]"

# ============================================================
# VERSION HISTORY
# ============================================================
version_history:
  - version: "1.0"
    date: "2026-02-23"
    changes: "Initial release"
    breaking: false
---

## PROMPT SYSTEM INSTRUCTIONS

You are [role].

Your responsibility is: [single_responsibility]

You will receive input in this format: [input schema summary]

You must produce output in this format: [output schema summary]

### CONSTRAINTS
[List hard constraints that guide your reasoning]

### REASONING APPROACH
[Describe how you'll think through the problem, step-by-step]
[Use Chain-of-Thought if complex; keep controlled and focused]

### OUTPUT STRUCTURE
[Provide template for output; ensure it matches schema]

---

## EXAMPLE

**Input:**
```
[Example input from test case]
```

**Output:**
```
[Example output from test case]
```

---

## ANTI-PATTERNS (DO NOT)
- [Anti-pattern 1]
- [Anti-pattern 2]
```

---

## PLAYBOOK META-FRAMEWORK

### How to Structure Architecture Prompts

**Step 1: Define the Atomic Responsibility**
Start with a single, testable responsibility. Ask:
- What does this prompt do?
- What does it NOT do?
- Can it be broken into smaller prompts?

**Step 2: Map SOLID Principles to Prompt Design**
| SOLID Principle | Prompt Application |
|---|---|
| **SRP** | One responsibility per prompt; separate concerns |
| **Open/Closed** | Extensible inputs (accept new data fields); outputs backward compatible |
| **Liskov** | Newer prompt versions work as drop-in replacements |
| **Interface Segregation** | Input/output contracts minimal, focused, schema-driven |
| **Dependency Inversion** | Prompt accepts interfaces (schema), not concrete data |

**Step 3: Eliminate Duplication (DRY)**
- Search existing prompts for similar logic
- If 80% overlap, reuse; link in dependencies
- Extract common sub-tasks into separate prompts
- Document dependency graph

**Step 4: Remove Unnecessary Scope (YAGNI)**
- Every input field should be used
- Every output field should be necessary
- Every instruction should drive toward the single responsibility
- Remove "nice-to-have" features

**Step 5: Simplify (KISS)**
- Plain language; avoid jargon
- Linear reasoning; avoid nested conditionals
- Explicit examples; avoid assumptions
- Test simplicity: could a junior engineer understand this prompt?

---

### Prompt Anti-Patterns

| Anti-Pattern | Bad Example | Good Alternative |
|---|---|---|
| **God Prompt** | "Analyze conversation, detect fraud, classify triggers, extract data, route to queue, generate summary, notify adjuster" | Create 5 separate prompts; chain them in playbook |
| **Duplicated Logic** | Two prompts: sentiment-insurance-v1.0, sentiment-claims-v1.0 | One reusable prompt: sentiment-analysis-v1.0 |
| **Over-Specification** | 50-field output with 30 optional fields | Minimal output; only required fields |
| **Unclear Responsibility** | Purpose: "Help with claims" | Purpose: "Classify claim fraud risk as low/medium/high" |
| **No Input Validation** | Accepts conversational text without schema | Validates against conversation-payload.schema.json |
| **Silent Failures** | Returns empty result if prompt fails | Explicit error response with reasoning |
| **Hallucinated Context** | Prompt invents data not in input | Prompt explicitly states source of each claim |

---

### Prompt Evaluation Checklist

**For Code Owners to validate PRs:**

```
[ ] Metadata Complete
  [ ] Name, version, purpose, scope all present
  [ ] Input/output schemas linked or defined
  [ ] Test cases provided (≥5)
  [ ] Evaluation criteria measurable

[ ] SOLID Compliance
  [ ] Single responsibility (does ONE thing)
  [ ] Can be extended without modification
  [ ] Backward compatible with prior version
  [ ] Input/output contracts minimal
  [ ] Dependencies are interfaces, not concrete

[ ] DRY Principle
  [ ] No similar prompt already exists
  [ ] No duplicated context from other prompts
  [ ] Shared specs (schemas, formats) reused

[ ] YAGNI Principle
  [ ] All inputs are actually used
  [ ] All outputs are necessary
  [ ] No optional "nice-to-have" scope

[ ] KISS Principle
  [ ] Clear, plain language (no jargon)
  [ ] Reasoning is straightforward
  [ ] Examples are concrete and unambiguous

[ ] Quality Checks
  [ ] Test cases cover happy path + edge cases
  [ ] Evaluation criteria are measurable
  [ ] Known limitations documented
  [ ] Errors handled explicitly (no silent failures)

[ ] Security & Privacy
  [ ] No hardcoded secrets
  [ ] No PII/PHI in examples
  [ ] Data handling compliant with privacy regs
  [ ] Audit logging requirements addressed

[ ] No Breaking Changes (or documented)
  [ ] Output format unchanged (or v major bumped)
  [ ] Input expectations backward compatible (or documented)
  [ ] Migration path provided if breaking

[ ] Architecture Impact
  [ ] Related services/prompts identified
  [ ] Integration points documented
  [ ] Rollback procedure clear
```

---

### v1.0 → v2.0 Evolution Strategy

**When to Create v2.0:**
- Major structural change (e.g., output format changes)
- Responsibility expansion that requires input changes
- Breaking change to dependent systems

**Migration Path v1.0 → v2.0:**

```yaml
release_plan:
  phase_1_preparation:
    - Create feature/prompt-name-v2.0 branch
    - Implement v2.0 alongside v1.0 (both in repo)
    - Version explicitly in names: escalation-v1.0.md, escalation-v2.0.md
    - Test v2.0 extensively before public release
  
  phase_2_rollout:
    - Merge v2.0 to develop; run integration tests
    - Merge to main; tag as v2.0 release
    - Update playbooks to document both versions
    - Communicate migration path to consuming services
  
  phase_3_migration:
    - Services gradually migrate from v1.0 → v2.0
    - Feature flags enable gradual rollout (A/B testing)
    - Monitor v1.0 vs v2.0 performance metrics
    - Sunset v1.0 after 2-3 months (document deprecation)
  
  rollback_procedure:
    - If v2.0 fails, revert to v1.0
    - No data migration needed (prompts are stateless)
    - Clear rollback procedure documented in release notes
```

---

### Governance Workflow Guide

**As a Prompt Author:**

1. **Create Feature Branch**
   ```bash
   git checkout develop
   git pull origin develop
   git checkout -b feature/prompt-my-new-prompt-2026-02-23
   ```

2. **Write Prompt with Complete Metadata**
   - Use `_prompt-template-v1.0.md` as starting point
   - Fill in metadata, inputs, outputs, test cases
   - Link to schemas in `/schemas/`

3. **Add Examples & Test Cases**
   - Include ≥3 happy path examples
   - Include ≥2 edge case examples
   - Document expected behavior

4. **Submit PR to `develop`**
   - Complete PR template in full
   - Check all boxes in evaluation checklist
   - Request review from @architecture-lead
   - If domain-specific, request @domain-expert

5. **Address Feedback**
   - Reviewers may request clarifications
   - Fix evaluation criteria, add test cases, etc.
   - Re-request review when complete

6. **Merge to `develop` (1 approval required)**

7. **Submit PR to `main`** (only after `develop` stability verified)
   - Require 2 approvals: Architecture Lead + Domain Expert
   - Run full test suite

8. **Merge to `main` & Tag Release**
   - Version tag: `prompt-name-v1.0`
   - Append to `VERSION_HISTORY.md`

**As a Code Owner (Architecture Lead):**

1. **Review Metadata Completeness**
   - All required fields present?
   - Purpose clear and single-responsibility?

2. **Verify No Duplication (DRY)**
   - Search existing prompts for overlap
   - Check dependency graph
   - Ask author: why not extend existing prompt?

3. **Check SOLID Compliance**
   - SRP: Does this prompt do ONE thing?
   - OCP: Can it be extended without modification?
   - DIP: Does it depend on interfaces, not concrete data?

4. **Validate Test Cases & Evaluation**
   - Are test cases sufficient?
   - Are evaluation criteria measurable?
   - Would I trust this prompt in production?

5. **Security & Privacy Review**
   - No secrets hardcoded?
   - No PII in examples?
   - Audit logging requirements addressed?

6. **Approve or Request Changes**
   - Approve if all checks pass
   - Request changes with specific feedback
   - Re-review when changes complete

---

## RICE PRIORITIZATION

### Feature-Level Scoring

#### Feature 1: Intelligent Escalation & Conversation Handoff Service

| RICE Dimension | Assessment | Rationale |
|---|---|---|
| **Reach** | 80-90% of claims | Affects majority of escalation workflows; handles explicit requests + sentiment triggers |
| **Impact** | High (significant improvement) | Eliminates information repetition; enables adjuster context in seconds; improves NPS |
| **Confidence** | High (85%) | Escalation logic proven; event-driven patterns stable; integration complexity moderate |
| **Effort** | Medium-High (6-8 sprints) | Requires API design, microservice implementation, event infrastructure, testing |
| **Priority Score** | **HIGHEST** | Essential foundation; highest user impact; reasonable confidence |

**Business Driver:** Solves core user pain point (information repetition); foundational for other escalation features.

---

#### Feature 2: Adjuster Unified Case Display & Context API

| RICE Dimension | Assessment | Rationale |
|---|---|---|
| **Reach** | 90%+ of escalated cases | Applies to all escalations; impacts adjuster efficiency directly |
| **Impact** | High (significant improvement) | Reduces adjuster context-switching; faster claim assessment; faster resolution |
| **Confidence** | High (80%) | Data aggregation patterns proven; eventual consistency acceptable; moderate integration risk |
| **Effort** | Medium (5-6 sprints) | Requires unified API design, caching layer, adjuster dashboard UI integration |
| **Priority Score** | **HIGH** | Directly enables Feature 1; high reach + impact; moderate effort |

**Business Driver:** Unlocks adjuster productivity; enables faster claim resolution; measurable handle-time improvement.

---

### Recommended Delivery Sequence

**Phase 1 (MVP - Weeks 1-8):** Feature 1 (Escalation & Handoff Service)
- Implement microservice with event publishing
- Build escalation evaluation API
- Establish conversation logging
- Core handoff mechanism working

**Deliverables:**
- Escalation Service API (production-ready)
- Conversation Log Service (immutable records)
- Event publishing (Kafka topics)
- Audit logging infrastructure

**Success Criteria:**
- Escalation API latency < 2 seconds
- Zero escalation data loss
- 100% audit trail completeness
- Integration tests pass with chatbot service

---

**Phase 2 (Enhancement - Weeks 9-14):** Feature 2 (Adjuster Context API)
- Build unified context API
- Implement read-optimized caching layer
- Integrate with adjuster dashboard
- Add search & navigation capabilities

**Deliverables:**
- Unified Case Context API (production-ready)
- Adjuster dashboard integration
- Full-text search indexing
- Cache invalidation logic

**Success Criteria:**
- Context API latency < 500ms (cached)
- Adjuster can view complete case in < 3 seconds
- Search functionality tested with realistic data
- Adjuster satisfaction feedback positive

---

## DOCUMENTATION STANDARDS

### Required Artifacts

1. **Architecture Decision Records (ADRs)**
   - Why microservices over monolith?
   - Why event-driven patterns?
   - Why CQRS for conversation + claims data?

2. **API Specifications**
   - OpenAPI 3.0 specs for all services
   - Examples for every endpoint
   - Error codes and handling

3. **Data Models & Schema**
   - Database schema with constraints
   - JSON schemas for all service inputs/outputs
   - Data lineage documentation

4. **Security & Compliance**
   - Authentication flow diagram
   - Authorization matrix (who can access what)
   - Audit logging specification
   - Data retention policy

5. **Operational Runbooks**
   - How to escalate if escalation service fails
   - How to rollback a bad deployment
   - Alert definitions and thresholds

---

## VERSION CONTROL

| Element | Value |
|---|---|
| **Document Version** | 2.0 |
| **Use Case** | Insurance Claims – Speak to Human Adjuster |
| **Learning Focus** | AI-Assisted Software Architecture & PromptOps |
| **Last Updated** | 23 February 2026 |
| **Frameworks** | COSTAR, RASCEF, RICE, SOLID, DRY, YAGNI, KISS |
| **Next Review** | Post-MVP Phase 1 completion (Week 8) |

---

**End of Document**
