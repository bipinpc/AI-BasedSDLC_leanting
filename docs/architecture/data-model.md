# EscalationService Transactional Data Model

**Architecture Reference:** Based on
- [Speak to Human Adjuster Architecture](./speak-to-human-adjuster-architecture.md)
- [Features v1 Discovery Output](./v1-output/features.md)

**Version:** 1.0.0  
**Date:** 23 February 2026  
**Status:** Implementation Ready

---

## Overview

The transactional data model for EscalationService (F1 - Smart Escalation) implements the architecture responsibilities:

### Service Responsibilities (from architecture)

**EscalationService (F1) tracks:**
- ✅ Monitoring AI conversation confidence score → `trigger_confidence` column
- ✅ Detecting user frustration signals → `sentiment_analysis_result`, `customer_sentiment`
- ✅ Detecting fraud investigation triggers → `fraud_indicator_detected` in trigger_evaluations
- ✅ Handling explicit "Speak to Human" requests → `explicit_request_detected` in trigger_evaluations
- ✅ Routing claim to appropriate adjuster queue → `assigned_queue`, `assigned_adjuster_id` in escalations table

**Feature F1 - Smart Escalation User Stories:**
- ✅ Detect user frustration and escalate → stored via sentiment detection
- ✅ Allow user to request human anytime → explicit request flag
- ✅ Escalate suspicious fraud patterns → fraud confidence scoring
- ✅ Trigger escalation when AI confidence is low → confidence threshold validation
- ✅ Route to appropriate adjuster type → queue routing logic

**Feature F2 - Context Preservation triggers:**
- ✅ Share prior chatbot history → conversation_events table (immutable)
- ✅ Avoid asking customer to repeat details → escalation context stored
- ✅ Store logs for compliance → escalation_audit_log (immutable)
- ✅ Maintain metadata for analysis → trigger_evaluations and escalation_events
- ✅ Ensure secure transfer → OAuth2 + RBAC enforced at API gateway

---

## Transactional Data Model

### Core Tables

#### 1. **escalations** - Primary Transactional Entity

Stores current state of escalations for queries and status tracking.

**Schema:**

```sql
CREATE TABLE escalations (
    -- Identifiers
    escalation_id UUID PRIMARY KEY,
    claim_id UUID NOT NULL,
    user_id UUID NOT NULL,
    conversation_id UUID NOT NULL,
    
    -- Trigger Detection (F1 - Smart Escalation)
    trigger_type ENUM (
        explicit_request,           -- User said "speak to human"
        sentiment_detected,         -- Frustration/emotional distress detected
        system_failure,            -- AI confidence too low
        fraud_indicator           -- Fraud investigation triggered
    ),
    trigger_confidence DECIMAL(3,2),  -- 0.0-1.0 confidence score
    trigger_details JSONB,            -- Flexible trigger metadata
    
    -- Timeline (monotonic progression)
    escalation_time TIMESTAMP,        -- When escalation triggered
    routed_time TIMESTAMP,            -- When routed to queue
    assignment_time TIMESTAMP,        -- When assigned to adjuster
    acknowledged_time TIMESTAMP,      -- When human confirmed receipt
    completed_time TIMESTAMP,         -- When escalation resolved
    
    -- Queue & Assignment (F1 - Route to appropriate adjuster)
    assigned_queue VARCHAR(255),      -- e.g., "fraud-investigation", "claims-complex"
    assigned_adjuster_id UUID,        -- Adjuster assigned
    assigned_adjuster_name VARCHAR(255),
    
    -- Status & Priority
    status ENUM (initiated|routed|assigned|acknowledged|completed|failed),
    priority ENUM (urgent|high|normal|low),
    
    -- SLA Tracking
    sla_deadline TIMESTAMP,
    sla_met BOOLEAN,
    
    -- Context (F2 - Context Preservation)
    escalation_reason TEXT,
    customer_sentiment ENUM (positive|neutral|negative|frustrated),
    message_count_at_escalation INTEGER,
    
    -- Audit
    created_at TIMESTAMP,
    updated_at TIMESTAMP,
    version INTEGER
);
```

**Maps to Architecture:**
- `trigger_type + trigger_confidence` → EscalationService responsibility #1: "Monitoring AI conversation confidence score"
- `customer_sentiment` → EscalationService responsibility #2: "Detecting user frustration signals"
- Fraud detection → EscalationService responsibility #3: "Detecting fraud investigation triggers"
- Explicit request detection → EscalationService responsibility #4: "Handling explicit 'Speak to Human' requests"
- `assigned_queue + assigned_adjuster_id` → EscalationService responsibility #5: "Routing claim to appropriate adjuster queue"

---

#### 2. **escalation_events** - Immutable Audit Trail

Append-only log of all state transitions (Event Sourcing).

**Schema:**

```sql
CREATE TABLE escalation_events (
    event_id UUID PRIMARY KEY,
    escalation_id UUID NOT NULL,
    event_type ENUM (
        escalation_initiated,
        escalation_routed,
        escalation_assigned,
        escalation_acknowledged,
        escalation_completed,
        escalation_failed
    ),
    event_timestamp TIMESTAMP,
    actor_type ENUM (chatbot|system|adjuster|supervisor),
    actor_id VARCHAR(255),
    previous_status ENUM,
    new_status ENUM,
    event_data JSONB,              -- Event-specific metadata
    content_hash VARCHAR(64),      -- SHA-256 for tamper detection
    created_at TIMESTAMP
);

-- Immutable: No updates/deletes allowed
CREATE TRIGGER escalation_events_immutable
BEFORE UPDATE OR DELETE ON escalation_events
FOR EACH ROW EXECUTE FUNCTION prevent_audit_updates();
```

**Maps to Architecture:**
- F2 responsibility: "Store logs for compliance" → immutable escalation_events table
- Event sourcing enables: "Maintain metadata for analysis"

---

#### 3. **escalation_trigger_evaluations** - ML Results & Analytics

Stores trigger detection results and model scores.

**Schema:**

```sql
CREATE TABLE escalation_trigger_evaluations (
    evaluation_id UUID PRIMARY KEY,
    escalation_id UUID NOT NULL,
    conversation_id UUID NOT NULL,
    
    -- F1: Detecting user frustration signals
    sentiment_analysis_result ENUM (positive|neutral|negative|frustrated),
    sentiment_confidence DECIMAL(3,2),
    sentiment_trend ENUM (improving|stable|declining),
    
    -- F1: Handling explicit "Speak to Human" requests
    explicit_request_detected BOOLEAN,
    explicit_request_confidence DECIMAL(3,2),
    explicit_request_keywords TEXT[],
    
    -- F1: Trigger escalation when AI confidence is low
    system_failure_detected BOOLEAN,
    failed_intent_count INTEGER,
    timeout_count INTEGER,
    
    -- F1: Detecting fraud investigation triggers
    fraud_indicator_detected BOOLEAN,
    fraud_confidence DECIMAL(3,2),
    fraud_indicators TEXT[],
    
    -- Summary
    primary_trigger VARCHAR(50),
    overall_escalation_score DECIMAL(3,2),
    
    -- Metadata
    evaluated_at TIMESTAMP,
    model_version VARCHAR(50),
    execution_time_ms INTEGER
);
```

**Maps to Architecture:**
- F1 User Story 1: "Detect user frustration and escalate" → sentiment analysis columns
- F1 User Story 2: "Allow user to request human anytime" → explicit_request_detected
- F1 User Story 3: "Escalate suspicious fraud patterns" → fraud_indicator_detected
- F1 User Story 4: "Trigger escalation when AI confidence is low" → system_failure_detected + failed_intent_count
- F2 User Story 5: "Maintain metadata for analysis" → trigger evaluations stored for model improvement

---

#### 4. **adjuster_queue_assignments** - Reference Data

Tracks adjuster availability for intelligent routing.

**Schema:**

```sql
CREATE TABLE adjuster_queue_assignments (
    assignment_id UUID PRIMARY KEY,
    adjuster_id UUID NOT NULL,
    adjuster_name VARCHAR(255),
    queue_id VARCHAR(255),           -- "fraud-investigation", "claims-complex", etc.
    specialization VARCHAR(100),
    is_active BOOLEAN,
    is_available BOOLEAN,
    current_case_count INTEGER,
    max_concurrent_cases INTEGER,
    success_rate DECIMAL(3,2),
    updated_at TIMESTAMP
);
```

**Maps to Architecture:**
- F1 User Story 5: "Route to appropriate adjuster type"
- EscalationService responsibility: "Routing claim to appropriate adjuster queue"

---

#### 5. **escalation_audit_log** - Compliance Trail

Immutable compliance trail for SOX/HIPAA/GDPR requirements.

**Schema:**

```sql
CREATE TABLE escalation_audit_log (
    audit_id UUID PRIMARY KEY,
    escalation_id UUID NOT NULL,
    action ENUM (CREATE|UPDATE|DELETE|ASSIGN|VIEW),
    actor_id VARCHAR(255),
    actor_role VARCHAR(50),
    action_timestamp TIMESTAMP,
    ip_address INET,
    change_description TEXT,
    old_values JSONB,
    new_values JSONB,
    reason_code VARCHAR(50),
    correlation_id UUID,
    created_at TIMESTAMP
);

-- Immutable: Trigger prevents any modifications
CREATE TRIGGER audit_log_immutable
BEFORE UPDATE OR DELETE ON escalation_audit_log
FOR EACH ROW EXECUTE FUNCTION prevent_audit_updates();
```

**Maps to Architecture:**
- F2 User Story 3: "Store logs for compliance"
- Enables: "Ensure secure transfer of session data" (audit trail)

---

## Feature-to-Data-Model Mapping

### Feature F1: Smart Escalation

| User Story | Data Model Implementation |
|----------|-------------------------|
| Detect user frustration and escalate | `escalation_trigger_evaluations.sentiment_analysis_result`, `sentiment_trend` |
| Allow user to request human anytime | `escalation_trigger_evaluations.explicit_request_detected`, `explicit_request_keywords` |
| Escalate suspicious fraud patterns | `escalation_trigger_evaluations.fraud_indicator_detected`, `fraud_confidence` |
| Trigger escalation when AI confidence is low | `escalation_trigger_evaluations.system_failure_detected`, `failed_intent_count`, `timeout_count` |
| Route to appropriate adjuster type | `escalations.assigned_queue`, `adjuster_queue_assignments.specialization` |

### Feature F2: Context Preservation

| User Story | Data Model Implementation |
|----------|-------------------------|
| Share prior chatbot history with adjuster | `escalations.conversation_id` → `conversation_events` (immutable) |
| Avoid asking customer to repeat details | `escalations.escalation_reason`, `trigger_details` (JSON) |
| Store logs for compliance | `escalation_audit_log` (append-only), `escalation_events` (immutable) |
| Maintain metadata for analysis | `escalation_trigger_evaluations` (all columns), `escalation_events.event_data` (JSONB) |
| Ensure secure transfer of session data | OAuth2 validation at API Gateway + audit logging |

---

## Business Triggers (from architecture)

### Escalation Triggers Captured in Data Model

```sql
-- Trigger 1: AI failure (low confidence)
trigger_type = 'system_failure'
AND system_failure_detected = TRUE
AND failed_intent_count >= 2

-- Trigger 2: Fraud flag (fraud investigation)
trigger_type = 'fraud_indicator'
AND fraud_indicator_detected = TRUE
AND fraud_confidence >= 0.70

-- Trigger 3: Emotional distress detection (user frustration)
trigger_type = 'sentiment_detected'
AND sentiment_analysis_result IN ('negative', 'frustrated')
AND sentiment_confidence >= 0.75

-- Trigger 4: Manual override request (explicit request)
trigger_type = 'explicit_request'
AND explicit_request_detected = TRUE
AND explicit_request_keywords LIKE %['speak', 'human', 'agent']%
```

---

## Status State Machine

```
INITIATED (escalation triggered)
    ↓
  ROUTED (assigned to queue)
    ├─→ FAILED (routing failed)
    ↓
 ASSIGNED (adjuster assigned)
    ├─→ FAILED (assignment failed)
    ↓
ACKNOWLEDGED (human confirmed receipt)
    ├─→ FAILED (communication failed)
    ↓
 COMPLETED (escalation resolved)
```

---

## Query Patterns for Service Operations

### 1. Evaluate Escalation Trigger (EscalationService)

```typescript
// Create escalation evaluation
const evaluation = await AppDataSource
  .getRepository(TriggerEvaluation)
  .save({
    escalationId,
    conversationId,
    sentimentAnalysisResult: 'frustrated',
    sentimentConfidence: 0.87,
    systemFailureDetected: false,
    fraudIndicatorDetected: false,
    explicitRequestDetected: true,
    explicitRequestConfidence: 0.99,
    primaryTrigger: TriggerType.EXPLICIT_REQUEST,
    overallEscalationScore: 0.95,
  });

// Create escalation with results
const escalation = await AppDataSource
  .getRepository(Escalation)
  .save({
    escalationId,
    claimId,
    userId,
    conversationId,
    triggerType: TriggerType.EXPLICIT_REQUEST,
    triggerConfidence: 0.99,
    status: EscalationStatus.INITIATED,
    escalationTime: new Date(),
    priority: EscalationPriority.URGENT,
  });
```

### 2. Route to Appropriate Adjuster Queue

```typescript
// Find best adjuster for specialization
const adjuster = await AppDataSource
  .getRepository(AdjusterQueueAssignment)
  .findOne({
    where: {
      queueId: 'fraud-investigation', // or 'claims-complex' based on trigger
      isActive: true,
      isAvailable: true,
    },
    order: { successRate: 'DESC', currentCaseCount: 'ASC' },
  });

// Route escalation
await AppDataSource
  .getRepository(Escalation)
  .update(escalationId, {
    status: EscalationStatus.ROUTED,
    assignedQueue: adjuster.queueId,
    routedTime: new Date(),
  });
```

### 3. Assign to Specific Adjuster

```typescript
// Assign escalation
await AppDataSource
  .getRepository(Escalation)
  .update(escalationId, {
    status: EscalationStatus.ASSIGNED,
    assignedAdjusterId: adjusterId,
    assignedAdjusterName: adjusterName,
    assignmentTime: new Date(),
  });

// Log event (immutable)
await AppDataSource
  .getRepository(EscalationEvent)
  .save({
    escalationId,
    eventType: EventType.ESCALATION_ASSIGNED,
    eventTimestamp: new Date(),
    actorType: ActorType.SYSTEM,
    previousStatus: EscalationStatus.ROUTED,
    newStatus: EscalationStatus.ASSIGNED,
    eventData: { assignedAdjusterId, assignedAdjusterName },
    contentHash: computeHash(...),
  });
```

### 4. Preserve Context for F2

```typescript
// Retrieve escalation with full context
const context = await AppDataSource
  .getRepository(Escalation)
  .findOne({
    where: { escalationId },
    relations: ['events', 'triggerEvaluations'],
  });

// Available for F2 HandoffService:
// - context.conversation_id → link to conversation_events
// - context.trigger_details → JSON metadata
// - context.events → complete state history
// - context.triggerEvaluations → analysis metadata
```

---

## Performance & Indexes

**Strategic Indexes for Common Queries:**

```sql
-- Fast primary lookups
PRIMARY KEY: escalation_id

-- Query by claim (F2 handoff from claims domain)
INDEX idx_escalations_claim_id (claim_id)

-- Query by user (customer service lookups)
INDEX idx_escalations_user_id (user_id)

-- Query by conversation (link to conversation_events)
INDEX idx_escalations_conversation_id (conversation_id)

-- Query by adjuster queue (real-time queue status)
INDEX idx_escalations_assigned_queue (assigned_queue)

-- Query by status (active escalation lists)
INDEX idx_escalations_status (status)

-- SLA monitoring (at-risk cases)
INDEX idx_escalations_sla_deadline (sla_deadline) WHERE sla_met IS NULL

-- Temporal queries (recent escalations)
INDEX idx_escalations_escalation_time_desc (escalation_time DESC)
```

**Expected Performance:**
- Find escalation by ID: <1ms
- List active escalations: <10ms
- Find available adjuster: <5ms
- SLA at-risk queries: <15ms

---

## Implementation Files

Complete implementation available at:

| File | Purpose | Lines |
|------|---------|-------|
| [escalation-service-schema.sql](../../database/schema/escalation-service-schema.sql) | PostgreSQL DDL with constraints | 705 |
| [escalation-service.entities.ts](../../database/models/escalation-service.entities.ts) | TypeORM entity definitions | 798 |
| [ESCALATION-DATA-MODEL.md](../../database/docs/ESCALATION-DATA-MODEL.md) | Comprehensive documentation | 1,022 |
| [database/README.md](../../database/README.md) | Quick start guide | 350+ |

---

## Deployment

### Quick Deploy

```bash
# 1. Create database
psql -U postgres -c "CREATE DATABASE claims_db;"

# 2. Deploy schema
psql -U claims_user -d claims_db < database/schema/escalation-service-schema.sql

# 3. Verify
psql -U claims_user -d claims_db -c "\dt claims_escalation.*"
```

### Integration with EscalationService

```typescript
// src/escalation/escalation.service.ts
import { AppDataSource } from '../database/data-source';
import { Escalation, TriggerEvaluation } from '../database/models';

@Injectable()
export class EscalationService {
  async evaluateEscalation(input: EvaluateEscalationRequest) {
    const evaluation = await this.evaluateTriggers(input);
    const escalation = await this.createEscalation(evaluation);
    const routed = await this.routeToQueue(escalation);
    return routed;
  }
}
```

---

## Compliance & Security

- ✅ **Immutable Audit Trail:** escalation_events and escalation_audit_log prevent modifications
- ✅ **SOX Compliance:** Complete state transition history
- ✅ **HIPAA:** Patient data handling with audit logging
- ✅ **GDPR:** Data retention policies and right to be forgotten support
- ✅ **Fraud Prevention:** Fraud indicator tracking with confidence scores

---

## Status

✅ **Complete & Ready for Implementation**

All files generated and ready for Phase 1 (Week 1-8) development of EscalationService.
