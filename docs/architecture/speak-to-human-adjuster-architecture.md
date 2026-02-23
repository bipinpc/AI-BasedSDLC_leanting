# AI → Human Handoff System Architecture

## Feature-to-Service Mapping

Mapped Features:

F1 → EscalationService  
F2 → HandoffService

---

## Service Responsibilities

### EscalationService (F1)

Responsible for:

- Monitoring AI conversation confidence score
- Detecting user frustration signals
- Detecting fraud investigation triggers
- Handling explicit "Speak to Human" requests
- Routing claim to appropriate adjuster queue

Triggers:
- AI failure
- Fraud flag
- Emotional distress detection
- Manual override request

---

### HandoffService (F2)

Responsible for:
- Capturing chatbot conversation history
- Preserving claim metadata
- Packaging escalation context
- Secure transfer to adjuster dashboard
- Maintaining session continuity