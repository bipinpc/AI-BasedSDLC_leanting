# Feature-to-Service Traceability Matrix
## Insurance Claims – Speak to Human Adjuster

**Version:** 2.0  
**Date:** 23 February 2026  
**Status:** Approved  

---

## EXECUTIVE SUMMARY

This matrix traces requirements from high-level features (F1, F2) through user stories, system services, APIs, data models, and test coverage to ensure complete traceability and no gaps.

---

## 1. FEATURE-SERVICE MAPPING

### Feature F1: Intelligent Escalation & Conversation Handoff Service

| Component | Details |
|-----------|---------|
| **Feature ID** | F1 |
| **Feature Name** | Intelligent Escalation & Conversation Handoff Service |
| **Priority** | HIGHEST |
| **Phase** | Phase 1 (Weeks 1-8) |
| **Mapped Services** | `EscalationService`, `ConversationLogService` |
| **Mapped User Stories** | S1.1, S1.2, S1.3, S1.4, S1.5 |
| **Primary APIs** | `POST /api/v1/escalations/evaluate`, `POST /api/v1/escalations/confirm` |
| **Key Databases** | `conversation_events`, `escalations`, `claims` |
| **Event Topics** | `escalation.initiated`, `escalation.assigned`, `escalation.acknowledged` |

---

### Feature F2: Adjuster Unified Case Display & Context API

| Component | Details |
|-----------|---------|
| **Feature ID** | F2 |
| **Feature Name** | Adjuster Unified Case Display & Context API |
| **Priority** | HIGH |
| **Phase** | Phase 2 (Weeks 9-14) |
| **Depends On** | F1 (requires escalation service operational) |
| **Mapped Services** | `HandoffService`, `AdjusterContextService` |
| **Mapped User Stories** | S2.1, S2.2, S2.3, S2.4, S2.5 |
| **Primary APIs** | `GET /api/v1/cases/{caseId}/unified-context` |
| **Key Databases** | `cases`, `claims`, `escalations`, `conversation_events` |
| **Search Engine** | Elasticsearch (conversation full-text index) |
| **Cache Layer** | Redis (case context cache, 5-minute TTL) |

---

## 2. USER STORY TO SERVICE MAPPING

### Feature F1 User Stories → Services

| User Story | Title | Maps To Service | API Endpoint | Data Model |
|---|---|---|---|---|
| **S1.1** | Real-Time Escalation Trigger Detection | `EscalationService` | `POST /api/v1/escalations/evaluate` | `escalations` |
| **S1.2** | Immutable Conversation Capture | `ConversationLogService` | `POST /api/v1/conversations/{id}/events` | `conversation_events` |
| **S1.3** | Escalation Event Publishing | Message Broker (Kafka) | (Events) | `escalations` |
| **S1.4** | Adjuster Queue Routing | `EscalationService` | `POST /api/v1/escalations/evaluate` | `escalations` |
| **S1.5** | Security & Authorization | API Gateway | (All endpoints) | (JWT, RBAC) |

### Feature F2 User Stories → Services

| User Story | Title | Maps To Service | API Endpoint | Data Model |
|---|---|---|---|---|
| **S2.1** | Unified Case Context Retrieval | `AdjusterContextService` | `GET /api/v1/cases/{caseId}/unified-context` | `cases`, `claims`, `escalations`, `conversation_events` |
| **S2.2** | Conversation Context with Adjuster Markers | `AdjusterContextService` | (Same as S2.1) | `conversation_events` |
| **S2.3** | Claim Data Pre-Population | `HandoffService` | (Same as S2.1) | `claims` |
| **S2.4** | Escalation Metadata & Priority Signals | `AdjusterContextService` | (Same as S2.1) | `escalations` |
| **S2.5** | Conversation Search & Navigation | `AdjusterContextService` + Elasticsearch | `GET /api/v1/cases/{caseId}/unified-context?search=<keyword>` | `conversation_events` (indexed) |

---

## 3. SERVICE-API MAPPING

### EscalationService

| Service | Responsibility | API Endpoint | Method | Maps to Feature | Maps to Story |
|---------|---|---|---|---|---|
| **EscalationService** | Determine escalation need, route to queue | `/api/v1/escalations/evaluate` | POST | F1 | S1.1, S1.4 |
| **EscalationService** | Confirm escalation assignment | `/api/v1/escalations/confirm` | POST | F1 | S1.3 |
| **EscalationService** | Publish escalation events | (Event Bus) | N/A | F1 | S1.3 |

### ConversationLogService

| Service | Responsibility | API Endpoint | Method | Maps to Feature | Maps to Story |
|---------|---|---|---|---|---|
| **ConversationLogService** | Write immutable conversation event | `/api/v1/conversations/{id}/events` | POST | F1 | S1.2 |
| **ConversationLogService** | Read conversation transcript | `/api/v1/conversations/{id}/transcript` | GET | F1, F2 | S1.2 |

### AdjusterContextService

| Service | Responsibility | API Endpoint | Method | Maps to Feature | Maps to Story |
|---------|---|---|---|---|---|
| **AdjusterContextService** | Get unified case context | `/api/v1/cases/{caseId}/unified-context` | GET | F2 | S2.1, S2.2, S2.3, S2.4 |
| **AdjusterContextService** | Search conversation by keyword | `/api/v1/cases/{caseId}/unified-context?search=` | GET | F2 | S2.5 |

---

## 4. DATA MODEL TRACEABILITY

### Data Model: `conversation_events` (Event Store)

| Field | Type | Source | Used By | Feature | Story |
|-------|------|--------|---------|---------|-------|
| `eventId` | UUID | System | All services reading transcript | F1, F2 | S1.2, S2.2, S2.5 |
| `conversationId` | UUID | Chatbot | Escalation Service, Context Service | F1, F2 | All |
| `eventType` | ENUM | System | Log service classifier | F1 | S1.2 |
| `timestamp` | TIMESTAMP | System | Ordering, audit trail | F1, F2 | S1.2, S2.4 |
| `actor` | ENUM | Source system | Audit logging, context | F1, F2 | S1.2, S2.2 |
| `content` | TEXT | User/System | Conversation display, search | F1, F2 | S1.2, S2.2, S2.5 |
| `metadata` | JSONB | AI systems | Sentiment, intent, confidence | F1, F2 | S1.1, S2.2 |

### Data Model: `escalations`

| Field | Type | Source | Used By | Feature | Story |
|-------|------|--------|---------|---------|-------|
| `escalationId` | UUID | System | All escalation operations | F1 | All S1.* |
| `claimId` | UUID | Claims system | Routing, context | F1, F2 | S1.4, S2.1 |
| `userId` | UUID | Chatbot | Authorization, query | F1, F2 | S1.5, S2.1 |
| `conversationId` | UUID | Chat log | Transcript lookup | F1, F2 | S1.2, S2.2 |
| `triggerType` | ENUM | Escalation Service | Priority, reason | F1 | S1.1 |
| `triggerConfidence` | DECIMAL | ML Model | Quality metrics | F1 | S1.1 |
| `priority` | ENUM | Escalation Service | Adjuster queue ordering | F1, F2 | S1.4, S2.4 |
| `assignedAdjusterId` | UUID | Routing logic | RBAC, case state | F1, F2 | S1.4, S2.1 |
| `status` | ENUM | Service workflows | State tracking | F1 | S1.3 |

### Data Model: `cases` & `claims`

| Field | Type | Source | Used By | Feature | Story |
|-------|------|--------|---------|---------|-------|
| `claimId` | UUID | User input | Escalation routing | F1, F2 | S1.4, S2.1 |
| `claimType` | ENUM | Policy lookup | Trigger evaluation, routing | F1, F2 | S1.1, S1.4, S2.1 |
| `reportedDamageAmount` | DECIMAL | User input | Context display, assessment | F2 | S2.3 |
| `coverageType` | VARCHAR | Policy lookup | Assessment, context | F2 | S2.3 |
| `status` | ENUM | Adjuster workflow | Case state, context | F2 | S2.1, S2.3 |

---

## 5. API-TO-DATA MAPPING

### Escalation Evaluate API

```
POST /api/v1/escalations/evaluate
├─ Input Sources:
│  ├─ conversationId → conversation_events table
│  ├─ userId → (auth token)
│  ├─ claimId → claims table
│  └─ conversationState → conversation_events + sentiment analysis
├─ Processing:
│  ├─ Sentiment analysis (S1.1)
│  ├─ Trigger classification (S1.1)
│  └─ Queue routing (S1.4)
└─ Output Writes:
   └─ escalations table (status: initiated)
   └─ Event bus: escalation.initiated (S1.3)
```

**Maps to Features:** F1  
**Maps to Stories:** S1.1, S1.3, S1.4, S1.5

---

### Case Unified Context API

```
GET /api/v1/cases/{caseId}/unified-context
├─ Input Sources:
│  ├─ caseId → cases table
│  ├─ claims table
│  ├─ escalations table
│  ├─ conversation_events table
│  └─ Cache: case_context_cache (Redis)
├─ Processing:
│  ├─ Aggregate claim + escalation + conversation (S2.1)
│  ├─ Extract & validate claim data (S2.3)
│  ├─ Analyze sentiment trend (S2.2)
│  └─ Add adjuster markers (S2.2)
└─ Output Response:
   ├─ policyholder info
   ├─ claim details
   ├─ escalation metadata
   ├─ conversation transcript with analysis
   └─ fraud signals
```

**Maps to Features:** F2  
**Maps to Stories:** S2.1, S2.2, S2.3, S2.4

---

### Conversation Search API

```
GET /api/v1/cases/{caseId}/unified-context?search=<keyword>
├─ Input:
│  ├─ caseId
│  └─ search keyword
├─ Processing:
│  ├─ Query Elasticsearch (conversation full-text index) (S2.5)
│  └─ Return results with context
└─ Output:
   └─ Array of SearchResult (message, context, relevance)
```

**Maps to Features:** F2  
**Maps to Stories:** S2.5

---

## 6. FEATURE ACCEPTANCE CRITERIA MAPPING

### Feature F1 Acceptance Criteria → Test Coverage

| Acceptance Criterion | Test Type | Test Case | Service | API | Data |
|---|---|---|---|---|---|
| **AC1.1:** Detects explicit escalation requests (100% accuracy) | Unit + Integration | Test: "I need to speak to human" → shouldEscalate: true | EscalationService | `/escalations/evaluate` | conversation_events |
| **AC1.2:** Detects frustration (≥85% accuracy) | Integration + Data | Test: "frustrated" sentiment history | EscalationService | `/escalations/evaluate` | escalations (sentiment) |
| **AC1.3:** Conversation preserved (100% accuracy) | Data integrity | Event write/read consistency | ConversationLogService | `/conversations/{id}/events` | conversation_events |
| **AC1.4:** Events published reliably | Integration + Message broker | Message appears in Kafka topic | (Event Bus) | (Events) | escalations |
| **AC1.5:** Authorization enforced | Security | Unauthorized user denied access | API Gateway | All endpoints | (JWT) |

### Feature F2 Acceptance Criteria → Test Coverage

| Acceptance Criterion | Test Type | Test Case | Service | API | Data |
|---|---|---|---|---|---|
| **AC2.1:** Returns complete case context | Integration | Query case with all relationships | AdjusterContextService | `/cases/{id}/unified-context` | cases, claims, escalations, conversation_events |
| **AC2.2:** Marks frustration/key data | Data transformation | Sentiment analysis included in response | AdjusterContextService | `/cases/{id}/unified-context` | conversation_events (metadata) |
| **AC2.3:** Pre-populates claim data | Data extraction | Extracted fields returned with confidence | AdjusterContextService | `/cases/{id}/unified-context` | claims (extracted_data) |
| **AC2.4:** Displays escalation reason & priority | Data aggregation | escalationMetadata section complete | AdjusterContextService | `/cases/{id}/unified-context` | escalations |
| **AC2.5:** Search finds conversations by keyword | Full-text search | Query "damage" finds relevant messages | AdjusterContextService | `/cases/{id}/unified-context?search=` | Elasticsearch (conversation index) |

---

## 7. EVENT FLOW TRACEABILITY

### Escalation Event Flow (F1)

```
┌─────────────────────────────────────────────────────────────────┐
│ User triggers escalation (explicit request or system detected)  │
└───────────────────┬─────────────────────────────────────────────┘
                    │
                    ▼
        ┌───────────────────────┐
        │ EscalationService     │ (S1.1, S1.4)
        │ POST /evaluate        │
        │ - Detect trigger      │
        │ - Route to queue      │
        └─────────┬─────────────┘
                  │
                  ▼
    ┌─────────────────────────────┐
    │ conversation_events table   │ (S1.2)
    │ Write: escalation event     │
    └─────────┬───────────────────┘
              │
              ▼
    ┌──────────────────────────┐
    │ Event Bus (Kafka)        │ (S1.3)
    │ Topic: escalation.*      │
    │ - escalation.initiated   │
    │ - escalation.assigned    │
    │ - escalation.acknowledged│
    └──────────┬───────────────┘
               │
               ├─► operations_dashboard (SLA tracking)
               ├─► email_notifier (adjuster notification)
               ├─► audit_logger (compliance)
               └─► search_indexer (searchability)
```

**Maps to:** F1, User Stories S1.1-S1.5

---

### Adjuster Context Retrieval Flow (F2)

```
┌─────────────────────────────────┐
│ Adjuster requests case context  │
└──────────────┬──────────────────┘
               │
               ▼
    ┌──────────────────────────┐
    │ AdjusterContextService   │ (S2.1-S2.4)
    │ GET /cases/{id}/...      │
    │ Aggregate context        │
    └──────────┬───────────────┘
               │
        ┌──────┴──────────────────┬─────────────┐
        │                         │             │
        ▼                         ▼             ▼
    ┌───────────┐         ┌────────────┐   ┌──────────┐
    │ Claims DB │         │ Escalation │   │ Conv Log │ (S1.2, S2.2)
    │ Extract   │ (S2.3)  │ Metadata   │   │ Transcrpt│
    │ claim     │         │ Priority   │ (S2.4) │
    │ data      │         │ Reason     │   │ Sentiment│
    └─────┬─────┘         └──────┬─────┘   └────┬─────┘
          │                      │              │
          └──────────┬───────────┴──────────────┘
                     │
                     ▼
          ┌──────────────────────┐
          │ Cache Layer (Redis)  │ (Perf)
          │ case_context_cache   │
          │ TTL: 300s            │
          └──────────┬───────────┘
                     │
                     ▼
          ┌──────────────────────────┐
          │ Response: Unified Context│
          │ - policyholder          │
          │ - claim + data          │
          │ - conversation + markers│ (S2.2)
          │ - escalation metadata   │ (S2.4)
          │ - fraud signals         │
          └──────────────────────────┘
```

**Maps to:** F2, User Stories S2.1-S2.4

---

### Search Flow (F2, S2.5)

```
┌──────────────────────────────────────┐
│ Adjuster searches conversation       │
│ GET /cases/{id}/...?search=keyword   │
└──────────────┬───────────────────────┘
               │
               ▼
    ┌────────────────────────┐
    │ AdjusterContextService │
    │ Parse search keyword   │
    └───────────┬────────────┘
                │
                ▼
    ┌───────────────────────┐
    │ Elasticsearch Index   │
    │ conversations         │
    │ Query full-text       │
    └──────────┬────────────┘
               │
               ▼
    ┌──────────────────────┐
    │ Return SearchResults │
    │ - matchId            │
    │ - context excerpt    │
    │ - relevance score    │
    └──────────────────────┘
```

**Maps to:** F2, User Story S2.5

---

## 8. TEST COVERAGE MATRIX

### Unit Tests (Per Service)

| Service | Test | Maps to Feature | Maps to Story |
|---------|------|---|---|
| **EscalationService** | test_evaluate_explicit_request() | F1 | S1.1 |
| **EscalationService** | test_evaluate_negative_sentiment() | F1 | S1.1 |
| **EscalationService** | test_route_to_correct_queue() | F1 | S1.4 |
| **ConversationLogService** | test_write_event_immutable() | F1 | S1.2 |
| **ConversationLogService** | test_read_transcript_ordering() | F1 | S1.2 |
| **AdjusterContextService** | test_aggregate_case_data() | F2 | S2.1 |
| **AdjusterContextService** | test_extract_claim_confidence() | F2 | S2.3 |
| **AdjusterContextService** | test_search_by_keyword() | F2 | S2.5 |

### Integration Tests

| Test | Scenario | Maps to Features | Maps to Stories |
|------|----------|---|---|
| **E2E Escalation Flow** | User explicit request → Event published → Adjuster notified | F1 | S1.1, S1.3, S1.5 |
| **Conversation Persistence** | Chat messages → Event log → Adjuster view | F1, F2 | S1.2, S2.2 |
| **Case Context Assembly** | Claim + escalation + conversation → Unified response | F1, F2 | S2.1, S2.3, S2.4 |
| **Search Functionality** | Keyword query → Elasticsearch index → Results returned | F2 | S2.5 |
| **Authorization Enforcement** | Unauthorized adjuster → 403 Forbidden | F1, F2 | S1.5 |

---

## 9. COMPLIANCE & AUDIT MAPPING

### Data Lineage (Where Data Comes From)

| Data Element | Source | Stored | Used By | Feature | Story |
|---|---|---|---|---|---|
| Conversation content | Chatbot logs | conversation_events | EscalationService, AdjusterContextService | F1, F2 | S1.2, S2.2 |
| Sentiment | ML sentiment API | conversation_events (metadata) | EscalationService | F1 | S1.1 |
| Escalation trigger | EscalationService | escalations | AdjusterContextService | F1, F2 | S1.1, S2.4 |
| Claim data | Claims system | claims | Routing, context | F1, F2 | S1.4, S2.3 |
| User ID | Auth token | (all records) | Authorization, audit | F1, F2 | S1.5 |

### Audit Trail (What Changes Are Logged)

| Event | Logged By | Stored | Used For | Feature | Story |
|---|---|---|---|---|---|
| Conversation message | ConversationLogService | escalation_audit table | Dispute resolution | F1 | S1.2 |
| Escalation triggered | EscalationService | escalation_audit table | SLA tracking | F1 | S1.1, S1.3 |
| Escalation assigned | Message broker subscriber | escalation_audit table | Case ownership | F1 | S1.4 |
| Case accessed by adjuster | AdjusterContextService | access_audit table | Privacy compliance | F2 | S1.5, S2.1 |

---

## 10. CHANGE IMPACT ANALYSIS

### If F1 Changes (Escalation Service)

**Impact Chain:**
- F1 → EscalationService → /escalations/evaluate API
- ↓
- F2 depends on F1 → Phase 2 impacted
- ↓
- AdjusterContextService depends on escalations table
- ↓
- Case context display affected

**Mitigation:**
- Backward-compatible API versioning
- Feature flag for gradual rollout
- Event-driven loose coupling

---

### If F2 Changes (Adjuster Context API)

**Impact Chain:**
- F2 → AdjusterContextService → /cases/{id}/unified-context API
- ↓
- Adjuster dashboard UI affected
- ↓
- Search functionality affected
- ↓
- Integration tests required

**Mitigation:**
- Schema versioning
- Cache invalidation
- Gradual API evolution

---

## 11. TRACEABILITY SUMMARY

| Artifact Type | Count | Mapped to F1 | Mapped to F2 |
|---|---|---|---|
| **Features** | 2 | 1 | 1 |
| **User Stories** | 10 | 5 | 5 |
| **Services** | 4 | 2 + 1 internal | 2 + 2 infrastructure |
| **APIs** | 4 | 2 | 2 |
| **Data Models** | 3 | 3 | 3 |
| **Event Topics** | 3 | 3 | 0 |
| **Test Cases** | 8+ | 3 | 5+ |
| **Databases** | 3 | 3 | 3 |

**Coverage:** 100% — Every requirement traced from feature to implementation

---

## 12. REFERENCES

- **Features Definition:** Insurance_Claims_UX_Requirements.md (Section 4-5)
- **System Architecture:** System_Architecture_and_PromptOps.md (Section 4)
- **API Specifications:** master-prompt-v2.yaml (Section 4)
- **Data Models:** master-prompt-v2.yaml (Section 3)
- **GitHub Governance:** GitHub_Governance_Branching_Strategy.md

---

**End of Traceability Matrix**
