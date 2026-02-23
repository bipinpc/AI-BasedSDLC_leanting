# Playbook Meta-Framework: AI Prompt Architecture & Governance
## Insurance Claims – Speak to Human Adjuster

**Version:** 2.0  
**Document:** How to Structure, Design, and Govern Architecture Prompts  
**Date:** 23 February 2026  
**Audience:** AI Architects, Prompt Engineers, Technical Leads  

---

## TABLE OF CONTENTS

1. [SOLID Principles Applied to Prompts](#solid-principles-applied-to-prompts)
2. [DRY Principle: Eliminating Duplication](#dry-principle-eliminating-duplication)
3. [YAGNI Principle: Necessary Scope](#yagni-principle-necessary-scope)
4. [KISS Principle: Simplicity](#kiss-principle-simplicity)
5. [Prompt Anti-Patterns](#prompt-anti-patterns)
6. [Prompt Evaluation Checklist](#prompt-evaluation-checklist)
7. [v1.0 → v2.0 Evolution Strategy](#v10--v20-evolution-strategy)
8. [Dependency Graph Management](#dependency-graph-management)
9. [Playbook Structure & Format](#playbook-structure--format)
10. [Real-World Examples](#real-world-examples)

---

## SOLID PRINCIPLES APPLIED TO PROMPTS

### 1. Single Responsibility Principle (SRP)

**Definition:**  
A prompt should have ONE, and only ONE, reason to change.

**Application to Prompts:**
Each prompt solves ONE atomic problem. If your prompt does multiple things, split it into multiple prompts.

**Good Example - SRP Adhering:**
```markdown
---
name: "Sentiment Analysis"
purpose: "Classify sentiment of statement as positive, neutral, negative, frustrated"
single_responsibility: |
  Analyze the emotional tone of user message.
  Determine if sentiment is positive, neutral, negative, or frustrated.
  NOTHING ELSE.
---

You are sentiment analysis system.

Your job: Analyze the sentiment of the user message.

Return: { sentiment: "positive"|"neutral"|"negative"|"frustrated", confidence: 0-1.0 }
```

**Bad Example - SRP Violation:**
```markdown
---
name: "Conversation Analyzer"
purpose: >
  Analyze conversation sentiment, extract claim data, detect fraud,
  assess insurance coverage, route to appropriate queue, and notify adjuster.
---

You must analyze sentiment, extract data, detect fraud, determine coverage,
recommend queue, and generate notification...
```

**Why This Matters:**
- **Testability:** Single responsibility = single test suite
- **Reusability:** Can use sentiment prompt in multiple contexts
- **Maintainability:** If sentiment requirements change, update one prompt
- **Composability:** Chain sentiment prompt with other prompts

**Questions to Ask:**
1. Does this prompt do ONE thing?
2. What would cause this prompt to change?
3. Can it be broken into smaller, independent prompts?
4. Could a different prompt depend on this output?

---

### 2. Open/Closed Principle (OCP)

**Definition:**  
Prompts should be OPEN for extension, CLOSED for modification.

**Application to Prompts:**
Design prompts to handle new input formats without rewriting the core logic.

**Good Example - OCP Adhering:**
```markdown
---
name: "Escalation Trigger Detection"
purpose: "Determine if escalation is needed based on conversation signals"
inputs:
  - name: "conversation_state"
    description: "Object containing conversation metadata"
    schema: "schemas/conversation-payload.schema.json"
    extensible: true # Can add new fields to this schema
outputs:
  - name: "escalation_decision"
    schema: "schemas/escalation-event.schema.json"
---

You are escalation trigger detector.

Analyze the conversation state and detect triggers.

Supported triggers: explicit_request, sentiment_negative, system_failure, fraud_indicator

If NEW trigger types are added to conversation_state, 
classify them against these patterns.

Return: { shouldEscalate, triggers, confidence }
```

**Why This Works:**
- Input schema is extensible (can add new fields without changing prompt)
- Core logic is stable (analysis approach doesn't change)
- New trigger types can be added by updating schema, not prompt

**Bad Example - OCP Violation:**
```markdown
You are escalation detector.

If sentiment contains word "frustrated" then escalate.
If sentiment contains word "angry" then escalate.
If sentiment contains word "upset" then escalate.
[List 50 hardcoded words...]
```

**Why This Fails:**
- Adding new trigger words requires modifying the prompt
- Hardcoded lists aren't extensible
- Brittleness: sensitive to exact word matching

**How to Apply OCP:**
- Use schemas for inputs; support new fields gracefully
- Use pattern-based logic instead of exhaustive lists
- Accept instruction changes via input parameters
- Document extension points explicitly

---

### 3. Liskov Substitution Principle (LSP)

**Definition:**  
Newer versions of a prompt must work as drop-in replacements for older versions.

**Application to Prompts:**
v2.0 of a prompt should behave like v1.0 for all existing use cases; only enhanced, never broken.

**Good Example - LSP Adhering:**

**v1.0:**
```json
Input:  { conversation: [...], claimType: "auto" }
Output: { shouldEscalate: true, triggers: ["sentiment_negative"] }
```

**v2.0 (Backward Compatible):**
```json
Input:  { conversation: [...], claimType: "auto", additionalContext?: {} }
Output: { shouldEscalate: true, triggers: ["sentiment_negative"], confidence: 0.92 }
```

✅ **This is OK:** v2.0 adds optional input and output field; existing callers still work.

---

**Bad Example - LSP Violation:**

**v1.0:**
```json
Output: { shouldEscalate: true, trigger: "sentiment" }
```

**v2.0 (Breaking):**
```json
Output: { mustEscalate: true, triggers: ["sentiment_negative"] }  # Field renamed!
```

❌ **This breaks:** Existing code expecting `.shouldEscalate` now breaks.

---

**How to Apply LSP:**
- Never remove output fields (only add optional fields)
- Keep input signatures; make new inputs optional
- Maintain output format compatibility
- Use feature flags to roll out v2.0 gradually
- Document breaking changes clearly

---

### 4. Interface Segregation Principle (ISP)

**Definition:**  
Don't force prompts to accept or produce data they don't need.

**Application to Prompts:**
Input/output schemas should be minimal and focused. Don't bloat them with optional fields.

**Good Example - ISP Adhering:**

**Sentiment Analysis Prompt - Minimal Interface**
```json
Input: {
  message: "This is frustrating!",
  claimType: "auto-collision"  // Optional, for context
}

Output: {
  sentiment: "frustrated",
  confidence: 0.95
}
```

**Bad Example - ISP Violation:**

**Sentiment Analysis Prompt - Bloated Interface**
```json
Input: {
  message: "...",
  claimType: "...",
  policyholder_age: 45,           // Not needed
  claim_amount: 5000,             // Not needed
  adjuster_id: "...",             // Not needed
  fraud_indicators: {...},        // Not needed (separate prompt)
  weather_at_incident: "rainy",  // Not needed
  vehicle_make_model: "Toyota",   // Not needed
}

Output: {
  sentiment: "...",
  confidence: "...",
  extracted_data: {...},          // Bloat: not sentiment's job
  fraud_risk: "...",               // Bloat: separate prompt
  recommended_action: "...",       // Bloat: separate prompt
  estimated_cost: "...",           // Bloat: not sentiment's responsibility
}
```

**Why This Matters:**
- **Clarity:** Knows exactly what inputs/outputs matter
- **Performance:** No unnecessary data marshalling
- **Testing:** Can test with minimal mock data
- **Reusability:** Clean contracts enable composition

**How to Apply ISP:**
- Define minimal required inputs only
- Mark optional inputs clearly
- Output only what the prompt computes
- Separate concerns: let other prompts handle other responsibilities

---

### 5. Dependency Inversion Principle (DIP)

**Definition:**  
Depend on abstractions (interfaces), not concrete implementations.

**Application to Prompts:**
Prompts should depend on data schemas (interfaces), not specific system implementations.

**Good Example - DIP Adhering:**
```markdown
---
name: "Escalation Trigger Detection"
depends_on:
  - "Conversation Payload Schema v1.0"
    (interface: location-independent)
  - "Sentiment Analysis API v1.0"
    (interface: abstract service contract)
---

Input: conversation_state matching conversation-payload.schema.json

The prompt doesn't care if conversation data comes from:
- PostgreSQL database
- MongoDB document store
- Kafka message stream
- REST API
- File system

Only cares that it matches the schema (interface).
```

**Bad Example - DIP Violation:**
```markdown
Fetch conversation from PostgreSQL table "conversations"
WHERE user_id = ?
AND timestamp > now() - INTERVAL 1 HOUR

SELECT sentiment FROM third_party_sentiment_service_api_endpoint
USING hardcoded endpoint http://sentiment.internal.company.com:8080
```

**Why This Fails:**
- Tightly coupled to specific database
- Tightly coupled to specific service endpoint
- Can't reuse prompt if infrastructure changes

**How to Apply DIP:**
- Define input/output as schemas (interfaces)
- Don't hardcode service URLs, database names, etc.
- Accept services as parameters/config, not dependencies
- Document assumptions about data structure, not specific systems

---

## DRY PRINCIPLE: ELIMINATING DUPLICATION

### What is DRY?

**DRY = Don't Repeat Yourself**

Every piece of knowledge must have a single, unambiguous representation in the system.

### Anti-Pattern: Duplicated Prompts

❌ **VIOLATION: Duplicated Sentiment Analysis**
```
docs/prompts/sentiment-analysis-insurance-v1.0.md
docs/prompts/sentiment-analysis-claims-v1.0.md
docs/prompts/sentiment-analysis-adjuster-v1.0.md
```

All three are 90% identical:
```markdown
Analyze the sentiment: positive, neutral, negative, frustrated
Return: { sentiment, confidence }
```

**Problem:** 
- If bug found in v1, must fix 3 prompts
- If logic improves in v1, must update 3 prompts
- Maintainers don't know which version is canonical
- Version drift: different behavior across duplicates

✅ **CORRECT: Single Reusable Prompt**
```
docs/prompts/sentiment-analysis-v1.0.md
```

Used by:
- Escalation trigger detection prompt
- Fraud detection prompt
- Adjuster satisfaction scoring
- Post-claim feedback analysis

**Benefits:**
- Single source of truth
- One version to maintain
- Consistent behavior across use cases
- Easy to test and improve

### Detecting Duplication: Assessment Questions

**Question 1: Purpose Overlap**
- [ ] Do multiple prompts do basically the same thing?
  - If yes: consolidate

**Question 2: Context Copy-Paste**
- [ ] Is context/instructions repeated across prompts?
  - If yes: extract to shared prompt or playbook

**Question 3: Test Case Duplication**
- [ ] Do test cases repeat the same scenarios?
  - If yes: move to shared test suite

**Question 4: Example Data**
- [ ] Is example data duplicated across prompts?
  - If yes: centralize in `/docs/examples/`

---

### DRY in Playbooks

**Playbook duplication is also a problem:**

❌ **VIOLATION:**
```
docs/playbooks/escalation-workflow-v1.0.md
docs/playbooks/escalation-workflow-insurance-v1.0.md
docs/playbooks/escalation-workflow-claims-v1.0.md
```

✅ **CORRECT:**
```
docs/playbooks/escalation-workflow-v1.0.md
# References multiple prompts; applies to both insurance and claims
```

---

## YAGNI PRINCIPLE: NECESSARY SCOPE

### What is YAGNI?

**YAGNI = You Aren't Gonna Need It**

Don't add scope until it's actually needed. Don't speculate about future requirements.

### Anti-Pattern: Over-Specification

❌ **VIOLATION: Over-Specified Escalation Prompt**
```markdown
---
name: "Escalation Detector"
purpose: "Determine if escalation is needed"
inputs:
  - conversation_state (required)
  - sentiment_history (required, 100 messages)
  - claim_metadata (required)
  - policyholder_history (optional, 5 years)
  - fraud_indicators (optional, 50 fields)
  - adjuster_load_balance (optional)
  - weather_pattern_at_incident (optional)
  - vehicle_depreciation_rate (optional)
  - comparable_claims_nearby (optional, 100 records)
outputs:
  - should_escalate
  - trigger_type
  - confidence_score
  - alternative_triggers
  - recommended_queue
  - preferred_adjuster
  - fraud_likelihood
  - coverage_assessment
  - estimated_resolution_time
  - customer_satisfaction_prediction
  - operational_cost_estimate
  - recommended_communication_tone
  - next_steps_suggestions
---
```

**Problems:**
- Bloated input contract (too many optional fields "just in case")
- Bloated output (only escalation decision is needed; queue/adjuster routing is separate)
- Unclear responsibility (is this decision or routing?)
- Hard to test (50 combinations of optional fields)
- Fragile (if one optional field missing, might fail)

✅ **CORRECT: Focused Prompt**
```markdown
---
name: "Escalation Trigger Detection"
purpose: "Determine if conversation should escalate"
inputs:
  - conversation_state (required)
    * Only includes: messages, sentiment_history, user_intents
outputs:
  - should_escalate (boolean)
  - triggers (array of trigger types)
  - confidence (0-1.0)
---

# Separate responsibilities:
# - Routing (queue assignment) → separate prompt/service
# - Fraud assessment → separate prompt
# - Adjuster recommendation → separate prompt
# - Cost estimation → separate service
```

**Benefits:**
- Clear, focused responsibility
- Minimal input contract (easy to test)
- Fast execution (only necessary computation)
- Composable (can chain with other prompts for routing, fraud, etc.)

---

### YAGNI Assessment Questions

- [ ] Is this input actually used in the logic?
  - If no: remove it
- [ ] Is this output actually needed by callers?
  - If no: remove it
- [ ] Is this handling a hypothetical future scenario?
  - If yes: remove until needed
- [ ] Would removing this break existing functionality?
  - If no: remove it
- [ ] Is this "nice-to-have" or essential?
  - If "nice-to-have": remove until requested

---

## KISS PRINCIPLE: SIMPLICITY

### What is KISS?

**KISS = Keep It Simple, Stupid**

Prompts should be as simple as possible, no simpler. Avoid unnecessary complexity.

### Anti-Pattern: Overly Complex Prompts

❌ **VIOLATION: Complex Chain-of-Thought (too verbose)**
```markdown
Let me think through this step by step:

First, I need to consider whether the user's sentiment might indicate
frustration, which could be surface-level or deeper dissatisfaction, 
which depends on context, which means I need to analyze the message,
but also consider prior messages, which might have different contexts,
and I should weight recent messages more heavily, so I need a decay
function, and I should consider keyword proximity, and syntactic patterns,
and linguistic markers of emotion, and...
```

**Problems:**
- Verbose
- Hard to debug (too many steps)
- Unclear decision logic
- Slow execution (unnecessary reasoning)

✅ **CORRECT: Simple, Direct**
```markdown
Analyze sentiment of the message.

Consider:
1. Explicit emotional words (frustrated, angry, happy)
2. Punctuation intensity (!!!, ???)
3. Capitalization (ANGRY vs angry)

Classify as: positive, neutral, negative, frustrated

Return: { sentiment, confidence }
```

**Benefits:**
- Clear, easy to follow
- Easy to debug (can see each step)
- Fast (no unnecessary computation)
- Easy to test

---

### KISS Guidelines

1. **Use Plain Language**
   - ✅ "Determine if escalation is needed"
   - ❌ "Ascertain whether pre-conditions necessitate human intervention delegation"

2. **Avoid Nested Conditionals**
   - ✅ Use clear if-then-else chains
   - ❌ Don't nest if/elif 5 levels deep

3. **Explicit Examples**
   - ✅ Provide concrete input/output examples
   - ❌ Assume understanding from abstract description

4. **Linear Reasoning**
   - ✅ "Do A, then B, then C"
   - ❌ "Consider A which relates to B which depends on C which influences D"

5. **Avoid Jargon**
   - ✅ "Classify sentiment as positive/negative"
   - ❌ "Execute polarity sentiment nomenclature categorization"

---

## PROMPT ANTI-PATTERNS

### Anti-Pattern 1: God Prompt

**Definition:** A single prompt trying to do everything.

❌ **Example:**
```
Name: "Insurance Claim Processor"
Purpose: "Handle everything related to claims"

This prompt will:
1. Analyze sentiment
2. Extract claim data
3. Detect fraud
4. Determine coverage eligibility
5. Route to queue
6. Generate summary
7. Create notifications
8. Calculate reserves
9. Schedule follow-up
10. Generate financial report
```

✅ **Solution:** Break into 5+ focused prompts.

---

### Anti-Pattern 2: Duplicated Logic

**Definition:** Same logic exists in multiple prompts.

❌ **Example:**
```
docs/prompts/sentiment-insurance-v1.0.md    (90% identical)
docs/prompts/sentiment-claims-v1.0.md       (90% identical)
docs/prompts/sentiment-fraud-v1.0.md        (90% identical)
```

✅ **Solution:** Single reusable prompt.
```
docs/prompts/sentiment-analysis-v1.0.md
```

---

### Anti-Pattern 3: Implicit Dependencies

**Definition:** Prompts depend on each other without clear documentation.

❌ **Bad:**
```markdown
Input: conversation_state

# Assumes caller has already run sentiment analysis!
# But doesn't state this dependency.
```

✅ **Good:**
```markdown
---
dependencies:
  - sentiment-analysis-v1.0.md (must be called first)
---

Input: conversation_state (with sentiment_scores already populated)
```

---

### Anti-Pattern 4: Silent Failures

**Definition:** Prompt fails but doesn't indicate error.

❌ **Bad:**
```markdown
Output: {} (empty; who knows what happened?)
```

✅ **Good:**
```markdown
Output: {
  error: "invalid_input",
  message: "conversation_state missing required field: messages",
  code: "VALIDATION_ERROR"
}
```

---

### Anti-Pattern 5: Hallucinated Context

**Definition:** Prompt invents or assumes data not in input.

❌ **Bad:**
```markdown
User must work at a tech company (assumption, not in input)
User probably has high income (not stated in data)
This claim is clearly fraud (invented, not from analysis)
```

✅ **Good:**
```markdown
Based on input data provided:
- User stated: [quote from input]
- Indicators present: [list from analysis]
- Confidence: 0.85 (measured, not assumed)
```

---

### Anti-Pattern 6: Keyword-Matching Only

**Definition:** Prompt relies on exact word matching instead of understanding.

❌ **Bad:**
```markdown
if text contains "frustrated"
  then frustrated = true
if text contains "angry"
  then angry = true
if text contains "upset"
  then upset = true
[50 more hardcoded words]
```

✅ **Good:**
```markdown
Analyze message for emotional indicators:
- Direct emotions: frustrated, angry, upset, disappointed
- Sarcasm/irony: "great", "wonderful" (negated by tone)
- Intensity markers: !, caps, repetition
- Contextual sentiment: compare to prior messages

Rate sentiment on scale, not binary classification
```

---

## PROMPT EVALUATION CHECKLIST

This checklist is for code owners reviewing prompt PRs.

### Metadata & Structure (10 points)

- [ ] **Metadata Header Complete** (2 pts)
  - [ ] name, version, purpose, single_responsibility all present
  - [ ] created_date, last_updated, author filled

- [ ] **Input/Output Defined** (2 pts)
  - [ ] inputs section with name, type, schema for each
  - [ ] outputs section with name, type, schema for each

- [ ] **Test Cases Provided** (3 pts)
  - [ ] ≥5 test cases total
  - [ ] ≥3 happy path cases
  - [ ] ≥2 edge case examples
  - [ ] Expected outputs for each case

- [ ] **Evaluation Criteria** (3 pts)
  - [ ] Measurable criteria defined (accuracy %, latency, etc.)
  - [ ] Test method described (how to validate this criteria)
  - [ ] Success thresholds stated (e.g., "accuracy ≥85%")

---

### SOLID Principles (30 points)

- [ ] **Single Responsibility** (6 pts)
  - [ ] Purpose is atomic (does ONE thing)
  - [ ] Not responsible for [list what it explicitly doesn't do]
  - [ ] Can you explain the single responsibility in one sentence?

- [ ] **Open/Closed** (6 pts)
  - [ ] Can be extended via input schema changes (not prompt modification)
  - [ ] Core logic is stable
  - [ ] Documents extension points

- [ ] **Liskov Substitution** (6 pts)
  - [ ] Output format backward compatible with prior version (if update)
  - [ ] Input signature compatible (new inputs optional, not breaking)
  - [ ] Can be drop-in replacement for prior version

- [ ] **Interface Segregation** (6 pts)
  - [ ] All inputs are actually used in logic
  - [ ] All outputs are necessary
  - [ ] No "just in case" optional fields
  - [ ] Input/output contracts are minimal

- [ ] **Dependency Inversion** (6 pts)
  - [ ] Depends on schemas (interfaces), not concrete systems
  - [ ] Doesn't hardcode service URLs, database names
  - [ ] Works regardless of infrastructure

---

### DRY, YAGNI, KISS Principles (20 points)

- [ ] **DRY: No Duplication** (7 pts)
  - [ ] Searched existing prompts; confirmed no duplicates
  - [ ] If similar prompts exist, explain why this is necessary
  - [ ] No copy-paste context from other prompts
  - [ ] Reuses shared schemas/examples

- [ ] **YAGNI: Necessary Scope** (7 pts)
  - [ ] Every input field is used
  - [ ] Every output field is necessary
  - [ ] No "nice-to-have" optional features
  - [ ] All scope justified by actual requirements

- [ ] **KISS: Simplicity** (6 pts)
  - [ ] Clear, plain language (no jargon)
  - [ ] Reasoning is straightforward
  - [ ] Examples are concrete
  - [ ] Would a junior engineer understand this?

---

### Quality & Testing (20 points)

- [ ] **Test Case Quality** (5 pts)
  - [ ] Happy path inputs/outputs realistic
  - [ ] Edge cases are actual edge cases (not arbitrary)
  - [ ] Test cases match evaluation criteria

- [ ] **Evaluation Criteria Quality** (5 pts)
  - [ ] Metrics are measurable
  - [ ] Baseline/target thresholds realistic
  - [ ] Method to validate criteria is clear

- [ ] **Error Handling** (5 pts)
  - [ ] Explicit error responses defined
  - [ ] No silent failures (empty output)
  - [ ] Error reasons stated, not just error codes

- [ ] **Known Limitations** (5 pts)
  - [ ] Limitations documented (what prompt doesn't handle)
  - [ ] Mitigations or workarounds provided
  - [ ] No overselling capability

---

### Security & Privacy (15 points)

- [ ] **No Hardcoded Secrets** (5 pts)
  - [ ] No API keys visible
  - [ ] No passwords or credentials
  - [ ] No service endpoints hardcoded

- [ ] **No PII/PHI in Examples** (5 pts)
  - [ ] Examples use synthetic data (not real data)
  - [ ] No actual customer information
  - [ ] No real SSN, email, addresses, etc.

- [ ] **Compliance & Privacy** (5 pts)
  - [ ] GDPR/CCPA considerations noted
  - [ ] Data sensitivity marked
  - [ ] Audit logging requirements addressed

---

### Breaking Changes & Versioning (5 pts)

- [ ] **Version Number Correct** (3 pts)
  - [ ] Patch bump if backward compatible
  - [ ] Minor bump if additive change
  - [ ] Major bump if breaking change
  - [ ] Versioning follows semantic versioning

- [ ] **Migration Path (if breaking)** (2 pts)
  - [ ] If v2.0, documented how to migrate from v1.0
  - [ ] Rollback procedure clear
  - [ ] Deprecation timeline mentioned

---

### **TOTAL: 100 POINTS**

**Scoring:**
- 90-100: ✅ **APPROVE** (excellent)
- 75-89: ⚠️ **REQUEST CHANGES** (good, needs tweaks)
- 50-74: 🔴 **NEEDS REWORK** (significant gaps)
- <50: 🛑 **REJECT** (too many issues)

---

## v1.0 → v2.0 EVOLUTION STRATEGY

### When to Create v2.0

**Create v2.0 when:**
1. Output structure changes (new fields, removed fields, renamed fields)
2. Responsibility changes (what prompt does fundamentally different)
3. Input requirements change significantly
4. Breaking change to dependent systems

**Do NOT create v2.0 for:**
- Bug fixes (use v1.1 patch)
- Clarifications only (use v1.0.1 patch)
- Adding optional inputs (add to v1.0, use patch)
- Improving accuracy (internal change, use patch)

---

### Migration Path: v1.0 → v2.0

#### Phase 1: Development & Testing (Weeks 1-2)

```bash
# Create feature branch from develop
git checkout -b feature/prompt-escalation-v2-2026-02-23

# Write v2.0 alongside v1.0 (both versions in repo)
docs/prompts/escalation-trigger-detection-v1.0.md  (unchanged)
docs/prompts/escalation-trigger-detection-v2.0.md  (new)

# Test v2.0 extensively
docs/examples/escalation-detection-v2-test-cases.json

# Document migration approach
docs/architecture/escalation-v1-to-v2-migration.md
```

**Deliverables:**
- v2.0 prompt with full metadata
- ≥5 test cases demonstrating new behavior
- Migration guide explaining changes
- Rollback procedure documented

---

#### Phase 2: Integration & Staging (Weeks 3-4)

```bash
# Merge feature branch to develop
git checkout develop
git merge feature/prompt-escalation-v2-2026-02-23

# Run integration tests with both v1.0 and v2.0
Integration-tests/
  ├─ escalation-v1.0-integration.test.js
  ├─ escalation-v2.0-integration.test.js
  └─ escalation-v1-vs-v2.comparative.test.js
```

**Acceptance Criteria:**
- v1.0 still passes all existing tests
- v2.0 passes equivalent test suite with new expectations
- Comparative tests show specific behavior differences
- No regressions in dependent services

**Testing Approach:**
```javascript
// Comparative testing
describe("Escalation Detection v1.0 vs v2.0", () => {
  it("v1.0 treats 'frustrated' as negative sentiment", () => {
    const result_v1 = escalationV1({
      conversationState: { sentiment: "frustrated" }
    });
    expect(result_v1.shouldEscalate).toBe(true);
  });

  it("v2.0 treats 'frustrated' as distinct trigger type", () => {
    const result_v2 = escalationV2({
      conversationState: { sentiment: "frustrated" }
    });
    expect(result_v2.shouldEscalate).toBe(true);
    expect(result_v2.triggers).toContain("sentiment_frustrated");
    // Different behavior, but both escalate correctly
  });

  it("v1.0 and v2.0 agree on escalation decision for core cases", () => {
    const testCases = [
      { input: "I need a human", shouldEscalate: true },
      { input: "Thanks for the help", shouldEscalate: false },
      // ... more cases ...
    ];
    testCases.forEach(testCase => {
      const v1 = escalationV1(testCase.input);
      const v2 = escalationV2(testCase.input);
      expect(v1.shouldEscalate).toBe(v2.shouldEscalate);
    });
  });
});
```

---

#### Phase 3: Controlled Rollout (Weeks 5-8)

**Use Feature Flags for Graduated Deployment:**

```javascript
// In services consuming escalation prompt
const escalationService = (input) => {
  const useV2 = featureFlags.escalationV2Enabled();
  
  if (useV2) {
    return escalationPromptV2(input);
  } else {
    return escalationPromptV1(input);
  }
};
```

**Rollout Stages:**
1. **Week 5:** Enable v2.0 for 10% of traffic (internal testing)
2. **Week 6:** Enable v2.0 for 25% of traffic (monitor metrics)
3. **Week 7:** Enable v2.0 for 50% of traffic (broader visibility)
4. **Week 8:** Enable v2.0 for 100% of traffic (full rollout)

**Monitoring During Rollout:**
```
v1.0 Metrics → v2.0 Metrics
├─ Escalation accuracy
├─ False positive rate
├─ False negative rate
├─ Latency (v1.0 vs v2.0)
├─ Adjuster satisfaction (if different triggers)
└─ System-wide impact
```

**Contingency:**
- If v2.0 metrics worse than v1.0: immediately rollback
- Clear rollback procedure (just flip feature flag)

---

#### Phase 4: Deprecation & Archival (Weeks 9-14)

**After 6+ weeks v2.0 at 100%:**
1. Mark v1.0 as deprecated in documentation
2. Add migration helper (if needed) in playbook
3. Archive v1.0 to `/docs/prompts/deprecated/`
4. Remove from active use but keep for reference

**v1.0 Archival Path:**
```
docs/prompts/deprecation-notice.md
├─ "escalation-trigger-detection-v1.0 deprecated as of 2026-04-23"
├─ "Migrate to v2.0 using escalation-v1-to-v2-migration.md"
├─ "v1.0 source available in deprecated/ folder"

docs/prompts/deprecated/
└─ escalation-trigger-detection-v1.0.md (read-only reference)
```

---

### Output Format Compatibility Matrix

Use this to plan backward compatibility:

| Scenario | v1.0 | v2.0 | Compatible? |
|---|---|---|---|
| **Same output structure** | `{ escalate, triggers }` | `{ escalate, triggers }` | ✅ YES |
| **Added optional field** | `{ escalate, triggers }` | `{ escalate, triggers, confidence }` | ✅ YES (v1 callers ignore confidence) |
| **New required field** | `{ escalate, triggers }` | `{ escalate, triggers, priority }` | ❌ NO (v1 callers break) |
| **Renamed field** | `{ escalate }` | `{ should_escalate }` | ❌ NO (v1 callers break) |
| **Removed field** | `{ escalate, triggers, detail }` | `{ escalate, triggers }` | ⚠️ MAYBE (if detail unused) |

**Rule:** Don't remove or rename fields; only add optional fields.

---

### Rollback Procedure

```bash
# If v2.0 causes issues:

1. Immediate: Flip feature flag back to v1.0
   featureFlags.escalationV2Enabled = false;
   # Live within seconds; no code deployment needed

2. Monitor: Verify v1.0 behavior restored
   - Escalation rates return to baseline
   - Error rates drop
   - No data loss

3. Analysis: Understand what failed in v2.0
   - Review monitoring data
   - Identify issue in v2.0 prompt
   - Fix and retest

4. Re-plan: Schedule new rollout after fix
   - Address root cause
   - E2E tests added to prevent regression
   - Cautious rollout planning

# No data migration needed (prompts are stateless)
# No database rollback needed
# Fresh state each invocation
```

---

## DEPENDENCY GRAPH MANAGEMENT

### Documenting Dependencies

**All prompts must document their dependencies:**

```markdown
---
name: "Escalation Trigger Detection"
version: "v1.0"

dependencies:
  prompts:
    - name: "sentiment-analysis-v1.0"
      required: true
      reason: "Uses sentiment scores in decision logic"
      interface: "SentimentOutput (sentiment, confidence)"
  
  schemas:
    - name: "conversation-payload.schema.json"
      required: true
      reason: "Validates input structure"
  
  external:
    - name: "Fraud Detection Service"
      required: false
      reason: "Optional; used if fraud_score in input"
      interface: "REST API returning { riskLevel, score }"

dependent_on_by:
  - name: "Adjuster Case Routing"
    reason: "Uses escalation decision for queue assignment"
  - name: "Operations Dashboard"
    reason: "Displays escalation metrics"
---
```

---

### Managing Breaking Changes

**If a prompt changes, who is affected?**

```bash
# Build dependency graph
escalation-trigger-detection-v1.0
  ├── Depends on: sentiment-analysis-v1.0
  ├── Depends on: conversation-payload schema
  └── Used by:
      ├─ Escalation Service
      ├─ Operations Dashboard
      └─ Fraud Detection Orchestrator
```

**If sentiment-analysis-v1.0 changes:**
- Escalation prompt needs testing
- Escalation Service needs testing
- Find any other dependents

**Action Plan for Breaking Change:**
1. Update dependent prompts to handle new format
2. Run full integration tests
3. Plan synchronized rollout (sentiment v2.0 + escalation update simultaneously)
4. Communicate changes to all stakeholders

---

## PLAYBOOK STRUCTURE & FORMAT

A playbook describes HOW to use a prompt in practice. Structure:

```markdown
---
name: "Escalation Workflow Playbook"
version: "1.0"
applies_to_prompts:
  - "escalation-trigger-detection-v1.0"
  - "adjuster-case-summary-v1.0"

purpose: |
  Guide practitioners in using escalation prompts for real-world
  insurance claim conversations. Describes workflow, evaluation,
  and operations procedures.

dependencies:
  prompts:
    - escalation-trigger-detection-v1.0
    - adjuster-case-summary-v1.0
  external:
    - Escalation Service API v1.0
    - Operations Dashboard v2.0
---

## WORKFLOW OVERVIEW

### Step 1: Prepare Input
[Instructions for preparing conversation state]

### Step 2: Invoke Escalation Prompt
[How to call the prompt API, timeout handling]

### Step 3: Interpret Results
[How to understand output, confidence levels]

### Step 4: Take Action
[What to do based on results]

## EVALUATION CHECKLIST

- [ ] Prompt evaluated on 100+ real conversations
- [ ] Precision ≥ 95% (acceptable false escalations)
- [ ] Recall ≥ 85% (captures most genuine escalations)
- [ ] Reviewed by insurance domain expert
- [ ] Security review passed
- [ ] Latency acceptable for real-time use

## UPGRADE PATH

### v1.0 → v2.0 Migration
[Describe changes and how to upgrade]

## ANTI-PATTERNS & GOTCHAS

- [ ] Don't combine escalation + queue routing in same prompt (splits responsibility)
- [ ] Don't reuse for fraud detection (different concern)
- [ ] Always validate conversation_state before invoking
- [ ] Common mistake: assuming confidence 0.85 = 85% accuracy (it doesn't)

## APPROVAL & SIGN-OFF

- Architecture Lead: [signature]
- Insurance Domain Expert: [signature]
- Approved Date: 2026-02-23
- Review Interval: Yearly, or upon prompt update
```

---

## REAL-WORLD EXAMPLES

### Example 1: Good Prompt (SRP, DRY, YAGNI, KISS)

```markdown
---
name: "Sentiment Analysis"
version: "1.0"
created_date: "2026-02-23"
author: "AI Architecture Team"

purpose: "Classify sentiment of user message"

single_responsibility: |
  Analyze the emotional tone of a message.
  Classify as one of: positive, neutral, negative, frustrated.
  NOTHING ELSE.

scope:
  in:
    - "message: string (1-500 chars)"
  out:
    - "sentiment: positive | neutral | negative | frustrated"
    - "confidence: 0-1.0"
  constraints:
    - "Does not extract claim data"
    - "Does not detect fraud"
    - "Does not make decisions (just classifies)"

frameworks:
  - "SOLID SRP: Single classification task"
  - "DRY: Reusable across all use cases"
  - "YAGNI: No optional fields"
  - "KISS: Simple classification logic"

solid_mapping:
  single_responsibility: "Classify sentiment only"
  dependency_inversion: "Accepts message string (interface); doesn't care about source"

inputs:
  - name: "message"
    type: "string"
    required: true
    example: "This is frustrating! I don't understand"

outputs:
  - name: "sentiment"
    type: "enum"
    values: ["positive", "neutral", "negative", "frustrated"]
  - name: "confidence"
    type: "number (0-1.0)"
    example: 0.92

evaluation_criteria:
  - "Accuracy ≥ 85% on test set (measured vs manual)"
  - "Latency < 100ms"
  - "Confidence scores calibrated (confidence 0.8 = ~80% accuracy)"

test_cases:
  - input: "I love this service!"
    expected: {sentiment: "positive", confidence: 0.95}
  
  - input: "OK, thank you."
    expected: {sentiment: "neutral", confidence: 0.90}
  
  - input: "This is terrible!"
    expected: {sentiment: "negative", confidence: 0.93}
  
  - input: "This is so frustrating! I don't get it!"
    expected: {sentiment: "frustrated", confidence: 0.94}
  
  - input: "The service is fine I guess"
    expected: {sentiment: "neutral", confidence: 0.75}  # Lower confidence OK
---

## PROMPT

You are a sentiment analysis system.

Analyze the user message and classify its sentiment.

Return a JSON object with sentiment and confidence.

### Input
- message: User message string

### Output
{
  "sentiment": "positive" | "neutral" | "negative" | "frustrated",
  "confidence": 0.0-1.0
}

### Guidelines
- **Positive:** Happy, satisfied, grateful words/tone
- **Negative:** Unhappy, dissatisfied words/tone
- **Frustrated:** Irritated, exasperated, fed up
- **Neutral:** No strong emotion; matter-of-fact

### Examples

**Input:** "I love this service!"
**Output:** {"sentiment": "positive", "confidence": 0.95}

**Input:** "This is frustrating!"
**Output:** {"sentiment": "frustrated", "confidence": 0.92}
```

---

### Example 2: Bad Prompt (Violations)

```markdown
❌ **VIOLATIONS:**

- **God Prompt:** Does sentiment + fraud + routing
- **No DRY:** Has its own sentiment logic (duplicates sentiment-analysis-v1.0)
- **YAGNI:** Has 20 optional output fields "just in case"
- **Unclear:** Multiple responsibilities mixed
- **No Tests:** No evaluation criteria

---
name: "Insurance Claim Processor"
---

Process insurance claims comprehensively.

Analyze sentiment, detect fraud, classify claim type, determine coverage,
recommend action, estimate cost, assign queue, notify adjuster, 
create summary, generate email, update database, etc.

[50 lines of complex, unclear instructions]

Output: {
  sentiment?: "positive" | "negative" | ...,
  fraud_likelihood?: 0-1.0,
  claim_type?: string,
  coverage_eligible?: boolean,
  estimated_payout?: number,
  recommended_action?: string,
  queue_assignment?: string,
  adjuster_id?: string,
  priority?: "urgent" | "high" | "normal" | "low",
  summary?: string,
  [20 more optional fields]
}
```

---

**End of Document**
