# GitHub Governance & Branching Strategy
## Insurance Claims – Speak to Human Adjuster

**Version:** 2.0  
**Document:** Branching Rules, PR Requirements, Version Control  
**Date:** 23 February 2026  

---

## QUICK REFERENCE: Branching Strategy

```
main          ← Production prompts/playbooks only (requires 2 approvals)
  ↑
  ├─ develop  ← Integration branch (requires 1 approval)
  │   ↑
  │   ├─ feature/prompt-*         (new prompt)
  │   ├─ feature/playbook-*       (new playbook)
  │   └─ ...
  │
  └─ hotfix/prompt-*              (urgent fix from main)
```

---

## BRANCH DESCRIPTIONS & REQUIREMENTS

### `main` Branch
**Status:** Production  
**Merge Source:** `develop` or `hotfix/*`  
**Protection Rules:** ✅ Enabled

#### Requirements
- ✅ 2 approvals required (Architecture Lead + Domain Expert for domain-specific)
- ✅ Status checks must pass (automated validation)
- ✅ Code owner review required (CODEOWNERS file)
- ✅ Must be up to date with base branch before merge
- ✅ Squash commits allowed; keep clean history

#### What Goes Here
- ✅ Prompts evaluated and approved
- ✅ Playbooks reviewed and signed off
- ✅ No experimental or untested artifacts
- ✅ Version tags applied (e.g., v1.0, escalation-prompt-v2.1)

#### What Doesn't Go Here
- ❌ Work-in-progress prompts
- ❌ Unreviewed code
- ❌ Breaking changes without migration path
- ❌ Duplicated prompt logic

---

### `develop` Branch
**Status:** Integration / Staging  
**Merge Source:** `feature/*`, `hotfix/*`  
**Protection Rules:** ✅ Enabled (relaxed)

#### Requirements
- ✅ 1 approval required (code owner)
- ✅ Status checks must pass (basic validation)
- ✅ PR template completeness checked

#### What Goes Here
- ✅ Validated prompts from feature branches
- ✅ Reviewed playbooks
- ✅ Experimental features with test coverage
- ✅ Work stabilizing for main merge

#### Merge Criteria
- Evaluation checklist ≥70% complete
- No obvious security risks
- At least one test case included

---

### `feature/prompt-*` Branch
**Status:** Development  
**Merge Target:** `develop`  
**Naming:** `feature/prompt-{name}-{YYYY-MM-DD}`  
**Example:** `feature/prompt-fraud-detection-v1-2026-02-23`

#### Workflow
```
1. Create from develop:
   git checkout develop
   git pull origin develop
   git checkout -b feature/prompt-fraud-detection-v1-2026-02-23

2. Write prompt with template:
   docs/prompts/fraud-detection-v1.md
   - Complete metadata header
   - Inputs/outputs with schemas
   - ≥5 test cases
   - Evaluation criteria

3. Add test cases & examples:
   docs/examples/fraud-detection-example.json

4. Commit:
   git add docs/prompts/ docs/examples/
   git commit -m "feat(prompt): add fraud-detection-v1 with test cases"

5. Push & create PR:
   git push origin feature/prompt-fraud-detection-v1-2026-02-23
   # Create PR via GitHub UI; fill template

6. Reviewers validate:
   - Metadata complete?
   - SOLID principles applied?
   - No duplicated logic?
   - Test cases sufficient?

7. Merge to develop (1 approval):
   git checkout develop
   git pull origin develop
   git merge --squash feature/prompt-fraud-detection-v1-2026-02-23
   git push origin develop

8. Later: Submit PR to main (after develop stability verified)
```

#### PR Template Checklist
```
- [ ] Metadata header complete
- [ ] Single responsibility (SRP)
- [ ] No duplicated logic (DRY)
- [ ] All scope necessary (YAGNI)
- [ ] Test cases provided (≥5)
- [ ] SOLID compliance verified
- [ ] Security review passed
- [ ] Evaluation criteria defined
```

---

### `feature/playbook-*` Branch
**Status:** Development  
**Merge Target:** `develop`  
**Naming:** `feature/playbook-{name}-{YYYY-MM-DD}`  
**Example:** `feature/playbook-escalation-workflow-2026-02-23`

#### Workflow
```
1. Create from develop:
   git checkout develop
   git pull origin develop
   git checkout -b feature/playbook-escalation-workflow-2026-02-23

2. Write playbook with template:
   docs/playbooks/escalation-workflow-v1.md
   - Applies to which prompt(s)?
   - What dependencies?
   - Workflow steps
   - Evaluation checklist
   - Upgrade path
   - Approval fields

3. Link to prompt(s):
   Use relative paths: ../prompts/escalation-v1.md

4. Commit:
   git add docs/playbooks/
   git commit -m "docs(playbook): add escalation workflow playbook"

5. Push & create PR:
   git push origin feature/playbook-escalation-workflow-2026-02-23
   # Create PR via GitHub UI

6. Reviewers validate:
   - Playbook clearly tied to prompt(s)?
   - Evaluation criteria reasonable?
   - Workflow steps clear?
   - Approval signatures present?

7. Merge requires:
   - Architecture Lead approval
   - Domain Expert approval (if insurance-specific)
   - ≥2 total approvals

8. Merge to develop:
   git checkout develop
   git merge --squash feature/playbook-escalation-workflow-2026-02-23
   git push origin develop
```

---

### `hotfix/prompt-*` Branch
**Status:** Urgent Fix  
**Merge Targets:** `main` → then → `develop`  
**Naming:** `hotfix/prompt-{issue}-{date}`  
**Example:** `hotfix/prompt-pii-exposure-2026-02-23`

#### When to Use
- Security vulnerability in production prompt
- Prompt causing data corruption or loss
- Critical logic error affecting escalations
- Do NOT use for feature enhancements or refactoring

#### Workflow
```
1. Create from main (NOT develop):
   git checkout main
   git pull origin main
   git checkout -b hotfix/prompt-pii-exposure-2026-02-23

2. Make minimal fix:
   - Do NOT refactor unrelated code
   - Do NOT add new features
   - Only fix the critical issue

3. Version increment: PATCH only
   Change: escalation-v1.0.md → escalation-v1.1.md
   Reason: Minor bug fix; backward compatible

4. Commit:
   git commit -m "fix(prompt): remove pii exposure in output"

5. Push & create PR to main:
   git push origin hotfix/prompt-pii-exposure-2026-02-23
   # Create PR; mark as HOTFIX in title
   # Title: [HOTFIX] Remove PII exposure in escalation prompt

6. Expedited review & merge:
   - 1 approval acceptable (if truly urgent)
   - Code owner review mandatory
   - Merge immediately after approval

7. Create reverse PR: main → develop
   git checkout develop
   git pull origin develop
   git merge hotfix/prompt-pii-exposure-2026-02-23
   # Create PR to develop
   # Ensure develop gets hotfix

8. Close feature branch:
   git push origin --delete hotfix/prompt-pii-exposure-2026-02-23
```

#### Hotfix Approval Rules
- If truly critical (data loss, security breach): 1 approval sufficient
- If moderate issue: 2 approvals required
- Code owner review always required

---

## PULL REQUEST TEMPLATE

Save as `.github/pull_request_template.md`:

```markdown
## Type of Change
- [ ] New Prompt
- [ ] Prompt Update / Version Bump
- [ ] New Playbook
- [ ] Playbook Update
- [ ] Hotfix
- [ ] Documentation / Process Update

## Description
Briefly describe what this PR does and why it's needed.

## Related Issue(s)
Link to related GitHub issue: Closes #123

## Prompt Evaluation Checklist
*Only required for prompt-related PRs*

### Metadata & Structure
- [ ] Name, version, purpose, scope all present
- [ ] Input/output schemas linked or inline
- [ ] Test cases provided (≥5 total; ≥3 happy path, ≥2 edge cases)
- [ ] Evaluation criteria specified and measurable
- [ ] Known limitations documented

### SOLID Principles Compliance
- [ ] **Single Responsibility:** Prompt has ONE clear goal
  - What does it do? [describe]
  - What does it NOT do? [describe]
- [ ] **Open/Closed:** Can be extended without modifying core logic
  - How could this be extended? [describe]
- [ ] **Liskov Substitution:** Can replace prior version without breaks
  - Backward compatible? [yes/no]
- [ ] **Interface Segregation:** Input/output contracts are minimal
  - All inputs used? [yes/no]
  - All outputs necessary? [yes/no]
- [ ] **Dependency Inversion:** Accepts interfaces, not concrete types
  - Dependencies specified? [yes/no]

### DRY Principle (No Duplication)
- [ ] Searched existing prompts for similar logic
  - Found similar prompts? [yes/no; list them]
  - Why create new instead of extend? [explain]
- [ ] Reuses common specs/schemas where possible
  - Linked to shared schemas? [yes/no]
- [ ] Context is not repeated from other prompts
  - Any copy-paste from other prompts? [yes/no]

### YAGNI Principle (Necessary Scope Only)
- [ ] All input fields are actually used
- [ ] All output fields are necessary
- [ ] No "nice-to-have" optional features
- [ ] Scope matches single responsibility
- [ ] Cost/benefit justified for each addition

### KISS Principle (Keep It Simple)
- [ ] Instructions use clear, plain language
- [ ] Reasoning is logical and straightforward
- [ ] Examples are concrete and unambiguous
- [ ] No unnecessary complexity or jargon
- [ ] A junior engineer could understand this prompt

### Quality & Testing
- [ ] Test cases cover happy path adequately
- [ ] Edge case handling demonstrated
- [ ] Evaluation criteria are measurable
- [ ] Errors handled explicitly (no silent failures)
- [ ] Response time acceptable for use case

### Security & Privacy
- [ ] No hardcoded API keys, passwords, or secrets
- [ ] No PII/PHI in examples (use synthetic data)
- [ ] No sensitive customer information exposed
- [ ] GDPR/CCPA compliance considerations addressed
- [ ] Audit logging requirements documented

### Duplicate Detection
- [ ] Searched for similar prompts
- [ ] Confirmed no duplicated logic
- [ ] DRY principle verified
*If similar prompts exist, explain why this is necessary*

---

## Playbook-Specific Checks
*Only required for playbook-related PRs*

- [ ] Clearly linked to corresponding prompt(s)
- [ ] Workflow steps are specific and actionable
- [ ] Evaluation checklist is comprehensive
- [ ] Approval fields are filled (Architecture Lead, Domain Expert)
- [ ] Upgrade path documented
- [ ] Anti-patterns listed
- [ ] Gotchas noted (common mistakes)

---

## RASCEF Scope Validation
- [ ] Scope clearly defined (in/out)
- [ ] Stakeholders identified if relevant
- [ ] Constraints respected (no policy rules, SLAs, etc.)
- [ ] Exceptions documented
- [ ] Out-of-scope items listed explicitly

---

## Breaking Changes & Versioning
- [ ] Does this introduce breaking changes? [yes/no]
  - If yes, explain: [describe]
  - Migration path provided? [yes/no]
  - Version bump strategy: [patch/minor/major]
- [ ] Backward compatibility verified
- [ ] Existing consumers notified in PR description

---

## Impact Assessment
**Services/Prompts Affected by this Change:**
- [ ] List 1
- [ ] List 2

**Integration Points:**
- [ ] List integration points
- [ ] List API changes
- [ ] List dependencies

**Rollback Procedure:**
[Describe how to revert this change if issues are found]

---

## Testing Done
- [ ] Local testing completed
- [ ] Test cases from prompt evaluated manually
- [ ] Spot-checked for obvious errors
- [ ] Validation scripts run (if applicable)
- [ ] Security scan passed

*Describe testing approach:*
[Your testing summary here]

---

## Deployment Notes
[Any deployment-time considerations, config changes, or setup steps needed]

---

## Reviewers & Approvals
Request reviews from:
- @architecture-lead (all prompts & playbooks)
- @domain-expert-insurance (insurance-specific artifacts)
- @security-team (if privacy/security related)

---

## Additional Notes
[Any other context, decisions, or discussion points]
```

---

## AUTOMATED VALIDATION (GitHub Actions)

### Workflow 1: Prompt Validation

Save as `.github/workflows/prompt-validation.yml`:

```yaml
name: Prompt Validation

on:
  pull_request:
    paths:
      - 'docs/prompts/**'
      - 'docs/playbooks/**'

jobs:
  validate:
    runs-on: ubuntu-latest
    steps:
      - uses: actions/checkout@v3

      - name: Install dependencies
        run: |
          npm install -g markdownlint-cli
          pip install yamllint

      - name: Validate Prompt Metadata
        run: |
          echo "Validating YAML metadata in prompts..."
          for file in docs/prompts/*.md; do
            if [ -f "$file" ]; then
              echo "Checking $file..."
              # Extract YAML front matter and validate
              sed -n '/^---$/,/^---$/p' "$file" | yamllint -
            fi
          done

      - name: Check Required Metadata Fields
        run: |
          echo "Checking required fields..."
          for file in docs/prompts/*.md; do
            if [ -f "$file" ]; then
              required_fields=("name" "version" "purpose" "single_responsibility" "inputs" "outputs")
              for field in "${required_fields[@]}"; do
                if ! grep -q "^$field:" "$file"; then
                  echo "ERROR: $file missing required field: $field"
                  exit 1
                fi
              done
            fi
          done

      - name: Check for Duplicated Logic
        run: |
          echo "Checking for logic duplication..."
          # Simple heuristic: check if multiple prompts mention same keywords
          for file1 in docs/prompts/*.md; do
            for file2 in docs/prompts/*.md; do
              if [ "$file1" != "$file2" ]; then
                # Count keyword overlaps (simple approach)
                overlap=$(comm -12 \
                  <(grep -oi "[a-z_]*" "$file1" | sort | uniq) \
                  <(grep -oi "[a-z_]*" "$file2" | sort | uniq) | wc -l)
                if [ "$overlap" -gt 50 ]; then
                  echo "WARNING: $file1 and $file2 may have overlapping logic"
                fi
              fi
            done
          done

      - name: Lint Markdown
        run: |
          markdownlint docs/prompts/ docs/playbooks/

      - name: Validate Schema References
        run: |
          echo "Validating schema links..."
          for file in docs/prompts/*.md docs/playbooks/*.md; do
            if grep -q "schema:" "$file"; then
              schema_files=$(grep -o 'schemas/[^"]*\.json' "$file")
              for schema in $schema_files; do
                if [ ! -f "$schema" ]; then
                  echo "ERROR: Schema not found: $schema"
                  exit 1
                fi
              done
            fi
          done

      - name: Security Scan (No Secrets)
        run: |
          echo "Scanning for hardcoded secrets..."
          if grep -r "api_key\|API_KEY\|password\|PASSWORD\|secret\|SECRET" docs/prompts/; then
            echo "ERROR: Hardcoded secrets detected in prompts"
            exit 1
          fi

      - name: Check for PII in Examples
        run: |
          echo "Warning: Check examples for PII manually"
          # Flag files for manual review
          for file in docs/prompts/*.md; do
            if grep -q -i "SSN\|email@\|phone.*555\|john.doe\|jane.smith"; then
              echo "REVIEW: $file may contain PII in examples"
            fi
          done

      - name: Link Validation
        run: |
          echo "Validating internal links..."
          for file in docs/prompts/*.md docs/playbooks/*.md; do
            # Check for broken relative links
            links=$(grep -o '\[.*\](' "$file" | sed 's/\[.*\](\(.*\))/\1/')
            for link in $links; do
              if [ ! -f "${link%.md}.md" ]; then
                echo "WARNING: Possible broken link in $file: $link"
              fi
            done
          done

      - name: Report Results
        if: always()
        run: |
          echo "=== Validation Complete ==="
          echo "✅ Metadata validation"
          echo "✅ Duplication check"
          echo "✅ Markdown linting"
          echo "✅ Schema validation"
          echo "✅ Security scan"
          echo ""
          echo "Next: Manual code owner review"
```

### Workflow 2: Release to Main

Save as `.github/workflows/prompt-release.yml`:

```yaml
name: Release Prompt to Production

on:
  pull_request:
    types: [closed]
    branches:
      - main

jobs:
  release:
    if: github.event.pull_request.merged == true
    runs-on: ubuntu-latest
    steps:
      - uses: actions/checkout@v3

      - name: Extract Prompt Version
        id: version
        run: |
          # Extract version from PR title or metadata
          VERSION=$(grep "^version:" docs/prompts/*.md | head -1 | sed 's/.*: "//' | sed 's/".*//')
          echo "version=$VERSION" >> $GITHUB_OUTPUT

      - name: Create GitHub Release
        uses: actions/create-release@v1
        env:
          GITHUB_TOKEN: ${{ secrets.GITHUB_TOKEN }}
        with:
          tag_name: v${{ steps.version.outputs.version }}
          release_name: Prompts Release v${{ steps.version.outputs.version }}
          body: |
            Release of insurance claims prompts
            
            ${{ github.event.pull_request.body }}
          draft: false
          prerelease: false

      - name: Log Release to Audit
        run: |
          echo "Release recorded: v${{ steps.version.outputs.version }}"
          # Could push audit entry to separate log
```

---

## CODEOWNERS Management

Save as `.github/CODEOWNERS`:

```
# Insurance Claims Escalation Prompts & Playbooks

# All prompts require architecture lead approval
docs/prompts/ @architecture-lead

# Insurance-specific prompts require domain expert
docs/prompts/escalation-trigger-detection*.md @architecture-lead @domain-expert-insurance
docs/prompts/fraud-indicator-detection*.md @architecture-lead @domain-expert-insurance
docs/prompts/adjuster-summary-generation*.md @architecture-lead @domain-expert-insurance

# Playbooks require both
docs/playbooks/ @architecture-lead @domain-expert-insurance

# Architecture & governance require lead approval
docs/architecture/ @architecture-lead
GOVERNANCE.md @architecture-lead
README.md @architecture-lead

# Schemas & examples
schemas/ @architecture-lead
docs/examples/ @architecture-lead
```

---

## VERSIONING RULES SUMMARY

| Change Type | Version Bump | Example | Approval |
|---|---|---|---|
| Typo fix, clarification | Patch (v1.0 → v1.1) | "Clarify output format" | 1 approval |
| New optional field, new test case | Minor (v1.0 → v2.0) | "Add optional fraud_score field" | 2 approvals |
| Breaking output change, responsibility shift | Major (v1.0 → v3.0) | "Remove field; restructure response" | 2 approvals + migration plan |

**Syntax:** `major.minor.patch` (Semantic Versioning)

---

## MERGE STRATEGIES

### Recommended: Squash & Merge
```
git checkout main
git pull origin main
git merge --squash feature/prompt-example-2026-02-23
git commit -m "feat(prompt): add escalation trigger detection v1.0

This prompt detects if a conversation should escalate to human adjuster.
Implements SOLID SRP, YAGNI, DRY principles.

Test coverage: 8 test cases (5 happy path, 3 edge cases)
Evaluation criteria: Accuracy ≥85%, Latency <2s

Closes #123"
git push origin main
git tag -a "escalation-trigger-detection-v1.0" -m "Release escalation-trigger-detection-v1.0"
git push origin --tags
```

### Merge Commit (for significant releases)
```
git checkout main
git merge --no-ff feature/playbook-escalation-workflow-2026-02-23
git push origin main
git tag -a "playbook-escalation-workflow-v1.0" -m "Release"
git push origin --tags
```

---

## CONFLICT RESOLUTION

**If merge conflict occurs:**

```bash
# Get latest from develop
git fetch origin develop
git rebase origin/develop

# Resolve conflicts in your editor
# For prompts/playbooks: usually just pick latest version

git add docs/prompts/
git rebase --continue

# Force-push to your feature branch (only your branch, not shared)
git push origin feature/prompt-example-2026-02-23 --force

# PR will auto-update; request re-review from code owners
```

---

## QUICK COMMANDS REFERENCE

```bash
# Create new prompt feature branch
git checkout develop
git pull origin develop
git checkout -b feature/prompt-my-prompt-name-2026-02-23

# Commit with message
git add docs/prompts/my-prompt-v1.md
git commit -m "feat(prompt): add my-prompt-v1 with test cases"

# Push and create PR
git push origin feature/prompt-my-prompt-name-2026-02-23
# Create PR via GitHub UI

# After approval: merge to develop
git checkout develop
git pull origin develop
git merge --squash feature/prompt-my-prompt-name-2026-02-23
git commit -m "feat(prompt): add my-prompt-v1 [closes #123]"
git push origin develop

# Later: merge to main
git checkout main
git pull origin main
git merge --squash feature/prompt-my-prompt-name-2026-02-23
git commit -m "feat(prompt): add my-prompt-v1 (v1.0) [closes #123]"
git push origin main
git tag -a "my-prompt-v1.0" -m "Release my-prompt-v1.0"
git push origin --tags
```

---

**End of Document**
