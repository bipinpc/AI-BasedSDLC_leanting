/**
 * ============================================================================
 * ESCALATION SERVICE - TYPEORM MODELS & ENTITIES
 * Insurance Claims - Speak to Human Adjuster (Feature F1)
 * Version: 1.0.0
 * Framework: TypeORM with PostgreSQL
 * ============================================================================
 */

import {
  Entity,
  Column,
  PrimaryColumn,
  Index,
  CreateDateColumn,
  UpdateDateColumn,
  VersionColumn,
  OneToMany,
  ManyToOne,
  JoinColumn,
  Check,
  Unique,
} from 'typeorm';

// ============================================================================
// ENUMS
// ============================================================================

export enum EscalationStatus {
  INITIATED = 'initiated',
  ROUTED = 'routed',
  ASSIGNED = 'assigned',
  ACKNOWLEDGED = 'acknowledged',
  COMPLETED = 'completed',
  FAILED = 'failed',
  CANCELLED = 'cancelled',
}

export enum EscalationPriority {
  URGENT = 'urgent',
  HIGH = 'high',
  NORMAL = 'normal',
  LOW = 'low',
}

export enum TriggerType {
  EXPLICIT_REQUEST = 'explicit_request',
  SENTIMENT_DETECTED = 'sentiment_detected',
  SYSTEM_FAILURE = 'system_failure',
  FRAUD_INDICATOR = 'fraud_indicator',
  UNRESOLVED_INTENT_PATTERN = 'unresolved_intent_pattern',
}

export enum ActorType {
  CHATBOT = 'chatbot',
  SYSTEM = 'system',
  ADJUSTER = 'adjuster',
  SUPERVISOR = 'supervisor',
  ADMIN = 'admin',
}

export enum EventType {
  ESCALATION_INITIATED = 'escalation_initiated',
  ESCALATION_ROUTED = 'escalation_routed',
  ESCALATION_ASSIGNED = 'escalation_assigned',
  ESCALATION_ACKNOWLEDGED = 'escalation_acknowledged',
  ESCALATION_COMPLETED = 'escalation_completed',
  ESCALATION_FAILED = 'escalation_failed',
  ESCALATION_REASSIGNED = 'escalation_reassigned',
}

export enum SentimentType {
  POSITIVE = 'positive',
  NEUTRAL = 'neutral',
  NEGATIVE = 'negative',
  FRUSTRATED = 'frustrated',
}

export enum AuditAction {
  CREATE = 'CREATE',
  UPDATE = 'UPDATE',
  DELETE = 'DELETE',
  ASSIGN = 'ASSIGN',
  REASSIGN = 'REASSIGN',
  ACKNOWLEDGE = 'ACKNOWLEDGE',
  COMPLETE = 'COMPLETE',
  CANCEL = 'CANCEL',
  VIEW = 'VIEW',
}

// ============================================================================
// ENTITY 1: ESCALATIONS (Primary Transactional Entity)
// ============================================================================

@Entity('escalations', { schema: 'claims_escalation' })
@Index('idx_escalations_claim_id', ['claimId'])
@Index('idx_escalations_user_id', ['userId'])
@Index('idx_escalations_conversation_id', ['conversationId'])
@Index('idx_escalations_status', ['status'])
@Index('idx_escalations_assigned_adjuster', ['assignedAdjusterId'])
@Index('idx_escalations_priority_status', ['priority', 'status'])
@Index('idx_escalations_escalation_time_desc', ['escalationTime'], { sort: 'DESC' })
@Index('idx_escalations_sla_deadline', ['slaDeadline'], {
  where: 'sla_met IS NULL',
})
@Check(
  `routed_time IS NULL OR routed_time >= escalation_time AND
   assignment_time IS NULL OR assignment_time >= escalation_time AND
   acknowledged_time IS NULL OR acknowledged_time >= assignment_time AND
   completed_time IS NULL OR completed_time >= acknowledged_time`
)
export class Escalation {
  /**
   * IDENTIFIERS
   */

  @PrimaryColumn('uuid')
  escalationId: string;

  @Column('uuid')
  claimId: string;

  @Column('uuid')
  userId: string;

  @Column('uuid')
  conversationId: string;

  /**
   * ESCALATION TRIGGER INFORMATION
   */

  @Column('varchar', { length: 50 })
  triggerType: TriggerType;

  @Column('numeric', { precision: 3, scale: 2 })
  triggerConfidence: number; // 0.00 - 1.00

  @Column('jsonb', { nullable: false, default: {} })
  triggerDetails: Record<string, any>;

  /**
   * ESCALATION TIMELINE
   */

  @Column('timestamp with time zone')
  escalationTime: Date;

  @Column('timestamp with time zone', { nullable: true })
  routedTime?: Date;

  @Column('timestamp with time zone', { nullable: true })
  assignmentTime?: Date;

  @Column('timestamp with time zone', { nullable: true })
  acknowledgedTime?: Date;

  @Column('timestamp with time zone', { nullable: true })
  completedTime?: Date;

  /**
   * QUEUE & ASSIGNMENT
   */

  @Column('varchar', { length: 255, nullable: true })
  assignedQueue?: string;

  @Column('uuid', { nullable: true })
  @Index()
  assignedAdjusterId?: string;

  @Column('varchar', { length: 255, nullable: true })
  assignedAdjusterName?: string;

  @Column('text', { nullable: true })
  assignmentReason?: string;

  /**
   * STATUS & CLASSIFICATION
   */

  @Column('varchar', { length: 50, default: EscalationStatus.INITIATED })
  status: EscalationStatus;

  @Column('varchar', { length: 20, default: EscalationPriority.NORMAL })
  priority: EscalationPriority;

  /**
   * SLA TRACKING
   */

  @Column('timestamp with time zone', { nullable: true })
  slaDeadline?: Date;

  @Column('timestamp with time zone', { nullable: true })
  slaBreachTime?: Date;

  @Column('boolean', { nullable: true })
  slaMet?: boolean;

  /**
   * ESCALATION CONTEXT
   */

  @Column('text', { nullable: true })
  escalationReason?: string;

  @Column('varchar', { length: 50, nullable: true })
  customerSentiment?: SentimentType;

  @Column('integer', { nullable: true })
  messageCountAtEscalation?: number;

  /**
   * AUDIT FIELDS
   */

  @CreateDateColumn({ type: 'timestamp with time zone' })
  createdAt: Date;

  @UpdateDateColumn({ type: 'timestamp with time zone' })
  updatedAt: Date;

  @Column('varchar', { length: 255, default: 'system' })
  createdBy: string;

  @Column('varchar', { length: 255, default: 'system' })
  updatedBy: string;

  /**
   * CONCURRENCY CONTROL
   */

  @VersionColumn()
  version: number;

  /**
   * RELATIONS
   */

  @OneToMany(() => EscalationEvent, (event) => event.escalation)
  events?: EscalationEvent[];

  @OneToMany(() => TriggerEvaluation, (eval) => eval.escalation)
  triggerEvaluations?: TriggerEvaluation[];

  @OneToMany(() => EscalationAuditLog, (log) => log.escalation)
  auditLogs?: EscalationAuditLog[];

  /**
   * COMPUTED GETTERS
   */

  get isActive(): boolean {
    return ![
      EscalationStatus.COMPLETED,
      EscalationStatus.FAILED,
      EscalationStatus.CANCELLED,
    ].includes(this.status);
  }

  get resolutionTime(): number | null {
    if (!this.completedTime) return null;
    return (this.completedTime.getTime() - this.escalationTime.getTime()) / 1000 / 60; // minutes
  }

  get isSLAAtRisk(): boolean {
    if (!this.slaDeadline || this.slaMet !== null) return false;
    return new Date() > new Date(this.slaDeadline.getTime() - 5 * 60 * 1000); // 5 min warning
  }
}

// ============================================================================
// ENTITY 2: ESCALATION EVENTS (Immutable Audit Trail)
// ============================================================================

@Entity('escalation_events', { schema: 'claims_escalation' })
@Index('idx_escalation_events_escalation_id', ['escalationId'])
@Index('idx_escalation_events_event_type', ['eventType'])
@Index('idx_escalation_events_created_at', ['createdAt'], { sort: 'DESC' })
@Index('idx_escalation_events_actor', ['actorId'])
@Index('idx_escalation_events_status_transition', ['previousStatus', 'newStatus'])
@Check('created_at = recorded_at')
export class EscalationEvent {
  /**
   * IDENTIFIERS
   */

  @PrimaryColumn('uuid')
  eventId: string;

  @Column('uuid')
  @Index()
  escalationId: string;

  @Column('varchar', { length: 255, default: 'system' })
  createdBy: string;

  /**
   * EVENT METADATA
   */

  @Column('varchar', { length: 50 })
  eventType: EventType;

  @Column('timestamp with time zone', { default: () => 'CURRENT_TIMESTAMP' })
  eventTimestamp: Date;

  @Column('varchar', { length: 50 })
  actorType: ActorType;

  @Column('varchar', { length: 255 })
  actorId: string;

  /**
   * STATE TRANSITION DATA
   */

  @Column('varchar', { length: 50, nullable: true })
  previousStatus?: EscalationStatus;

  @Column('varchar', { length: 50, nullable: true })
  newStatus?: EscalationStatus;

  @Column('text', { nullable: true })
  statusReason?: string;

  /**
   * EVENT PAYLOAD (Flexible storage)
   */

  @Column('jsonb', { default: {} })
  eventData: Record<string, any>;

  /**
   * IMMUTABILITY & INTEGRITY
   */

  @Column('varchar', { length: 64 })
  contentHash: string; // SHA-256

  @Column('boolean', { default: false })
  isVerified: boolean;

  /**
   * AUDIT FIELDS (Immutable)
   */

  @CreateDateColumn({ type: 'timestamp with time zone' })
  createdAt: Date;

  @Column('timestamp with time zone', { default: () => 'CURRENT_TIMESTAMP' })
  recordedAt: Date;

  /**
   * RELATIONS
   */

  @ManyToOne(() => Escalation, (escalation) => escalation.events)
  @JoinColumn({ name: 'escalation_id' })
  escalation?: Escalation;

  /**
   * METHODS
   */

  /**
   * Verify event integrity by recomputing hash
   */
  verifyIntegrity(originalHash: string): boolean {
    const crypto = require('crypto');
    const data = `${this.eventId}:${this.escalationId}:${this.eventType}:${this.eventTimestamp.toISOString()}`;
    const computedHash = crypto.createHash('sha256').update(data).digest('hex');
    return computedHash === originalHash;
  }
}

// ============================================================================
// ENTITY 3: ESCALATION TRIGGER EVALUATIONS
// ============================================================================

@Entity('escalation_trigger_evaluations', { schema: 'claims_escalation' })
@Index('idx_trigger_evals_escalation_id', ['escalationId'])
@Index('idx_trigger_evals_evaluated_at', ['evaluatedAt'], { sort: 'DESC' })
@Index('idx_trigger_primary_trigger', ['primaryTrigger'])
export class TriggerEvaluation {
  /**
   * IDENTIFIERS
   */

  @PrimaryColumn('uuid')
  evaluationId: string;

  @Column('uuid')
  @Index()
  escalationId: string;

  @Column('uuid')
  conversationId: string;

  /**
   * EXPLICIT ESCALATION REQUEST DETECTION
   */

  @Column('boolean', { default: false })
  explicitRequestDetected: boolean;

  @Column('numeric', { precision: 3, scale: 2, nullable: true })
  explicitRequestConfidence?: number;

  @Column('text', { array: true, nullable: true })
  explicitRequestKeywords?: string[];

  /**
   * SENTIMENT ANALYSIS
   */

  @Column('varchar', { length: 50, nullable: true })
  sentimentAnalysisResult?: SentimentType;

  @Column('numeric', { precision: 3, scale: 2, nullable: true })
  sentimentConfidence?: number;

  @Column('varchar', { length: 50, nullable: true })
  sentimentTrend?: 'improving' | 'stable' | 'declining';

  /**
   * SYSTEM FAILURE DETECTION
   */

  @Column('boolean', { default: false })
  systemFailureDetected: boolean;

  @Column('text', { nullable: true })
  systemFailureReason?: string;

  @Column('integer', { default: 0 })
  failedIntentCount: number;

  @Column('integer', { default: 0 })
  timeoutCount: number;

  /**
   * FRAUD INDICATOR DETECTION
   */

  @Column('boolean', { default: false })
  fraudIndicatorDetected: boolean;

  @Column('numeric', { precision: 3, scale: 2, nullable: true })
  fraudConfidence?: number;

  @Column('text', { array: true, nullable: true })
  fraudIndicators?: string[];

  /**
   * UNRESOLVED PATTERN DETECTION
   */

  @Column('boolean', { default: false })
  unresolvedPatternDetected: boolean;

  @Column('text', { nullable: true })
  patternDescription?: string;

  /**
   * TRIGGER SUMMARY
   */

  @Column('varchar', { length: 50 })
  primaryTrigger: TriggerType;

  @Column('text', { array: true, nullable: true })
  secondaryTriggers?: TriggerType[];

  @Column('numeric', { precision: 3, scale: 2 })
  overallEscalationScore: number;

  /**
   * EVALUATION DETAILS
   */

  @CreateDateColumn({ type: 'timestamp with time zone' })
  evaluatedAt: Date;

  @Column('varchar', { length: 100, default: 'escalation-service' })
  evaluatedByService: string;

  @Column('varchar', { length: 50, nullable: true })
  modelVersion?: string;

  /**
   * DEBUG INFO
   */

  @Column('integer', { nullable: true })
  executionTimeMs?: number;

  @Column('boolean', { default: false })
  cacheHit: boolean;

  /**
   * RELATIONS
   */

  @ManyToOne(() => Escalation, (escalation) => escalation.triggerEvaluations)
  @JoinColumn({ name: 'escalation_id' })
  escalation?: Escalation;

  /**
   * COMPUTED GETTERS
   */

  get hasPrimaryTrigger(): boolean {
    return !!this.primaryTrigger;
  }

  get triggerCount(): number {
    return [
      this.explicitRequestDetected,
      this.sentimentAnalysisResult !== null,
      this.systemFailureDetected,
      this.fraudIndicatorDetected,
      this.unresolvedPatternDetected,
    ].filter(Boolean).length;
  }
}

// ============================================================================
// ENTITY 4: ADJUSTER QUEUE ASSIGNMENTS
// ============================================================================

@Entity('adjuster_queue_assignments', { schema: 'claims_escalation' })
@Index('idx_queue_assignments_adjuster_id', ['adjusterId'])
@Index('idx_queue_assignments_queue_id', ['queueId'])
@Index('idx_queue_assignments_specialization', ['specialization'])
@Index('idx_queue_assignments_availability', ['isAvailable', 'isActive'], {
  where: 'is_active = true',
})
@Check('current_case_count >= 0 AND current_case_count <= max_concurrent_cases AND max_concurrent_cases > 0')
export class AdjusterQueueAssignment {
  /**
   * IDENTIFIERS
   */

  @PrimaryColumn('uuid')
  assignmentId: string;

  @Column('uuid')
  adjusterId: string;

  @Column('varchar', { length: 255 })
  adjusterName: string;

  /**
   * QUEUE INFO
   */

  @Column('varchar', { length: 255 })
  queueId: string;

  @Column('varchar', { length: 100 })
  specialization: string;

  /**
   * ASSIGNMENT STATUS
   */

  @Column('boolean', { default: true })
  isActive: boolean;

  @Column('boolean', { default: true })
  isAvailable: boolean;

  /**
   * WORKLOAD TRACKING
   */

  @Column('integer', { default: 0 })
  currentCaseCount: number;

  @Column('integer', { default: 5 })
  maxConcurrentCases: number;

  @Column('integer', { nullable: true })
  averageCaseDurationMinutes?: number;

  /**
   * EXPERIENCE & METRICS
   */

  @Column('integer', { nullable: true })
  yearsOfExperience?: number;

  @Column('numeric', { precision: 3, scale: 2, nullable: true })
  successRate?: number; // 0-1.0

  @Column('integer', { nullable: true })
  averageResolutionTimeMinutes?: number;

  /**
   * TEMPORAL INFO
   */

  @CreateDateColumn({ type: 'timestamp with time zone' })
  assignedAt: Date;

  @Column('timestamp with time zone', { nullable: true })
  lastCaseReceivedAt?: Date;

  @Column('timestamp with time zone', { nullable: true })
  becameUnavailableAt?: Date;

  /**
   * AUDIT FIELDS
   */

  @CreateDateColumn({ type: 'timestamp with time zone' })
  createdAt: Date;

  @UpdateDateColumn({ type: 'timestamp with time zone' })
  updatedAt: Date;

  /**
   * COMPUTED GETTERS
   */

  get capacityPercentage(): number {
    return (this.currentCaseCount / this.maxConcurrentCases) * 100;
  }

  get hasCapacity(): boolean {
    return this.currentCaseCount < this.maxConcurrentCases;
  }

  get isOverCapacity(): boolean {
    return this.currentCaseCount > this.maxConcurrentCases;
  }

  get estimatedAvailableTime(): Date | null {
    if (!this.averageCaseDurationMinutes) return null;
    const totalMinutes = this.currentCaseCount * this.averageCaseDurationMinutes;
    return new Date(Date.now() + totalMinutes * 60 * 1000);
  }
}

// ============================================================================
// ENTITY 5: ESCALATION AUDIT LOG (Immutable Compliance Log)
// ============================================================================

@Entity('escalation_audit_log', { schema: 'claims_escalation' })
@Index('idx_audit_log_escalation_id', ['escalationId'])
@Index('idx_audit_log_action', ['action'])
@Index('idx_audit_log_action_timestamp_desc', ['actionTimestamp'], { sort: 'DESC' })
@Index('idx_audit_log_actor', ['actorId'])
@Index('idx_audit_log_request_id', ['requestId'])
export class EscalationAuditLog {
  /**
   * IDENTIFIERS
   */

  @PrimaryColumn('uuid')
  auditId: string;

  @Column('uuid')
  @Index()
  escalationId: string;

  @Column('varchar', { length: 50, default: 'escalation' })
  entityType: string;

  /**
   * ACTION METADATA
   */

  @Column('varchar', { length: 50 })
  action: AuditAction;

  /**
   * WHO & WHEN
   */

  @Column('varchar', { length: 255 })
  actorId: string;

  @Column('varchar', { length: 50 })
  actorRole: string;

  @CreateDateColumn({ type: 'timestamp with time zone' })
  actionTimestamp: Date;

  @Column('inet', { nullable: true })
  ipAddress?: string;

  /**
   * WHAT CHANGED
   */

  @Column('text', { nullable: true })
  changeDescription?: string;

  @Column('jsonb', { nullable: true })
  oldValues?: Record<string, any>;

  @Column('jsonb', { nullable: true })
  newValues?: Record<string, any>;

  /**
   * REASON / CONTEXT
   */

  @Column('varchar', { length: 50, nullable: true })
  reasonCode?: string;

  @Column('text', { nullable: true })
  reasonText?: string;

  /**
   * REQUEST CONTEXT
   */

  @Column('uuid', { nullable: true })
  requestId?: string;

  @Column('uuid', { nullable: true })
  correlationId?: string;

  /**
   * IMMUTABLE
   */

  @CreateDateColumn({ type: 'timestamp with time zone' })
  createdAt: Date;

  /**
   * RELATIONS
   */

  @ManyToOne(() => Escalation, (escalation) => escalation.auditLogs)
  @JoinColumn({ name: 'escalation_id' })
  escalation?: Escalation;

  /**
   * COMPUTED GETTERS
   */

  get changedFields(): string[] {
    if (!this.oldValues || !this.newValues) return [];
    const allKeys = new Set([...Object.keys(this.oldValues), ...Object.keys(this.newValues)]);
    return Array.from(allKeys).filter(
      (key) => this.oldValues?.[key] !== this.newValues?.[key]
    );
  }

  get wasSuccessful(): boolean {
    return this.actionTimestamp !== null;
  }
}

// ============================================================================
// DTO TYPES
// ============================================================================

export interface CreateEscalationDTO {
  claimId: string;
  userId: string;
  conversationId: string;
  triggerType: TriggerType;
  triggerConfidence: number;
  priority: EscalationPriority;
  escalationReason?: string;
  createdBy?: string;
}

export interface UpdateEscalationStatusDTO {
  escalationId: string;
  newStatus: EscalationStatus;
  reason?: string;
  updatedBy?: string;
}

export interface AssignEscalationDTO {
  escalationId: string;
  adjusterId: string;
  adjusterName: string;
  queueId: string;
  assignmentReason?: string;
  assignedBy?: string;
}

export interface EscalationMetricsDTO {
  totalEscalations: number;
  completedEscalations: number;
  failedEscalations: number;
  slaBreaches: number;
  averageResolutionMinutes: number;
  successRate: number;
}
