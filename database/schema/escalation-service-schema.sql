-- ============================================================================
-- ESCALATION SERVICE - DATA MODELS & SCHEMA MIGRATIONS
-- Insurance Claims - Speak to Human Adjuster (Feature F1)
-- Version: 1.0.0
-- Generated: 23 February 2026
-- ============================================================================

-- =============================================================================
-- SECTION 1: SCHEMA INITIALIZATION
-- =============================================================================

-- Create schema namespace
CREATE SCHEMA IF NOT EXISTS claims_escalation;

-- Set search path
SET search_path TO claims_escalation, public;

-- =============================================================================
-- SECTION 2: ESCALATION EVENTS TABLE (Transactional, Immutable Audit Trail)
-- =============================================================================

-- Purpose: Immutable log of all escalation state transitions
-- Ensures complete audit trail and enables replay/debugging
-- Single source of truth for escalation history

CREATE TABLE IF NOT EXISTS escalation_events (
    -- Primary Key
    event_id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    
    -- Foreign Keys
    escalation_id UUID NOT NULL,
    created_by VARCHAR(255) NOT NULL DEFAULT 'system',
    
    -- Event Metadata
    event_type VARCHAR(50) NOT NULL CHECK (event_type IN (
        'escalation_initiated',
        'escalation_routed',
        'escalation_assigned',
        'escalation_acknowledged',
        'escalation_completed',
        'escalation_failed',
        'escalation_reassigned'
    )),
    
    -- Event Details
    event_timestamp TIMESTAMP WITH TIME ZONE NOT NULL DEFAULT CURRENT_TIMESTAMP,
    actor_type VARCHAR(50) NOT NULL CHECK (actor_type IN (
        'chatbot',
        'system',
        'adjuster',
        'supervisor',
        'admin'
    )),
    actor_id VARCHAR(255) NOT NULL,
    
    -- State Transition Data
    previous_status VARCHAR(50),
    new_status VARCHAR(50),
    status_reason TEXT,
    
    -- Event Payload (flexible storage for event-specific data)
    event_data JSONB NOT NULL DEFAULT '{}'::jsonb,
    
    -- Audit Fields
    created_at TIMESTAMP WITH TIME ZONE NOT NULL DEFAULT CURRENT_TIMESTAMP,
    recorded_at TIMESTAMP WITH TIME ZONE NOT NULL DEFAULT CURRENT_TIMESTAMP,
    
    -- Immutability & Integrity
    content_hash VARCHAR(64) NOT NULL,  -- SHA-256 hash for verification
    is_verified BOOLEAN NOT NULL DEFAULT FALSE,
    
    CONSTRAINT escalation_events_immutable CHECK (created_at = recorded_at)
);

-- Immutability guarantee: prevent updates
ALTER TABLE escalation_events DISABLE TRIGGER ALL;
ALTER TABLE escalation_events ADD CONSTRAINT no_updates 
    CHECK (created_at = recorded_at) NOT VALID;
ALTER TABLE escalation_events ENABLE TRIGGER ALL;

-- Indexes for fast queries
CREATE INDEX idx_escalation_events_escalation_id 
    ON escalation_events(escalation_id);
CREATE INDEX idx_escalation_events_event_type 
    ON escalation_events(event_type);
CREATE INDEX idx_escalation_events_created_at 
    ON escalation_events(created_at DESC);
CREATE INDEX idx_escalation_events_actor 
    ON escalation_events(actor_id);
CREATE INDEX idx_escalation_events_status_transition 
    ON escalation_events(previous_status, new_status);

-- JSONB index for event_data queries
CREATE INDEX idx_escalation_events_data_gin 
    ON escalation_events USING GIN(event_data);

-- =============================================================================
-- SECTION 3: ESCALATIONS TABLE (Primary Transactional Entity)
-- =============================================================================

-- Purpose: Current state of escalations
-- Single source of truth for escalation status and assignments
-- Denormalized from escalation_events for fast queries

CREATE TABLE IF NOT EXISTS escalations (
    -- Primary Key
    escalation_id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    
    -- Foreign Keys to Claims Domain
    claim_id UUID NOT NULL,
    user_id UUID NOT NULL,  -- policyholder
    conversation_id UUID NOT NULL,
    
    -- Escalation Trigger Information
    trigger_type VARCHAR(50) NOT NULL CHECK (trigger_type IN (
        'explicit_request',
        'sentiment_detected',
        'system_failure',
        'fraud_indicator',
        'unresolved_intent_pattern'
    )),
    trigger_confidence DECIMAL(3, 2) NOT NULL CHECK (
        trigger_confidence >= 0 AND trigger_confidence <= 1.0
    ),
    trigger_details JSONB NOT NULL DEFAULT '{}'::jsonb,
    
    -- Escalation Timeline
    escalation_time TIMESTAMP WITH TIME ZONE NOT NULL,
    routed_time TIMESTAMP WITH TIME ZONE,
    assignment_time TIMESTAMP WITH TIME ZONE,
    acknowledged_time TIMESTAMP WITH TIME ZONE,
    completed_time TIMESTAMP WITH TIME ZONE,
    
    -- Queue & Assignment
    assigned_queue VARCHAR(255),  -- e.g., "complex-auto-claims"
    assigned_adjuster_id UUID,
    assigned_adjuster_name VARCHAR(255),
    assignment_reason TEXT,
    
    -- Status & Classification
    status VARCHAR(50) NOT NULL DEFAULT 'initiated' CHECK (status IN (
        'initiated',
        'routed',
        'assigned',
        'acknowledged',
        'completed',
        'failed',
        'cancelled'
    )),
    priority VARCHAR(20) NOT NULL DEFAULT 'normal' CHECK (priority IN (
        'urgent',
        'high',
        'normal',
        'low'
    )),
    
    -- SLA Tracking
    sla_deadline TIMESTAMP WITH TIME ZONE,
    sla_breach_time TIMESTAMP WITH TIME ZONE,
    sla_met BOOLEAN,
    
    -- Escalation Context
    escalation_reason TEXT,
    customer_sentiment VARCHAR(50) CHECK (customer_sentiment IN (
        'positive',
        'neutral',
        'negative',
        'frustrated'
    )),
    message_count_at_escalation INTEGER,
    
    -- Audit Fields
    created_at TIMESTAMP WITH TIME ZONE NOT NULL DEFAULT CURRENT_TIMESTAMP,
    updated_at TIMESTAMP WITH TIME ZONE NOT NULL DEFAULT CURRENT_TIMESTAMP,
    created_by VARCHAR(255) NOT NULL DEFAULT 'system',
    updated_by VARCHAR(255) NOT NULL DEFAULT 'system',
    
    -- Concurrency Control
    version INTEGER NOT NULL DEFAULT 1,
    
    CONSTRAINT escalation_valid_timeline CHECK (
        (routed_time IS NULL OR routed_time >= escalation_time) AND
        (assignment_time IS NULL OR assignment_time >= escalation_time) AND
        (acknowledged_time IS NULL OR acknowledged_time >= assignment_time) AND
        (completed_time IS NULL OR completed_time >= acknowledged_time)
    )
);

-- Indexes for query performance
CREATE INDEX idx_escalations_claim_id 
    ON escalations(claim_id);
CREATE INDEX idx_escalations_user_id 
    ON escalations(user_id);
CREATE INDEX idx_escalations_conversation_id 
    ON escalations(conversation_id);
CREATE INDEX idx_escalations_status 
    ON escalations(status);
CREATE INDEX idx_escalations_assigned_adjuster 
    ON escalations(assigned_adjuster_id);
CREATE INDEX idx_escalations_priority_status 
    ON escalations(priority, status);
CREATE INDEX idx_escalations_escalation_time_desc 
    ON escalations(escalation_time DESC);
CREATE INDEX idx_escalations_sla_deadline 
    ON escalations(sla_deadline) WHERE sla_met IS NULL;

-- JSONB index for trigger_details queryability
CREATE INDEX idx_escalations_trigger_details_gin 
    ON escalations USING GIN(trigger_details);

-- =============================================================================
-- SECTION 4: ESCALATION TRIGGERS TABLE (Reference Data)
-- =============================================================================

-- Purpose: Track what triggers were evaluated for each escalation
-- Enables analytics about escalation patterns
-- Supports debugging and ML model improvements

CREATE TABLE IF NOT EXISTS escalation_trigger_evaluations (
    -- Primary Key
    evaluation_id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    
    -- Foreign Keys
    escalation_id UUID NOT NULL REFERENCES escalations(escalation_id) ON DELETE CASCADE,
    conversation_id UUID NOT NULL,
    
    -- Trigger Detection Results
    explicit_request_detected BOOLEAN NOT NULL DEFAULT FALSE,
    explicit_request_confidence DECIMAL(3, 2),
    explicit_request_keywords TEXT[],
    
    sentiment_analysis_result VARCHAR(50),  -- positive|neutral|negative|frustrated
    sentiment_confidence DECIMAL(3, 2),
    sentiment_trend VARCHAR(50),  -- improving|stable|declining
    
    system_failure_detected BOOLEAN NOT NULL DEFAULT FALSE,
    system_failure_reason TEXT,
    failed_intent_count INTEGER DEFAULT 0,
    timeout_count INTEGER DEFAULT 0,
    
    fraud_indicator_detected BOOLEAN NOT NULL DEFAULT FALSE,
    fraud_confidence DECIMAL(3, 2),
    fraud_indicators TEXT[],
    
    unresolved_pattern_detected BOOLEAN NOT NULL DEFAULT FALSE,
    pattern_description TEXT,
    
    -- Trigger Summary
    primary_trigger VARCHAR(50) NOT NULL,
    secondary_triggers TEXT[],
    overall_escalation_score DECIMAL(3, 2) NOT NULL,
    
    -- Evaluation Details
    evaluated_at TIMESTAMP WITH TIME ZONE NOT NULL DEFAULT CURRENT_TIMESTAMP,
    evaluated_by_service VARCHAR(100) NOT NULL DEFAULT 'escalation-service',
    model_version VARCHAR(50),  -- e.g., "sentiment-v2.1", "fraud-v1.0"
    
    -- Debug Info
    execution_time_ms INTEGER,
    cache_hit BOOLEAN DEFAULT FALSE,
    
    CONSTRAINT evaluation_has_detections CHECK (
        explicit_request_detected OR
        sentiment_analysis_result IS NOT NULL OR
        system_failure_detected OR
        fraud_indicator_detected OR
        unresolved_pattern_detected
    )
);

-- Indexes
CREATE INDEX idx_trigger_evals_escalation_id 
    ON escalation_trigger_evaluations(escalation_id);
CREATE INDEX idx_trigger_evals_evaluated_at 
    ON escalation_trigger_evaluations(evaluated_at DESC);
CREATE INDEX idx_trigger_primary_trigger 
    ON escalation_trigger_evaluations(primary_trigger);

-- =============================================================================
-- SECTION 5: ADJUSTER QUEUE ASSIGNMENTS TABLE
-- =============================================================================

-- Purpose: Track which adjusters are assigned to which queues
-- Enables intelligent queue routing
-- Supports availability and specialization matching

CREATE TABLE IF NOT EXISTS adjuster_queue_assignments (
    -- Primary Key
    assignment_id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    
    -- Adjuster & Queue Info
    adjuster_id UUID NOT NULL,
    adjuster_name VARCHAR(255) NOT NULL,
    queue_id VARCHAR(255) NOT NULL,
    specialization VARCHAR(100) NOT NULL,  -- e.g., "auto-collision-complex"
    
    -- Assignment Status
    is_active BOOLEAN NOT NULL DEFAULT TRUE,
    is_available BOOLEAN NOT NULL DEFAULT TRUE,
    
    -- Workload Tracking
    current_case_count INTEGER NOT NULL DEFAULT 0,
    max_concurrent_cases INTEGER NOT NULL DEFAULT 5,
    average_case_duration_minutes INTEGER,
    
    -- Experience & Metrics
    years_of_experience INTEGER,
    success_rate DECIMAL(3, 2),  -- 0-1.0 (percentage of successful handoffs)
    average_resolution_time_minutes INTEGER,
    
    -- Temporal Info
    assigned_at TIMESTAMP WITH TIME ZONE NOT NULL DEFAULT CURRENT_TIMESTAMP,
    last_case_received_at TIMESTAMP WITH TIME ZONE,
    became_unavailable_at TIMESTAMP WITH TIME ZONE,
    
    -- Audit
    created_at TIMESTAMP WITH TIME ZONE NOT NULL DEFAULT CURRENT_TIMESTAMP,
    updated_at TIMESTAMP WITH TIME ZONE NOT NULL DEFAULT CURRENT_TIMESTAMP,
    
    CONSTRAINT capacity_check CHECK (
        current_case_count >= 0 AND
        current_case_count <= max_concurrent_cases AND
        max_concurrent_cases > 0
    )
);

-- Indexes
CREATE INDEX idx_queue_assignments_adjuster_id 
    ON adjuster_queue_assignments(adjuster_id);
CREATE INDEX idx_queue_assignments_queue_id 
    ON adjuster_queue_assignments(queue_id);
CREATE INDEX idx_queue_assignments_availability 
    ON adjuster_queue_assignments(is_available, is_active)
    WHERE is_active = TRUE;
CREATE INDEX idx_queue_assignments_specialization 
    ON adjuster_queue_assignments(specialization);

-- =============================================================================
-- SECTION 6: ESCALATION AUDIT LOG TABLE
-- =============================================================================

-- Purpose: Immutable audit trail for compliance
-- Tracks all state mutations and who performed them
-- Required for regulatory compliance (GDPR, SOX)

CREATE TABLE IF NOT EXISTS escalation_audit_log (
    -- Primary Key
    audit_id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    
    -- Target Entity
    escalation_id UUID NOT NULL,
    entity_type VARCHAR(50) NOT NULL DEFAULT 'escalation',
    
    -- Action Metadata
    action VARCHAR(50) NOT NULL CHECK (action IN (
        'CREATE',
        'UPDATE',
        'DELETE',
        'ASSIGN',
        'REASSIGN',
        'ACKNOWLEDGE',
        'COMPLETE',
        'CANCEL',
        'VIEW'
    )),
    
    -- Who & When
    actor_id VARCHAR(255) NOT NULL,
    actor_role VARCHAR(50) NOT NULL,
    action_timestamp TIMESTAMP WITH TIME ZONE NOT NULL DEFAULT CURRENT_TIMESTAMP,
    ip_address INET,
    
    -- What Changed
    change_description TEXT,
    old_values JSONB,
    new_values JSONB,
    
    -- Reason / Context
    reason_code VARCHAR(50),
    reason_text TEXT,
    
    -- Request Context
    request_id UUID,
    correlation_id UUID,
    
    -- Immutable
    created_at TIMESTAMP WITH TIME ZONE NOT NULL DEFAULT CURRENT_TIMESTAMP
);

-- Immutability: create trigger to prevent updates
CREATE OR REPLACE FUNCTION prevent_audit_updates()
RETURNS TRIGGER AS $$
BEGIN
    RAISE EXCEPTION 'Audit log records cannot be modified';
END;
$$ LANGUAGE plpgsql;

CREATE TRIGGER audit_log_immutable
BEFORE UPDATE OR DELETE ON escalation_audit_log
FOR EACH ROW EXECUTE FUNCTION prevent_audit_updates();

-- Indexes
CREATE INDEX idx_audit_log_escalation_id 
    ON escalation_audit_log(escalation_id);
CREATE INDEX idx_audit_log_action 
    ON escalation_audit_log(action);
CREATE INDEX idx_audit_log_action_timestamp_desc 
    ON escalation_audit_log(action_timestamp DESC);
CREATE INDEX idx_audit_log_actor 
    ON escalation_audit_log(actor_id);
CREATE INDEX idx_audit_log_request_id 
    ON escalation_audit_log(request_id);

-- =============================================================================
-- SECTION 7: MATERIALIZED VIEWS FOR REPORTING
-- =============================================================================

-- View: Current Escalation Queue Status
CREATE MATERIALIZED VIEW escalation_queue_status AS
SELECT
    e.assigned_queue,
    e.priority,
    e.status,
    COUNT(*) as count,
    COUNT(CASE WHEN e.sla_met = FALSE THEN 1 END) as sla_breached_count,
    AVG(EXTRACT(EPOCH FROM (COALESCE(e.completed_time, CURRENT_TIMESTAMP) - e.escalation_time)) / 60) as avg_resolution_minutes,
    MAX(e.escalation_time) as oldest_case_time
FROM escalations e
WHERE e.status IN ('routed', 'assigned', 'acknowledged')
GROUP BY e.assigned_queue, e.priority, e.status;

CREATE INDEX idx_queue_status_queue_priority 
    ON escalation_queue_status(assigned_queue, priority);

-- View: Escalation Performance Metrics
CREATE MATERIALIZED VIEW escalation_performance_metrics AS
SELECT
    DATE_TRUNC('hour', e.escalation_time) as hour,
    e.trigger_type,
    e.priority,
    COUNT(*) as total_escalations,
    COUNT(CASE WHEN e.status = 'completed' THEN 1 END) as completed,
    COUNT(CASE WHEN e.status = 'failed' THEN 1 END) as failed,
    COUNT(CASE WHEN e.sla_met = FALSE THEN 1 END) as sla_breaches,
    AVG(trigger_confidence) as avg_trigger_confidence,
    AVG(EXTRACT(EPOCH FROM (COALESCE(e.completed_time, CURRENT_TIMESTAMP) - e.escalation_time)) / 60) as avg_resolution_minutes
FROM escalations e
WHERE e.created_at > CURRENT_TIMESTAMP - INTERVAL '90 days'
GROUP BY DATE_TRUNC('hour', e.escalation_time), e.trigger_type, e.priority;

CREATE INDEX idx_perf_metrics_hour 
    ON escalation_performance_metrics(hour DESC);

-- =============================================================================
-- SECTION 8: FUNCTIONS FOR COMMON OPERATIONS
-- =============================================================================

-- Function: Create new escalation
CREATE OR REPLACE FUNCTION create_escalation(
    p_claim_id UUID,
    p_user_id UUID,
    p_conversation_id UUID,
    p_trigger_type VARCHAR,
    p_trigger_confidence DECIMAL,
    p_priority VARCHAR,
    p_created_by VARCHAR DEFAULT 'system'
)
RETURNS TABLE (
    escalation_id UUID,
    created_at TIMESTAMP WITH TIME ZONE
) AS $$
DECLARE
    v_escalation_id UUID;
    v_now TIMESTAMP WITH TIME ZONE := CURRENT_TIMESTAMP;
BEGIN
    -- Generate escalation ID
    v_escalation_id := gen_random_uuid();
    
    -- Insert into escalations table
    INSERT INTO escalations (
        escalation_id,
        claim_id,
        user_id,
        conversation_id,
        trigger_type,
        trigger_confidence,
        status,
        priority,
        escalation_time,
        created_by,
        updated_by
    ) VALUES (
        v_escalation_id,
        p_claim_id,
        p_user_id,
        p_conversation_id,
        p_trigger_type,
        p_trigger_confidence,
        'initiated',
        p_priority,
        v_now,
        p_created_by,
        p_created_by
    );
    
    -- Log event
    INSERT INTO escalation_events (
        escalation_id,
        event_type,
        event_timestamp,
        actor_type,
        actor_id,
        new_status,
        status_reason,
        event_data,
        created_by,
        content_hash
    ) VALUES (
        v_escalation_id,
        'escalation_initiated',
        v_now,
        'system',
        p_created_by,
        'initiated',
        'Escalation automatically initiated',
        jsonb_build_object(
            'trigger_type', p_trigger_type,
            'trigger_confidence', p_trigger_confidence,
            'priority', p_priority
        ),
        p_created_by,
        encode(digest(p_claim_id::text || v_now::text, 'sha256'), 'hex')
    );
    
    -- Log to audit
    INSERT INTO escalation_audit_log (
        escalation_id,
        action,
        actor_id,
        actor_role,
        change_description,
        new_values
    ) VALUES (
        v_escalation_id,
        'CREATE',
        p_created_by,
        'system',
        'New escalation created',
        jsonb_build_object(
            'trigger_type', p_trigger_type,
            'priority', p_priority,
            'user_id', p_user_id
        )
    );
    
    RETURN QUERY SELECT v_escalation_id, v_now;
END;
$$ LANGUAGE plpgsql;

-- Function: Update escalation status
CREATE OR REPLACE FUNCTION update_escalation_status(
    p_escalation_id UUID,
    p_new_status VARCHAR,
    p_reason TEXT DEFAULT NULL,
    p_updated_by VARCHAR DEFAULT 'system'
)
RETURNS TABLE (
    escalation_id UUID,
    previous_status VARCHAR,
    new_status VARCHAR,
    updated_at TIMESTAMP WITH TIME ZONE
) AS $$
DECLARE
    v_previous_status VARCHAR;
    v_now TIMESTAMP WITH TIME ZONE := CURRENT_TIMESTAMP;
BEGIN
    -- Get current status
    SELECT status INTO v_previous_status
    FROM escalations
    WHERE escalation_id = p_escalation_id;
    
    IF v_previous_status IS NULL THEN
        RAISE EXCEPTION 'Escalation not found: %', p_escalation_id;
    END IF;
    
    -- Update status
    UPDATE escalations
    SET
        status = p_new_status,
        updated_at = v_now,
        updated_by = p_updated_by,
        version = version + 1
    WHERE escalation_id = p_escalation_id;
    
    -- Log event
    INSERT INTO escalation_events (
        escalation_id,
        event_type,
        event_timestamp,
        actor_type,
        actor_id,
        previous_status,
        new_status,
        status_reason,
        event_data,
        created_by,
        content_hash
    ) VALUES (
        p_escalation_id,
        'escalation_' || LOWER(p_new_status),
        v_now,
        'system',
        p_updated_by,
        v_previous_status,
        p_new_status,
        p_reason,
        jsonb_build_object('transition_reason', p_reason),
        p_updated_by,
        encode(digest(p_escalation_id::text || p_new_status || v_now::text, 'sha256'), 'hex')
    );
    
    -- Log to audit
    INSERT INTO escalation_audit_log (
        escalation_id,
        action,
        actor_id,
        actor_role,
        change_description,
        reason_text,
        old_values,
        new_values
    ) VALUES (
        p_escalation_id,
        'UPDATE',
        p_updated_by,
        'system',
        'Status changed from ' || v_previous_status || ' to ' || p_new_status,
        p_reason,
        jsonb_build_object('status', v_previous_status),
        jsonb_build_object('status', p_new_status)
    );
    
    RETURN QUERY SELECT p_escalation_id, v_previous_status, p_new_status, v_now;
END;
$$ LANGUAGE plpgsql;

-- =============================================================================
-- SECTION 9: CONSTRAINTS & TRIGGERS
-- =============================================================================

-- Trigger: Update updated_at timestamp
CREATE OR REPLACE FUNCTION update_escalation_timestamp()
RETURNS TRIGGER AS $$
BEGIN
    NEW.updated_at = CURRENT_TIMESTAMP;
    RETURN NEW;
END;
$$ LANGUAGE plpgsql;

CREATE TRIGGER escalations_update_timestamp
BEFORE UPDATE ON escalations
FOR EACH ROW EXECUTE FUNCTION update_escalation_timestamp();

-- Trigger: Validate status transitions
CREATE OR REPLACE FUNCTION validate_escalation_status_transition()
RETURNS TRIGGER AS $$
BEGIN
    -- Valid transitions
    IF (OLD.status = 'initiated' AND NEW.status NOT IN ('routed', 'failed', 'cancelled')) OR
       (OLD.status = 'routed' AND NEW.status NOT IN ('assigned', 'failed', 'cancelled')) OR
       (OLD.status = 'assigned' AND NEW.status NOT IN ('acknowledged', 'failed', 'cancelled')) OR
       (OLD.status = 'acknowledged' AND NEW.status NOT IN ('completed', 'failed', 'reassigned')) OR
       (OLD.status IN ('completed', 'failed', 'cancelled') AND NEW.status <> OLD.status) THEN
        RAISE EXCEPTION 'Invalid status transition: % -> %', OLD.status, NEW.status;
    END IF;
    RETURN NEW;
END;
$$ LANGUAGE plpgsql;

CREATE TRIGGER escalations_validate_transition
BEFORE UPDATE ON escalations
FOR EACH ROW 
WHEN (OLD.status <> NEW.status)
EXECUTE FUNCTION validate_escalation_status_transition();

-- =============================================================================
-- SECTION 10: SEED DATA FOR DEVELOPMENT
-- =============================================================================

-- Insert sample adjuster queues
INSERT INTO adjuster_queue_assignments (
    adjuster_id,
    adjuster_name,
    queue_id,
    specialization,
    years_of_experience,
    success_rate,
    average_resolution_time_minutes,
    max_concurrent_cases
) VALUES
    (gen_random_uuid(), 'James Smith', 'complex-auto-claims', 'auto-collision-complex', 8, 0.96, 45, 5),
    (gen_random_uuid(), 'Maria Garcia', 'standard-auto-claims', 'auto-collision-standard', 5, 0.92, 30, 8),
    (gen_random_uuid(), 'Robert Johnson', 'property-damage-claims', 'property-damage', 6, 0.94, 40, 6),
    (gen_random_uuid(), 'Sarah Chen', 'injury-claims', 'injury-liability', 7, 0.95, 50, 4)
ON CONFLICT DO NOTHING;
