# Rails Compliance Reporting

A compliance-grade reporting system demonstrating write-time authorization, immutable audit trails, and domain-first architecture.

## Problem Statement

Organizations subject to regulatory compliance (healthcare, finance, legal) require reporting systems where:

1. **Authorization is provable** — Access decisions must occur before data persistence, not after
2. **Audit trails are immutable** — Every action must be logged per-organization for independent compliance review
3. **Multi-tenancy is explicit** — Reports spanning multiple organizations must satisfy authorization for all parties

This system models a report that can belong to multiple organizations simultaneously (e.g., a compliance report shared between a parent company and its subsidiaries). Each organization maintains its own audit trail, enabling independent regulatory review.

## Domain Design Rationale

### Why ReportOwnership as a First-Class Model

A report belonging to multiple organizations could be modeled with a simple join table. Instead, `ReportOwnership` is a domain concept because:

- It captures the **relationship itself** as auditable (when was org X given access?)
- It enables per-organization authorization checks without N+1 policy queries
- It allows future extension (ownership roles, delegation dates, compliance attestations)

### Why No User-Report Direct Association

Users don't "own" reports — organizations do. A user's ability to act on a report derives entirely from their organizational memberships. This prevents:

- Orphaned reports when users leave
- Ambiguous ownership in multi-org scenarios
- Authorization logic split between user-level and org-level checks

### Model Relationships

```
User ──┬── Membership ──┬── Organization
       │                │
       │                └── ReportOwnership ── Report
       │                │
       └────────────────┴── AuditLog
```

## Authorization Strategy

### Write-Time Enforcement

Authorization happens **before** any database transaction begins:

```ruby
# In CreateReport
def call
  authorize!              # Raises before transaction

  ApplicationRecord.transaction do
    persist_report
    create_ownerships
    fan_out_audit_logs
  end
end
```

This ordering is non-negotiable for compliance. A failed authorization must never leave partial state.

### Policy Design

Policies answer a single question: "Can this user perform this action on this resource?"

```ruby
ReportPolicy.new(user, report, organizations: target_orgs).create?
```

The policy requires explicit organization context because a user might have access to *some* but not *all* target organizations. Partial authorization is treated as full denial.

### Failure Modes

| Scenario | Behavior |
|----------|----------|
| User lacks access to one of N organizations | `AuthorizationError` raised, no writes occur |
| User's membership revoked mid-request | Transaction isolation prevents race condition |
| Invalid organization ID provided | Validation fails before authorization runs |

## Audit Fan-Out Reasoning

### Why Per-Organization Audit Logs

Compliance audits are organization-scoped. When a regulator reviews Organization A, they should see:

- Only audit logs for Organization A
- Complete history without joins to other organizations' data
- Records that Organization A can independently retain per their policy

A single audit log with `organization_ids: [1, 2, 3]` would require:
- Cross-organization queries during audit
- Complex retention policies (what if orgs have different retention periods?)
- Privacy concerns (org A's auditor sees org B's involvement)

### Immutability Enforcement

Audit logs enforce immutability at multiple levels:

1. **Model level**: `readonly!` after create, no `update`/`destroy` methods
2. **Database level**: No UPDATE/DELETE triggers (optional, see migrations)
3. **Application level**: No audit log endpoints accept PUT/PATCH/DELETE

## Trade-Offs Made Intentionally

### Denormalized Actor Information in Audit Logs

Audit logs store `actor_email` alongside `actor_id`. This violates normalization but:

- Preserves audit accuracy if user email changes
- Enables audit queries without user table joins
- Matches compliance expectation that logs are self-contained

### No Soft Deletes on Reports

Reports use hard deletes with audit logging rather than soft deletes because:

- Soft deletes complicate "current state" queries
- Compliance requires knowing *that* deletion occurred, not preserving deleted content
- Retention requirements are met by audit logs, not report preservation

### Synchronous Audit Logging

Audit logs are written synchronously within the transaction rather than async. This:

- **Guarantees** audit record exists if report exists
- Accepts ~2-3ms overhead per organization
- Avoids eventual consistency concerns in compliance context

For high-throughput scenarios, consider: transaction-local queue flushed on commit.

### No Service Layer Abstraction

Operations like `CreateReport` are not wrapped in a generic "service" pattern. Each operation:

- Has explicit inputs and outputs
- Raises domain-specific errors
- Is testable in isolation

Generic `ServiceObject` base classes add indirection without value here.

## Failure Scenarios Considered

### 1. Partial Organization Access

User attempts to create report for orgs [1, 2, 3] but only has membership in [1, 2].

**Result**: `AuthorizationError` raised with message indicating which organizations failed. No database writes.

### 2. Organization Removed Mid-Operation

User's membership in org 2 is revoked by admin while request is processing.

**Result**: Transaction isolation (READ COMMITTED) means authorization check sees membership state at check time. If revocation commits first, authorization fails. If operation commits first, audit log reflects valid authorization at time of action.

### 3. Audit Log Write Failure

Database constraint violation or disk full prevents audit log creation.

**Result**: Entire transaction rolls back. Report is not created. This is correct — an unaudited action must not persist.

### 4. Duplicate Report Submission

User submits same report twice due to network retry.

**Result**: No idempotency key in this design. Consider adding `client_request_id` unique constraint if client retry is expected.

## Full-Text Search

PostgreSQL `tsvector` indexes ActionText content. Search operates on the `action_text_rich_texts` table with a GIN index.

```ruby
Report.search("compliance violation")
```

Trade-off: ActionText stores content in a separate table, requiring a join. For search-heavy workloads, consider denormalizing searchable content into reports table.

## Directory Structure

```
app/
├── domains/
│   ├── reports/
│   │   ├── report.rb
│   │   ├── report_ownership.rb
│   │   ├── report_policy.rb
│   │   ├── create_report.rb
│   │   ├── update_report.rb
│   │   └── delete_report.rb
│   ├── organizations/
│   │   ├── organization.rb
│   │   └── membership.rb
│   ├── users/
│   │   └── user.rb
│   └── audits/
│       ├── audit_log.rb
│       └── audit_logger.rb
├── controllers/
│   └── reports_controller.rb
└── errors/
    └── domain_errors.rb
```
