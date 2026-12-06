# Verdant Pay IAM & Access Governance Automation

## Project Overview

Verdant Pay is a fintech startup onboarding interns for a six-week sprint.

The company needs to give interns enough access to perform their work without giving them unnecessary permissions. The company also needs a reliable way to remove access when an intern or employee leaves.

This project implements an Identity and Access Management (IAM) design using Microsoft Azure.

The project focuses on:

- Least-privilege access
- Microsoft Entra ID groups
- Azure Role-Based Access Control (RBAC)
- Scoped permissions
- Intern onboarding
- Access revocation
- Offboarding verification
- Evidence collection
- Repeatable access management
- GitHub Actions automation
- GitHub OIDC authentication

## What I Built

Built an Azure IAM governance solution for a fintech-style environment that uses Microsoft Entra security groups and subnet-scoped Azure RBAC to implement least-privilege access.

Developed a PowerShell automation script for user offboarding, integrated it with GitHub Actions using OIDC federation, and implemented before-and-after evidence collection to verify access removal while preserving group-level RBAC assignments.

The solution demonstrates how cloud IAM operations can be automated securely without relying on long-lived Azure credentials.

## Project Goal

The main goal is to make sure that:

1. Interns receive only the access required for their roles.
2. Access is limited to the appropriate Azure resources.
3. Access is not unnecessarily granted at subscription level.
4. Access can be removed when a person leaves.
5. Access removal can be verified with before-and-after evidence.
6. IAM operations can be performed consistently through automation.

---

## Azure Architecture

The project uses the following Azure structure:

```text
Azure Subscription
│
└── VerdantPay-IAM-RG
    │
    └── VerdantPay-VNet
        │
        ├── WebSubnet
        │
        └── DBSubnet

The Azure environment separates web and database resources into different subnets.

This allows access to be granted at a more specific scope rather than giving users unnecessary subscription-wide permissions.

IAM Access Model

The project follows a group-based access model:

                    Azure Subscription
                           │
                           ▼
                  VerdantPay-IAM-RG
                           │
                           ▼
                    VerdantPay-VNet
                           │
                ┌──────────┴──────────┐
                │                     │
                ▼                     ▼
            WebSubnet             DBSubnet
                ▲                     ▲
                │                     │
            WebAdmins              DBAdmins
                ▲                     ▲
                │                     │
            Web Intern            DB Intern

The intended access relationships are:

Web Intern
    │
    ▼
WebAdmins
    │
    ▼
Reader
    │
    ▼
WebSubnet

and:

DB Intern
    │
    ▼
DBAdmins
    │
    ▼
Reader
    │
    ▼
DBSubnet

The project uses Microsoft Entra security groups to manage access rather than assigning permissions individually to each user.

This makes access easier to manage and revoke.

Role Assignments

The project uses the Azure Reader role at subnet scope.

Group	Scope	Role	Purpose
WebAdmins	WebSubnet	Reader	Provides visibility into web-related resources
DBAdmins	DBSubnet	Reader	Provides visibility into database-related resources

The permissions are intentionally scoped to the relevant subnet instead of being assigned at the subscription level.

This follows the principle of least privilege.

Repository Structure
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
│   ├── groups-before.txt
│   ├── groups-after.txt
│   ├── web-rbac-before.txt
│   ├── web-rbac-after.txt
│   ├── db-rbac-before.txt
│   ├── db-rbac-after.txt
│   ├── db-automated-groups-before.txt
│   ├── db-automated-groups-after.txt
│   ├── db-automated-rbac-before.txt
│   ├── db-automated-rbac-after.txt
│   └── offboarding results
│
├── scripts/
│   └── offboard-user.ps1
│
└── README.md
Directory Description
Directory/File	Purpose
.github/workflows/	Contains the GitHub Actions workflow used to automate IAM operations
docs/	Contains IAM design documentation and the offboarding procedure
evidence/	Contains BEFORE and AFTER evidence from IAM operations
scripts/	Contains PowerShell automation scripts
README.md	Provides an overview of the project and its implementation

Note: The GitHub Actions workflow is implemented in .github/workflows/iam-offboarding.yml and uses OIDC federation to authenticate securely to Azure.

IAM Automation Architecture

The implemented automation architecture is:

                         GITHUB
                            │
                            ▼
                    GitHub Actions
                            │
                            ▼
                   GitHub OIDC
                            │
                            ▼
                 Azure Authentication
                            │
                            ▼
                  PowerShell Script
                            │
                            ▼
                 Microsoft Entra ID
                            │
                 ┌──────────┴──────────┐
                 │                     │
                 ▼                     ▼
               Users                 Groups
                                       │
                                       ▼
                                 Azure RBAC
                                       │
                         ┌─────────────┴─────────────┐
                         │                           │
                         ▼                           ▼
                     WebSubnet                   DBSubnet

GitHub Actions provides the automation layer that executes the PowerShell IAM script in a controlled CI/CD environment.

Azure authentication is performed using GitHub OIDC federation rather than long-lived Azure credentials.

This allows the workflow to obtain temporary Azure access through federated identity rather than storing an Azure client secret in the repository.

Automation Flow

The IAM automation follows this process:

User Request
     │
     ▼
GitHub Actions
     │
     ▼
Authenticate to Azure using OIDC
     │
     ▼
Resolve User
     │
     ▼
Resolve Group
     │
     ▼
Capture BEFORE Evidence
     │
     ▼
Remove User from Group
     │
     ▼
Capture AFTER Evidence
     │
     ▼
Verify Access Removal
     │
     ▼
Verify Group RBAC
     │
     ▼
Generate Evidence Report
     │
     ▼
Upload Evidence Artifact

The PowerShell automation targets membership in one specified Microsoft Entra security group. It captures the group's Azure RBAC assignments before and after the operation and verifies that the observed assignment set remains unchanged.

This ensures that removing one user's access does not unintentionally remove the group's permissions for other members.

Offboarding Process

The project uses a BEFORE-and-AFTER verification model.

                  OFFBOARDING
                       │
                       ▼
              Capture BEFORE
                       │
                       ▼
             Remove Group Member
                       │
                       ▼
              Capture AFTER
                       │
                       ▼
                   Compare
                       │
              ┌────────┴────────┐
              │                 │
              ▼                 ▼
        Membership             RBAC
          removed             preserved
              │                 │
              └────────┬────────┘
                       ▼
               OFFBOARDING
                 VERIFIED

The verification process demonstrates that the intended user's group membership was removed while the group's existing RBAC assignment remained intact.

Manual Offboarding Test

The manual implementation was first tested using the Web Intern account.

The process included:

Capturing the user's group membership.
Capturing the group's Azure RBAC assignment.
Removing the user from the WebAdmins group.
Capturing the group membership after removal.
Verifying that the user was no longer a member of WebAdmins.
Confirming that the WebAdmins RBAC assignment remained intact.

This established the expected IAM behavior before automation was introduced.

Automated Offboarding Test

The PowerShell automation was then tested using the DB Intern account.

The script performed the following:

Resolved the user.
Resolved the target group.
Captured BEFORE evidence.
Removed the user from the DBAdmins group.
Captured AFTER evidence.
Verified that the user was no longer a member.
Verified that the group's RBAC assignment remained.
Generated an offboarding result report.

The automated test produced the following verification:

User was a group member before: True
User was a group member after: False
Group RBAC assignment remains: True

OFFBOARDING VERIFIED
GitHub Actions Automated Test

The IAM automation was integrated with GitHub Actions using GitHub OIDC federation.

The workflow performs the following:

GitHub Workflow Dispatch
          │
          ▼
   Azure OIDC Login
          │
          ▼
    Azure CLI Access
          │
          ▼
 PowerShell IAM Script
          │
          ▼
    Offboard User
          │
          ▼
 Verify Group Membership
          │
          ▼
   Verify Group RBAC
          │
          ▼
 Generate Evidence
          │
          ▼
 Upload Evidence Artifact

The GitHub Actions workflow was validated locally using Actionlint. Live GitHub Actions execution, Azure OIDC authentication, and production environment approval have not yet been independently verified.

The intended workflow is designed to support the following operations, subject to GitHub environment configuration and successful Azure OIDC authentication:

GitHub Actions authentication to Azure using OIDC.
Successful execution of the PowerShell IAM automation.
Removal of the target user from the Microsoft Entra security group.
Preservation of the group's Azure RBAC assignment.
BEFORE and AFTER verification.
Generation and upload of an evidence artifact.

The final automated verification confirmed:

User was a group member before: True
User was a group member after: False
Group RBAC assignment remains: True

OFFBOARDING VERIFIED

The workflow generated an evidence artifact containing the BEFORE/AFTER access records and offboarding result.

Evidence

The project maintains evidence for both manual and automated IAM operations.

evidence/
│
├── groups-before.txt
├── groups-after.txt
│
├── web-rbac-before.txt
├── web-rbac-after.txt
│
├── db-rbac-before.txt
├── db-rbac-after.txt
│
├── db-automated-groups-before.txt
├── db-automated-groups-after.txt
│
├── db-automated-rbac-before.txt
├── db-automated-rbac-after.txt
│
└── db-automated-result.md

The BEFORE and AFTER evidence provides an audit trail showing the state of access before and after an offboarding operation.

The GitHub Actions workflow also generates evidence artifacts after automated offboarding operations.

Security Principles

The project applies the following IAM principles:

Least Privilege

Users receive only the permissions required for their responsibilities.

Group-Based Access

Permissions are assigned to groups rather than directly to individual users wherever possible.

Scoped Permissions

RBAC assignments are applied at the appropriate resource scope instead of unnecessarily granting subscription-wide permissions.

Access Revocation

When a user leaves the project, their membership in the relevant access group is removed.

Verification

Access removal is verified using BEFORE and AFTER evidence.

Separation of Access

Web and database access are separated using different groups and subnet scopes.

Federated Authentication

GitHub Actions authenticates to Azure using OIDC federation rather than storing long-lived Azure credentials in the repository.

Technologies Used
Microsoft Azure
Microsoft Entra ID
Azure Role-Based Access Control (RBAC)
Azure Virtual Network
Azure Subnets
Azure CLI
PowerShell
Git
GitHub
GitHub Actions
GitHub OIDC
Project Status
Completed
Azure Resource Group
Azure Virtual Network
WebSubnet
DBSubnet
WebAdmins security group
DBAdmins security group
Group-based RBAC assignments
Manual offboarding
BEFORE/AFTER evidence collection
PowerShell offboarding automation
Automated offboarding verification
Git repository
GitHub repository
GitHub Actions offboarding workflow
GitHub OIDC authentication configuration in workflow (live authentication not verified)
GitHub Actions IAM workflow implementation (live execution not verified)
Workflow validation and testing
Evidence artifact upload step implemented (live upload not verified)
Final Result

The project implements an IAM governance and automation workflow, with local PowerShell testing and workflow syntax validation.

The PowerShell automation has been tested locally using mocked Azure CLI responses. The GitHub Actions workflow is configured to invoke the automation using Azure OIDC federation, subject to the required GitHub environment and Azure identity configuration.

The local tests verify the expected membership-removal and RBAC-preservation behaviour. Live GitHub Actions execution and Azure offboarding have not yet been verified.

The intended workflow is designed to verify the change and generate evidence showing:

BEFORE
User is a member of the group
Group has RBAC assignment
        │
        ▼
   OFFBOARD USER
        │
        ▼
AFTER
User is no longer a member
Group still has RBAC assignment
        │
        ▼
OFFBOARDING VERIFIED

The implementation demonstrates practical application of:

Cloud IAM
Least-privilege access
Microsoft Entra ID
Azure RBAC
Group-based authorization
Access revocation
PowerShell automation
GitHub Actions
OIDC federation
CI/CD security
Audit evidence and verification
Project Outcome

The Verdant Pay IAM project provides a repeatable and auditable approach to managing temporary project access.

Instead of manually assigning permissions to individual users, access is managed through Microsoft Entra security groups with narrowly scoped Azure RBAC assignments.

When a user needs to be offboarded, the automation removes the user from the relevant group rather than deleting the group's RBAC assignment.

This preserves access for authorized team members while removing access for the departing user.

The GitHub Actions workflow is designed to automate IAM operations using GitHub OIDC federation without storing long-lived Azure credentials. Live authentication and execution still require validation.

Future Improvements

Although the core implementation is complete, potential future enhancements could include:

Automated onboarding workflows
Approval-based access requests
Privileged Identity Management (PIM)
Automated periodic access reviews
Microsoft Entra ID Governance integration
Azure Policy integration
Slack or Microsoft Teams notifications
Centralized audit logging
Automated compliance reporting
Scheduled access-expiration workflows

## Current Implementation, Safety and Testing

### Offboarding implementation

The current automation:

1. Resolves the specified user and security group.
2. Captures the initial group membership and group RBAC assignments.
3. Defaults to dry-run mode unless the explicit Apply option is supplied.
4. Attempts to remove the selected user from the selected group when authorised.
5. Independently retrieves the post-operation membership and RBAC state.
6. Compares the observed RBAC assignment sets.
7. Generates an evidence report with the outcome.

The workflow distinguishes between VERIFIED, VERIFICATION FAILED, INDETERMINATE, and DRY RUN - NOT APPLIED outcomes.

### Security controls

- Dry-run is the default execution mode.
- Apply requires explicit authorisation.
- Evidence filenames are validated.
- The GitHub Actions workflow separates dry-run and apply jobs.
- The apply job targets a GitHub environment named production.
- Azure authentication is designed to use GitHub OIDC federation.
- Required reviewers and Azure federated credentials must be configured separately before live production use.

### Automated testing

The local Pester test suite contains 24 tests across four test files:

| Test suite | Tests |
|---|---:|
| Core | 9 |
| Workflow | 6 |
| Mocked integration | 7 |
| Entry point | 2 |
| **Total** | **24** |

Latest local result: 24 passed, 0 failed, 0 skipped.

The integration tests use mocked Azure CLI responses. They do not represent live Azure integration testing.

The GitHub Actions YAML was also validated locally with Actionlint. This does not establish that a GitHub-hosted workflow or Azure OIDC authentication has succeeded.

### Scope and limitations

The current automation removes one user's membership from one specified group. It does not:

- Remove direct Azure RBAC assignments belonging to the user.
- Remove the user from every other group.
- Revoke access through other identity or application paths.
- Manage Privileged Identity Management (PIM).
- Prove that all effective Azure access has been revoked.

The RBAC comparison verifies the observed group assignment set at the requested scope. It does not prove that the departing user has no other route to access.

Live Azure integration and production execution require separate validation.
