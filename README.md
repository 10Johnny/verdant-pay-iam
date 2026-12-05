# Verdant Pay IAM & Access Governance Automation

## Project Overview

Verdant Pay is a fintech-style environment onboarding interns for a six-week sprint. The project demonstrates how to manage temporary access using Microsoft Azure Identity and Access Management (IAM) principles.

The solution uses Microsoft Entra ID security groups and Azure Role-Based Access Control (RBAC) to implement group-based, scoped access.

It also includes a PowerShell offboarding workflow designed to remove a departing user's membership from a specified access group while verifying that the group's existing RBAC assignments remain unchanged at the supplied scope.

The project focuses on:

- Least-privilege access
- Microsoft Entra ID security groups
- Azure Role-Based Access Control (RBAC)
- Scoped permissions
- Group-based access management
- Access revocation
- Preflight validation
- Guarded execution
- Independent postcondition verification
- Evidence collection
- PowerShell automation
- GitHub Actions and OIDC integration

## Project Objectives

The objectives are to:

1. Assign users access through appropriate security groups.
2. Scope Azure permissions to the relevant resources.
3. Avoid unnecessary subscription-wide permissions.
4. Automate the removal of a departing user's group membership.
5. Verify the result independently after an attempted removal.
6. Preserve the group's existing RBAC assignments.
7. Produce evidence that supports audit and review.

## Original Azure IAM Architecture

The original project architecture used the following Azure resource hierarchy:

```text
Azure Subscription
       |
       v
VerdantPay-IAM-RG
       |
       v
VerdantPay-VNet
       |
       +------------------+
       |                  |
       v                  v
   WebSubnet           DBSubnet
```

The intended access model separated web and database access through different Microsoft Entra security groups.

```text
             Azure Subscription
                     |
                     v
              VerdantPay-IAM-RG
                     |
                     v
               VerdantPay-VNet
                     |
             +-------+-------+
             |               |
             v               v
          WebSubnet       DBSubnet
             ^               ^
             |               |
          WebAdmins        DBAdmins
             ^               ^
             |               |
         Web Intern       DB Intern
```

### Role Assignment Model

| Security Group | Intended Scope | Role | Purpose |
|---|---|---|---|
| WebAdmins | WebSubnet | Reader | Read-only visibility into web-related resources |
| DBAdmins | DBSubnet | Reader | Read-only visibility into database-related resources |

The intended model assigns permissions to groups rather than individual users.

This makes access management easier to maintain and allows individual membership changes without deleting the group's RBAC assignment.

**Infrastructure status:** The original Azure resource group and its resources have since been deleted. The architecture above documents the original design; it does not represent currently deployed Azure infrastructure.

## Offboarding Automation

The improved offboarding implementation is built with PowerShell and separated into reusable modules.

The main script is:

```text
scripts/offboard-user.ps1
```

The supporting modules are:

- `scripts/Offboarding.Core.psm1`
- `scripts/Offboarding.Workflow.psm1`

The implementation separates Azure CLI interaction, reusable helper functions and the offboarding workflow.

### Workflow safeguards

The automation includes:

1. **Preflight validation** — resolves the target user and group and retrieves the relevant membership and RBAC state.
2. **Guarded execution** — requires the `-Apply` switch before attempting membership removal.
3. **Idempotent handling** — handles a user who is already absent from the specified group without attempting another removal.
4. **Independent verification** — queries membership again after the removal attempt, including when the removal command reports an error.
5. **RBAC preservation check** — compares the group's before-and-after RBAC assignments at the supplied scope.
6. **Evidence generation** — records membership and RBAC snapshots and generates a Markdown result report.

### Automation flow

```text
             Start
               |
               v
        Preflight validation
               |
               v
       Resolve user and group
               |
               v
       Capture BEFORE state
               |
               v
         Is -Apply supplied?
          /           \
        No             Yes
        |               |
        v               v
   PREFLIGHT_ONLY   Attempt removal
                        |
                        v
                 Capture AFTER state
                        |
                        v
               Verify membership
                        |
                        v
                 Verify RBAC
                        |
                        v
                 Compare states
                        |
                        v
                 Final status
```

### Execution safeguards

The script uses four result statuses:

| Status | Meaning |
|---|---|
| `PREFLIGHT_ONLY` | Validation completed without attempting removal |
| `VERIFIED` | The target membership is absent and the group's RBAC assignments are verified as preserved |
| `FAILED` | Verification establishes that the intended outcome was not achieved |
| `INDETERMINATE` | Verification could not establish the final state reliably |

The workflow does not claim an atomic Azure transaction. It uses guarded execution and independent verification to improve reliability and make failures visible.

## Verification Scope and Limitations

The automation verifies:

- Membership of the specified user in the specified group.
- The group's RBAC assignments at the supplied Azure scope.
- Whether those assignments remain unchanged after the operation.

Removing a user from one group does not establish that all of the user's Azure access has been revoked. Other group memberships, direct role assignments and other access paths are outside the verification scope of this workflow.

The RBAC comparison also does not establish that every other authorization mechanism in Azure remains unchanged.

## Testing and Validation

### Pester tests

The implementation includes automated tests for the core helper functions and offboarding workflow.

Test files:

```text
tests/
├── Offboarding.Core.Tests.ps1
└── Offboarding.Workflow.Tests.ps1
```

The test coverage includes:

- Azure CLI invocation helpers.
- Identifier conversion and RBAC comparison.
- Preflight-only execution.
- Already-absent group membership.
- Successful membership removal.
- Removal command errors followed by independent verification.
- Membership verification failure.
- RBAC preservation failure.
- Verification failures resulting in an indeterminate status.

**Latest recorded Pester result:**

```text
Test files: 2
Tests passed: 18
Tests failed: 0
```

### Mocked end-to-end test

The main PowerShell script was also executed against a mocked Azure CLI executable.

The mock simulated user resolution, group resolution, membership queries, RBAC queries and membership removal. It used a temporary local state file rather than making changes to Azure.

Recorded result:

```text
OFFBOARDING RESULT: VERIFIED

Membership before: True
Membership after: False

RBAC verified: True
RBAC preserved: True
```

The mocked execution generated:

- Group membership before and after JSON snapshots.
- RBAC before and after JSON snapshots.
- A Markdown offboarding result report.

This validates the tested script execution path against the mock responses. It is not evidence of a live Azure offboarding operation.

## GitHub Actions and OIDC Integration

The repository includes a GitHub Actions workflow:

```text
.github/workflows/iam-offboarding.yml
```

The original project design integrated GitHub Actions with Azure authentication using OpenID Connect (OIDC) federation.

The intended architecture is:

```text
GitHub Repository
       |
       v
GitHub Actions
       |
       v
GitHub OIDC
       |
       v
Azure Authentication
       |
       v
Azure CLI
       |
       v
PowerShell Offboarding Script
       |
       v
Membership and RBAC Verification
       |
       v
Evidence Generation
```

OIDC federation is designed to allow GitHub Actions to obtain federated access to Azure without storing a long-lived Azure client secret in the repository.

The current mocked end-to-end test does not validate the live GitHub Actions workflow or its OIDC configuration. Those integrations should be independently revalidated before being described as currently operational.

## Repository Structure

```text
verdant-pay-iam/
│
├── .github/
│   └── workflows/
│       └── iam-offboarding.yml
│
├── docs/
│   ├── offboarding-checklist.md
│   └── role-matrix.md
│
├── evidence/
│   └── [historical and generated test evidence]
│
├── scripts/
│   ├── offboard-user.ps1
│   ├── Offboarding.Core.psm1
│   └── Offboarding.Workflow.psm1
│
├── tests/
│   ├── Offboarding.Core.Tests.ps1
│   └── Offboarding.Workflow.Tests.ps1
│
└── README.md
```

## Technologies Used

- Microsoft Azure
- Microsoft Entra ID
- Azure RBAC
- Azure Virtual Network
- Azure Subnets
- Azure CLI
- PowerShell 7
- Pester
- Git
- GitHub
- GitHub Actions
- GitHub OIDC

## Security Principles

### Least Privilege

Access is intended to be limited to the permissions required for each role.

### Group-Based Access

Permissions are assigned to security groups rather than directly to individual users wherever appropriate.

### Scoped Permissions

Azure RBAC assignments are intended to use the narrowest practical resource scope.

### Guarded Execution

The offboarding script does not attempt membership removal unless explicitly invoked with `-Apply`.

### Independent Verification

The script checks the resulting membership and compares the relevant RBAC assignments rather than relying solely on the removal command's response.

### Evidence and Auditability

Before-and-after snapshots and a Markdown report provide a record of the tested operation.

### Federated Authentication

The original GitHub Actions design uses OIDC federation rather than relying on long-lived client secrets.

## Current Project Status

| Component | Status |
|---|---|
| Original Azure IAM architecture | Implemented historically |
| Original Azure resource group and resources | Deleted |
| PowerShell core module | Implemented |
| PowerShell workflow module | Implemented |
| Guarded offboarding execution | Implemented |
| Independent membership verification | Implemented |
| RBAC preservation verification | Implemented |
| Pester automated tests | 18 passed, 0 failed |
| Mocked end-to-end execution | `VERIFIED` |
| Evidence generation | Tested with mock execution |
| GitHub Actions workflow | Present in repository; current operation requires independent validation |
| Live Azure deployment | Not currently deployed |

## Future Improvements

Potential enhancements include:

- Automated onboarding workflows.
- Approval-based access requests.
- Microsoft Entra Privileged Identity Management (PIM).
- Periodic access reviews.
- Scheduled access expiration.
- Centralized audit logging.
- Automated compliance reporting.
- Microsoft Teams notifications.
- Improved CI/CD validation and security controls.

## Project Outcome

The Verdant Pay IAM project demonstrates a group-based Azure access governance design and a guarded PowerShell offboarding workflow.

The improved automation validates the target user and group, captures the initial state, requires explicit authorization to attempt removal, independently verifies the resulting membership and checks that the group's RBAC assignments at the supplied scope remain unchanged.

The implementation also demonstrates automated testing, failure-state reporting and evidence generation using mocked Azure CLI responses.

Together, these capabilities provide a practical foundation for repeatable and auditable IAM operations.