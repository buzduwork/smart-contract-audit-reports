# Security Audit Report: [Project Name]

## Overview

| Field | Value |
|---|---|
| Project | [Project Name] |
| Repository | [Repository URL or "Provided for audit"] |
| Commit | [7-char commit hash] |
| Auditor | buzduwork |
| Date | [YYYY-MM-DD] |
| Language | Solidity [version] |
| Methods | Manual review, static analysis |

## Scope

| File | Lines | Description |
|---|---|---|
| `contracts/[Contract].sol` | [N] | [Brief description] |

## Summary of Findings

| ID | Title | Severity | Status |
|---|---|---|---|
| [X]-01 | [Title] | [Critical/High/Medium/Low/Info] | Open |

## Detailed Findings

---

### [X]-01: [Title]

**Severity:** [Critical / High / Medium / Low / Informational]

**Location:** `[File]#L[start]-L[end]`

**Description:**

[Detailed explanation of the vulnerability, including the affected code pattern and why it is problematic.]

```solidity
// Affected code snippet
```

**Impact:**

[What can go wrong? Who is affected? What is the worst-case scenario?]

**Proof of Concept:**

[Step-by-step attack scenario or code demonstrating the exploit.]

1. Step one
2. Step two
3. Step three

**Recommendation:**

[How to fix the issue, including a corrected code snippet.]

```solidity
// Fixed code
```

---

## Methodology

1. **Initial review** -- understand business logic and architecture
2. **Line-by-line analysis** -- manual review of every function and state transition
3. **Attack surface mapping** -- identify entry points and trust boundaries
4. **Vulnerability testing** -- check common vulnerability classes (reentrancy, access control, arithmetic, front-running)
5. **Report writing** -- document findings with severity ratings, impact analysis, and remediation guidance

## Severity Classification

| Level | Label | Description |
|---|---|---|
| Critical / High | Direct loss of funds or complete protocol compromise |
| Medium | Conditional loss of funds, griefing, or significant functionality break |
| Low | Minor issues, best practice violations, gas optimizations |
| Informational | Suggestions, code quality improvements |

## Disclaimer

This audit does not guarantee the absence of vulnerabilities. It represents a time-bounded best-effort review of the contract source code. The auditor makes no representations or warranties regarding the security of the code and is not liable for any losses resulting from the use of this code.
