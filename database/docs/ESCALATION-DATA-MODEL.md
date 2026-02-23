# EscalationService - Transactional Data Model

**Feature:** F1 (Intelligent Escalation & Conversation Handoff Service)  
**Priority:** HIGHEST  
**Phase:** Phase 1 (Weeks 1-8)  
**Version:** 1.0.0  
**Date:** 23 February 2026

---

## Table of Contents

1. [Overview](#overview)
2. [Core Entities](#core-entities)
3. [Entity Relationships](#entity-relationships)
4. [Constraints & Validations](#constraints--validations)
5. [Indexes & Performance](#indexes--performance)
6. [Data Flows](#data-flows)
7. [Immutability Guarantees](#immutability-guarantees)
8. [Migration Guide](#migration-guide)
9. [Query Patterns](#query-patterns)

---

## Overview

The EscalationService data model consists of **5 core tables** handling:

- **Escalations** - Current state of escalations (mutable, transactional)
- **EscalationEvents** - Immutable audit trail of all state transitions
- **TriggerEvaluations** - Trigger detection results and analytics
- **AdjusterQueueAssignments** - Adjuster availability and workload
- **EscalationAuditLog** - Compliance audit trail (immutable, append-only)

### Design Principles

- ✅ **Event Sourcing** - Complete history via escalation_events table
- ✅ **Immutability** - Append-only audit logs, no deletes
- ✅ **ACID Compliance** - PostgreSQL transactional guarantees
- ✅ **Auditability** - Every change logged for compliance
- ✅ **Performance** - Strategic indexing for common query patterns
- ✅ **Scalability** - Denormalization for read optimization

---

## Core Entities

### 1. Escalations Table

**Purpose:** Primary transactional entity storing current escalation state

**Schema:**

```sql
CREATE TABLE escalations (
    -- Identifiers
    escalation_id UUID PRIMARY KEY,
    claim_id UUID NOT NULL,
    user_id UUID NOT NULL,
    conversation_id UUID NOT NULL,
    
    -- Trigger Info
    trigger_type ENUM (explicit_request|sentiment_detected|system_failure|fraud_indicator),
    trigger_confidence DECIMAL(3,2),
    trigger_details JSONB,
    
    -- Timeline
    escalation_time TIMESTAMP,
    routed_time TIMESTAMP,
    assignment_time TIMESTAMP,
    acknowledged_time TIMESTAMP,
    completed_time TIMESTAMP,
    
    -- Assignment
    assigned_queue VARCHAR(255),
    assigned_adjuster_id UUID,
    assigned_adjuster_name VARCHAR(255),
    assignment_reason TEXT,
    
    -- Status
    status ENUM (initiated|routed|assigned|acknowledged|completed|failed|cancelled),
    priority ENUM (urgent|high|normal|low),
    
    -- SLA
    sla_deadline TIMESTAMP,
    sla_breach_time TIMESTAMP,
    sla_met BOOLEAN,
    
    -- Context
    escalation_reason TEXT,
    customer_sentiment ENUM (positive|neutral|negative|frustrated),
    message_count_at_escalation INTEGER,
    
    -- Audit
    created_at TIMESTAMP,
    updated_at TIMESTAMP,
    created_by VARCHAR(255),
    updated_by VARCHAR(255),
    version INTEGER
);
```

**Columns:**

| Column | Type | Purpose | Notes |
|--------|------|---------|-------|
| `escalation_id` | UUID | Primary key | Unique ID for escalation |
| `claim_id` | UUID | Foreign key | Links to claims domain |
| `user_id` | UUID | Policyholder ID | Reference to user |
| `conversation_id` | UUID | Conversation reference | Links to conversation_events |
| `trigger_type` | ENUM | Escalation trigger | What caused escalation |
| `trigger_confidence` | DECIMAL(3,2) | Confidence score | 0.00-1.00 |
| `trigger_details` | JSONB | Flexible trigger data | Support ML model results |
| `escalation_time` | TIMESTAMP | When escalation triggered | Immutable |
| `routed_time` | TIMESTAMP | When routed to queue | First routing |
| `assignment_time` | TIMESTAMP | When assigned to adjuster | Assignment point |
| `acknowledged_time` | TIMESTAMP | When human acknowledged | SLA checkpoint |
| `completed_time` | TIMESTAMP | When escalation resolved | End point |
| `assigned_queue` | VARCHAR | Queue ID | E.g., "complex-auto-claims" |
| `assigned_adjuster_id` | UUID | Adjuster ID | Who handles escalation |
| `assigned_adjuster_name` | VARCHAR | Adjuster name | Denormalized for readability |
| `assignment_reason` | TEXT | Why assigned to this adjuster | Context for future analysis |
| `status` | ENUM | Current state | Single state at any time |
| `priority` | ENUM | Urgency level | urgent \| high \| normal \| low |
| `sla_deadline` | TIMESTAMP | SLA response deadline | Calculated from priority |
| `sla_breach_time` | TIMESTAMP | When SLA breached | Populated if breached |
| `sla_met` | BOOLEAN | Was SLA met? | nullable = in progress |
| `customer_sentiment` | ENUM | Sentiment at escalation | For context |
| `created_at` | TIMESTAMP | Record creation | Immutable |
| `updated_at` | TIMESTAMP | Last update | Auto-updated on writes |
| `version` | INTEGER | Optimistic lock | Prevents race conditions |

**Key Validations:**

```sql
-- Timeline must be monotonic
routed_time >= escalation_time
assignment_time >= routed_time
acknowledged_time >= assignment_time
completed_time >= acknowledged_time

-- Trigger confidence valid range
0 <= trigger_confidence <= 1.0

-- Status transitions valid only in specific order
initiated → routed → assigned → acknowledged → completed
                                    ↓
                                  failed
                                    ↓
                                cancelled
```

---

### 2. EscalationEvents Table

**Purpose:** Immutable audit trail - complete history of all escalation state transitions

**Schema:**

```sql
CREATE TABLE escalation_events (
    event_id UUID PRIMARY KEY,
    escalation_id UUID NOT NULL,
    event_type ENUM (escalation_initiated|escalation_routed|...|escalation_reassigned),
    event_timestamp TIMESTAMP NOT NULL,
    actor_type ENUM (chatbot|system|adjuster|supervisor|admin),
    actor_id VARCHAR(255),
    previous_status ENUM,
    new_status ENUM,
    status_reason TEXT,
    event_data JSONB,
    content_hash VARCHAR(64),
    is_verified BOOLEAN,
    created_at TIMESTAMP,
    recorded_at TIMESTAMP,
    created_by VARCHAR(255)
);
```

**Key Features:**

- **Immutable:** No updates/deletes allowed (database constraint)
- **Append-Only:** Only inserts permitted
- **Integrity Verification:** SHA-256 hash ensures tampering detection
- **Event Sourcing:** Replaying events reconstructs any point-in-time state
- **Compliance:** Complete audit trail for regulatory requirements

**Example Events:**

```json
[
  {
    "event_id": "880e8400-e29b-41d4-a716-446655440005",
    "escalation_id": "880e8400-e29b-41d4-a716-446655440003",
    "event_type": "escalation_initiated",
    "event_timestamp": "2026-02-23T14:25:00Z",
    "actor_type": "system",
    "actor_id": "sentiment-analyzer-v2",
    "new_status": "initiated",
    "event_data": {
      "trigger_type": "sentiment_detected",
      "trigger_confidence": 0.87,
      "sentiment": "frustrated"
    }
  },
  {
    "event_type": "escalation_routed",
    "event_timestamp": "2026-02-23T14:26:00Z",
    "previous_status": "initiated",
    "new_status": "routed",
    "event_data": {
      "assigned_queue": "complex-auto-claims",
      "queue_wait_minutes": 3
    }
  },
  {
    "event_type": "escalation_assigned",
    "event_timestamp": "2026-02-23T14:27:00Z",
    "previous_status": "routed",
    "new_status": "assigned",
    "actor_id": "adjuster-unit-2-james-smith",
    "event_data": {
      "adjuster_name": "James Smith",
      "specialization": "auto-collision-complex"
    }
  }
]
```

---

### 3. TriggerEvaluations Table

**Purpose:** Track trigger detection results and machine learning model scores

**Schema:**

```sql
CREATE TABLE escalation_trigger_evaluations (
    evaluation_id UUID PRIMARY KEY,
    escalation_id UUID NOT NULL,
    conversation_id UUID NOT NULL,
    
    -- Explicit Request Detection
    explicit_request_detected BOOLEAN,
    explicit_request_confidence DECIMAL(3,2),
    explicit_request_keywords TEXT[],
    
    -- Sentiment Analysis
    sentiment_analysis_result ENUM (positive|neutral|negative|frustrated),
    sentiment_confidence DECIMAL(3,2),
    sentiment_trend ENUM (improving|stable|declining),
    
    -- System Failure Detection
    system_failure_detected BOOLEAN,
    system_failure_reason TEXT,
    failed_intent_count INTEGER,
    timeout_count INTEGER,
    
    -- Fraud Detection
    fraud_indicator_detected BOOLEAN,
    fraud_confidence DECIMAL(3,2),
    fraud_indicators TEXT[],
    
    -- Unresolved Pattern
    unresolved_pattern_detected BOOLEAN,
    pattern_description TEXT,
    
    -- Summary
    primary_trigger ENUM,
    secondary_triggers TEXT[],
    overall_escalation_score DECIMAL(3,2),
    
    -- Metadata
    evaluated_at TIMESTAMP,
    evaluated_by_service VARCHAR(100),
    model_version VARCHAR(50),
    execution_time_ms INTEGER,
    cache_hit BOOLEAN
);
```

**Use Cases:**

- **ML Model Analytics:** Track which triggers most frequently lead to successful resolutions
- **Feature Importance Analysis:** Understand which factors influence escalation decisions
- **Debug Trail:** Understand why specific escalation triggered
- **Performance Optimization:** Identify slow model services

---

### 4. AdjusterQueueAssignments Table

**Purpose:** Track adjuster availability and specialization for intelligent routing

**Schema:**

```sql
CREATE TABLE adjuster_queue_assignments (
    assignment_id UUID PRIMARY KEY,
    adjuster_id UUID NOT NULL,
    adjuster_name VARCHAR(255),
    queue_id VARCHAR(255),
    specialization VARCHAR(100),
    
    -- Status
    is_active BOOLEAN,
    is_available BOOLEAN,
    
    -- Workload
    current_case_count INTEGER,
    max_concurrent_cases INTEGER,
    average_case_duration_minutes INTEGER,
    
    -- Metrics
    years_of_experience INTEGER,
    success_rate DECIMAL(3,2),
    average_resolution_time_minutes INTEGER,
    
    -- Temporal
    assigned_at TIMESTAMP,
    last_case_received_at TIMESTAMP,
    became_unavailable_at TIMESTAMP,
    
    -- Audit
    created_at TIMESTAMP,
    updated_at TIMESTAMP
);
```

**Key Metrics:**

| Metric | Formula | Purpose |
|--------|---------|---------|
| `capacity_percentage` | (current_case_count / max_concurrent_cases) * 100 | Workload visibility |
| `has_capacity` | current_case_count < max_concurrent_cases | Can accept new cases |
| `estimated_available_time` | now + (current_case_count * avg_duration) | ETA for availability |

---

### 5. EscalationAuditLog Table

**Purpose:** Immutable compliance audit trail for regulatory requirements (SOX, GDPR, HIPAA)

**Schema:**

```sql
CREATE TABLE escalation_audit_log (
    audit_id UUID PRIMARY KEY,
    escalation_id UUID NOT NULL,
    entity_type VARCHAR(50),
    
    -- Action
    action ENUM (CREATE|UPDATE|DELETE|ASSIGN|REASSIGN|ACKNOWLEDGE|COMPLETE|CANCEL|VIEW),
    
    -- Who & When
    actor_id VARCHAR(255),
    actor_role VARCHAR(50),
    action_timestamp TIMESTAMP,
    ip_address INET,
    
    -- What Changed
    change_description TEXT,
    old_values JSONB,
    new_values JSONB,
    
    -- Why
    reason_code VARCHAR(50),
    reason_text TEXT,
    
    -- Context
    request_id UUID,
    correlation_id UUID,
    
    -- Immutable
    created_at TIMESTAMP
);
```

**Immutability Enforced:**

```sql
-- Trigger prevents ANY modifications
CREATE TRIGGER audit_log_immutable
BEFORE UPDATE OR DELETE ON escalation_audit_log
FOR EACH ROW
EXECUTE FUNCTION prevent_audit_updates();
```

**Compliance Example:**

```json
{
  "audit_id": "aa0e8400-e29b-41d4-a716-446655440005",
  "escalation_id": "880e8400-e29b-41d4-a716-446655440003",
  "action": "ASSIGN",
  "actor_id": "supervisor-mary-johnson",
  "actor_role": "supervisor",
  "action_timestamp": "2026-02-23T14:27:00Z",
  "ip_address": "192.0.2.42",
  "change_description": "Assigned to adjuster James Smith in complex-auto-claims queue",
  "old_values": {
    "status": "routed",
    "assigned_adjuster_id": null
  },
  "new_values": {
    "status": "assigned",
    "assigned_adjuster_id": "abc123-def456"
  },
  "reason_code": "SKILL_MATCHING",
  "reason_text": "Assigned to adjuster with 8 years experience in complex collisions",
  "request_id": "req-9999-9999-9999",
  "correlation_id": "corr-8888-8888-8888"
}
```

---

## Entity Relationships

```
Escalations (1) ──┬──→ (N) EscalationEvents
                  ├──→ (N) TriggerEvaluations
                  └──→ (N) EscalationAuditLog

AdjusterQueueAssignments ──→ (assigned adjuster in escalations)

escalations.conversation_id ──→ conversation_events.conversation_id
escalations.claim_id ──→ claims.claim_id
```

**Entity Diagram:**

```
┌─────────────────────────┐
│   ESCALATIONS           │  Mutable transactional state
│ PK: escalation_id       │
│ FK: claim_id → claims   │
└────────────┬────────────┘
             │
        ┌────┴─────┬────────────┬───────────────┐
        │           │            │               │
        V           V            V               V
   EVENTS        TRIGGERS    AUDIT_LOG   ADJUSTER_QUEUES
(Immutable)    (Analytics)  (Compliance) (Reference)
```

---

## Constraints & Validations

### 1. Status Transition Constraints

**Valid State Machine:**

```
INITIATED
    ↓
  ROUTED ────→ FAILED
    ↓           ↑
 ASSIGNED ──────┘
    ↓
ACKNOWLEDGED ────→ FAILED
    ↓              ↑
 COMPLETED ───────→┘
    ↓
  (termina state)

CANCELLED (any → cancelled)
```

**Enforced via:**

```sql
-- Database trigger validates transitions
CREATE TRIGGER validate_escalation_status_transition
BEFORE UPDATE ON escalations
FOR EACH ROW
WHEN (OLD.status <> NEW.status)
EXECUTE FUNCTION validate_escalation_status_transition();
```

### 2. Timeline Constraints

**Immutable Progression:**

```
create_at ≤ start_at ≤ escalation_time ≤ routed_time ≤ 
assignment_time ≤ acknowledged_time ≤ completed_time
```

**Enforced via CHECK constraint:**

```sql
CHECK (
    (routed_time IS NULL OR routed_time >= escalation_time) AND
    (assignment_time IS NULL OR assignment_time >= routed_time) AND
    (acknowledged_time IS NULL OR acknowledged_time >= assignment_time) AND
    (completed_time IS NULL OR completed_time >= acknowledged_time)
)
```

### 3. Adjuster Capacity Constraints

**No Overbooking:**

```sql
CHECK (
    current_case_count >= 0 AND
    current_case_count <= max_concurrent_cases AND
    max_concurrent_cases > 0
)
```

### 4. Trigger Confidence Range

```sql
CHECK (trigger_confidence >= 0 AND trigger_confidence <= 1.0)
```

---

## Indexes & Performance

### Index Strategy

**High-Cardinality Indexes (lookup by ID):**

```sql
-- Escalations lookups
INDEX idx_escalations_claim_id (claim_id)
INDEX idx_escalations_user_id (user_id)
INDEX idx_escalations_conversation_id (conversation_id)
INDEX idx_escalations_assigned_adjuster (assigned_adjuster_id)
```

**Low-Cardinality Composite Indexes (status/queue queries):**

```sql
-- Status is low-cardinality (7 values) - good for filtering
INDEX idx_escalations_priority_status (priority, status)
INDEX idx_escalations_sla_deadline (sla_deadline) WHERE sla_met IS NULL
```

**Temporal Indexes (time-based queries):**

```sql
-- DESC order for "recent escalations" queries
INDEX idx_escalations_escalation_time_desc (escalation_time DESC)
INDEX idx_escalation_events_created_at (created_at DESC)
```

**Event Sourcing Indexes:**

```sql
-- Fast event lookup and type-based queries
INDEX idx_escalation_events_escalation_id (escalation_id)
INDEX idx_escalation_events_event_type (event_type)
```

**JSONB Indexes (flexible data queries):**

```sql
-- GIN index for JSONB queries
INDEX idx_escalations_trigger_details_gin USING GIN(trigger_details)
INDEX idx_escalation_events_data_gin USING GIN(event_data)
```

### Expected Query Performance

| Query | Index | Expected Time |
|-------|-------|---|
| Find by escalation_id | PK | <1ms |
| Find by claim_id | idx_escalations_claim_id | <5ms |
| List active by priority | idx_escalations_priority_status | <10ms |
| List SLA at-risk | idx_escalations_sla_deadline | <15ms |
| Get escalation history | idx_escalation_events_escalation_id | <10ms |
| Search by trigger type | idx_trigger_evals_primary_trigger | <20ms |
| List available adjusters | idx_queue_assignments_availability | <5ms |

---

## Data Flows

### Flow 1: Escalation Creation

```
STEP 1: Detect Trigger (Chatbot)
┌──────────────────────────────────┐
│ conversationState analysis       │
│ - sentiment: frustrated          │
│ - explicit_request: true         │
│ - failed_intents: 2              │
└──────────┬───────────────────────┘
           │
           ▼
STEP 2: Call Escalation API (EscalationService)
┌───────────────────────────────┐
│ POST /escalations/evaluate    │
│ {conversationState, claim...} │
└──────────┬────────────────────┘
           │
           ▼
STEP 3: Create Escalation Record
┌──────────────────────────────────────────────┐
│ INSERT INTO escalations                      │
│ - escalation_id: UUID                        │
│ - status: 'initiated'                        │
│ - trigger_type: 'sentiment_detected'         │
│ - trigger_confidence: 0.87                   │
│ - escalation_time: NOW()                     │
└──────────┬───────────────────────────────────┘
           │
           ▼
STEP 4: Log Event (becomes immutable audit trail)
┌──────────────────────────────────────────────┐
│ INSERT INTO escalation_events                │
│ - event_type: 'escalation_initiated'         │
│ - previous_status: null                      │
│ - new_status: 'initiated'                    │
│ - content_hash: SHA256(...)                  │
└──────────┬───────────────────────────────────┘
           │
           ▼
STEP 5: Log Audit (compliance)
┌──────────────────────────────────────────────┐
│ INSERT INTO escalation_audit_log             │
│ - action: 'CREATE'                           │
│ - actor_id: 'sentiment-service'              │
│ - new_values: {status:'initiated',...}       │
└──────────────────────────────────────────────┘
```

### Flow 2: Escalation Routing & Assignment

```
STEP 1: Find Best Queue
┌──────────────────────────────────┐
│ SELECT FROM adjuster_queues      │
│ WHERE specialization matches     │
│ AND is_available = true          │
│ ORDER BY current_case_count      │
└──────────┬───────────────────────┘
           │
           ▼
STEP 2: Route Escalation
┌──────────────────────────────────┐
│ UPDATE escalations               │
│ SET status='routed',             │
│     assigned_queue=found_queue   │
│     routed_time=NOW()            │
│ WHERE escalation_id=X            │
└──────────┬───────────────────────┘
           │
           ▼
STEP 3: Publish Event
┌──────────────────────────────────┐
│ INSERT escalation_events         │
│ event_type='escalation_routed'   │
│ Kafka topic: escalation.routed   │
└──────────┬───────────────────────┘
           │
           ▼
STEP 4: Find Best Adjuster in Queue
┌──────────────────────────────────┐
│ SELECT from adjuster_queues      │
│ WHERE queue_id matches           │
│ AND is_available=true            │
│ ORDER BY success_rate DESC       │
│ LIMIT 1                          │
└──────────┬───────────────────────┘
           │
           ▼
STEP 5: Assign Escalation
┌──────────────────────────────────┐
│ UPDATE escalations               │
│ SET status='assigned',           │
│     assigned_adjuster_id=adjuster│
│     assignment_time=NOW()        │
│ WHERE escalation_id=X            │
│                                  │
│ Increment adjuster case count    │
└──────────┬───────────────────────┘
           │
           ▼
STEP 6: Notify & Create Events
┌──────────────────────────────────┐
│ INSERT escalation_events         │
│ event_type='escalation_assigned' │
│ Kafka: escalation.assigned       │
│ Email: adjuster notification     │
└──────────────────────────────────┘
```

---

## Immutability Guarantees

### EscalationEvents Table

**Why Immutable?**
- Audit trail must never be altered
- Regulatory compliance (SOX, HIPAA)
- Enables complete event replay
- Detects tampering via hash verification

**Enforcement Mechanism:**

```sql
-- 1. Created Trigger (prevents modifications)
CREATE TRIGGER escalation_events_immutable
BEFORE UPDATE OR DELETE ON escalation_events
FOR EACH ROW EXECUTE FUNCTION prevent_audit_updates();

-- 2. Function raises exception
CREATE OR REPLACE FUNCTION prevent_audit_updates()
RETURNS TRIGGER AS $$
BEGIN
    RAISE EXCEPTION 'Event records cannot be modified';
END;
$$ LANGUAGE plpgsql;

-- 3. Integrity verification
CREATE OR REPLACE FUNCTION verify_event_hash(
    p_event_id UUID,
    p_expected_hash VARCHAR
)
RETURNS BOOLEAN AS $$
BEGIN
    SELECT is_verified INTO ...
    WHERE event_id = p_event_id
    AND content_hash = p_expected_hash;
END;
$$ LANGUAGE plpgsql;
```

**Tamper Detection:**

```sql
-- Verify event hasn't been altered
SELECT * FROM escalation_events
WHERE eventId = 'X'
AND verifyIntegrity(contentHash) = FALSE;
-- Returns rows if hash doesn't match
```

### EscalationAuditLog Table

**Immutable by Design:**

```sql
-- Trigger to prevent ANY modifications
CREATE TRIGGER audit_log_immutable
BEFORE UPDATE OR DELETE ON escalation_audit_log
FOR EACH ROW
EXECUTE FUNCTION prevent_audit_updates();

-- Only INSERTs allowed
```

---

## Migration Guide

### Phase: Pre-Production

#### Step 1: Create Schema

```bash
psql -U postgres -d claims_db -f escalation-service-schema.sql
```

#### Step 2: Seed Reference Data

```sql
INSERT INTO adjuster_queue_assignments (...)
VALUES
    ('adjuster-1', 'James Smith', 'complex-auto', ...),
    ('adjuster-2', 'Maria Garcia', 'standard-auto', ...),
    ...
```

#### Step 3: Verify Constraints

```bash
-- Check all triggers are in place
SELECT trigger_name FROM information_schema.triggers
WHERE table_schema = 'claims_escalation'
AND table_name IN ('escalations', 'escalation_events', ...);

-- Check all indexes created
SELECT indexname FROM pg_indexes
WHERE schemaname = 'claims_escalation';
```

### Phase: Production Deployment

#### Rolling Schema Updates

```sql
-- No downtime approach: Deploy in stages
-- 1. Add new columns as nullable first
ALTER TABLE escalations ADD COLUMN new_field INT;

-- 2. Backfill data
UPDATE escalations SET new_field = ...;

-- 3. Add constraints once backfilled
ALTER TABLE escalations 
ALTER COLUMN new_field SET NOT NULL;

-- 4. Drop old columns after dual-write period
--    (after new code verified for 1-2 weeks)
ALTER TABLE escalations DROP COLUMN old_field;
```

---

## Query Patterns

### Pattern 1: Find Active Escalations

```sql
SELECT *
FROM escalations
WHERE status IN ('routed', 'assigned', 'acknowledged')
AND sla_met IS NULL
ORDER BY priority DESC, escalation_time ASC;
```

**Uses Index:** `idx_escalations_priority_status`

**Expected Performance:** <10ms

### Pattern 2: Get SLA At-Risk Cases

```sql
SELECT *
FROM escalations
WHERE status IN ('routed', 'assigned')
AND sla_deadline < CURRENT_TIMESTAMP + INTERVAL '5 minutes'
AND sla_met IS NULL;
```

**Uses Index:** `idx_escalations_sla_deadline`

**Expected Performance:** <15ms

### Pattern 3: Find Adjuster Availability

```sql
SELECT *
FROM adjuster_queue_assignments
WHERE queue_id = 'complex-auto-claims'
AND is_active = TRUE
AND is_available = TRUE
AND current_case_count < max_concurrent_cases
ORDER BY success_rate DESC, current_case_count ASC;
```

**Uses Index:** `idx_queue_assignments_availability`

**Expected Performance:** <5ms

### Pattern 4: Get Escalation History (Event Sourcing)

```sql
SELECT *
FROM escalation_events
WHERE escalation_id = $1
ORDER BY event_timestamp ASC;

-- Replay events to reconstruct state at any point in time
```

**Uses Index:** `idx_escalation_events_escalation_id`

**Expected Performance:** <10ms

### Pattern 5: Trigger Analysis

```sql
SELECT
    primary_trigger,
    COUNT(*) as count,
    AVG(overall_escalation_score) as avg_score,
    COUNT(CASE WHEN e.status = 'completed' THEN 1 END) as successful
FROM escalation_trigger_evaluations te
JOIN escalations e ON te.escalation_id = e.escalation_id
WHERE te.evaluated_at > CURRENT_TIMESTAMP - INTERVAL '7 days'
GROUP BY primary_trigger
ORDER BY count DESC;
```

**Uses Index:** `idx_trigger_evals_primary_trigger`

**Expected Performance:** <50ms

### Pattern 6: Compliance Audit Trail

```sql
SELECT *
FROM escalation_audit_log
WHERE escalation_id = $1
AND action_timestamp > CURRENT_TIMESTAMP - INTERVAL '1 year'
ORDER BY action_timestamp DESC;

-- For SOX/HIPAA audit requirements
```

**Uses Index:** `idx_audit_log_escalation_id`

**Expected Performance:** <20ms

---

## Performance Tuning

### Query Optimization Tips

1. **Use Prepared Statements**
   - Prevents SQL injection
   - Enables query plan caching
   - Improves performance

2. **Connection Pooling**
   - Use pgBouncer (recommended: 1 pool per 10 connections)
   - Reduces connection overhead

3. **Monitoring**
   - Enable `pg_stat_statements`
   - Monitor slow queries (>100ms)
   - Analyze query plans with EXPLAIN

4. **Materialized Views**
   - Precomputed `escalation_queue_status`
   - Precomputed `escalation_performance_metrics`
   - Refresh hourly via cron job

### Maintenance

```sql
-- Weekly: Analyze statistics
ANALYZE escalations;
ANALYZE escalation_events;

-- Monthly: Reindex if bloat > 20%
REINDEX INDEX idx_escalations_claim_id;

-- Quarterly: Vacuum full
VACUUM FULL escalations;
```

---

## Appendix A: SQL Setup Scripts

### Create All Tables

```bash
cd /path/to/database/schema
psql -U claims_user -d claims_db -f escalation-service-schema.sql
```

### Verify Setup

```bash
# Check schema exists
psql -U claims_user -d claims_db \
  -c "SELECT * FROM information_schema.schemata WHERE schema_name = 'claims_escalation';"

# List all tables
psql -U claims_user -d claims_db \
  -c "\dt claims_escalation.*"

# List all indexes
psql -U claims_user -d claims_db \
  -c "SELECT indexname FROM pg_indexes WHERE schemaname = 'claims_escalation';"
```

---

## Appendix B: TypeORM Setup

### Package Installation

```bash
npm install typeorm pg class-validator class-transformer uuid
```

### DataSource Configuration

```typescript
import { DataSource } from 'typeorm';

export const AppDataSource = new DataSource({
  type: 'postgres',
  host: process.env.DB_HOST || 'localhost',
  port: parseInt(process.env.DB_PORT || '5432'),
  username: process.env.DB_USER || 'claims_user',
  password: process.env.DB_PASSWORD,
  database: process.env.DB_NAME || 'claims_db',
  schema: 'claims_escalation',
  entities: ['src/database/models/**/*.ts'],
  migrations: ['src/database/migrations/**/*.ts'],
  synchronize: false, // Always use explicit migrations
  logging: ['error', 'warn'],
});

// Initialize
await AppDataSource.initialize();
```

---

## Appendix C: Related Documentation

- [EscalationService API Specification](../specs/openapi/escalation-service-api.yaml)
- [System Architecture & PromptOps](../System_Architecture_and_PromptOps.md)
- [Master Prompt V2.0](../master-prompt-v2.yaml)
- [GitHub Governance & Branching](../GitHub_Governance_Branching_Strategy.md)
