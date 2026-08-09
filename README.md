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

The PowerShell automation removes the user's membership from the specified Microsoft Entra security group while preserving the group's existing Azure RBAC assignment.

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

The GitHub Actions workflow was successfully tested end-to-end.

The successful workflow demonstrated:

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
GitHub OIDC authentication to Azure
Automated CI/CD-based IAM operation
Workflow validation and testing
Automated evidence artifact generation
Final Result

The project successfully demonstrates an end-to-end IAM governance and automation workflow.

A user can be removed from an access group through an automated GitHub Actions workflow while the group's existing Azure RBAC assignment remains intact.

The workflow verifies the change and generates evidence showing:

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

The GitHub Actions integration further demonstrates how IAM operations can be securely automated through CI/CD using federated identity and without storing long-lived Azure credentials.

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
