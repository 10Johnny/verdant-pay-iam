\# Verdant Pay IAM \& Access Governance Automation



\## Project Overview



Verdant Pay is a fintech startup onboarding interns for a six-week sprint.



The company needs to give interns enough access to perform their work without giving them unnecessary permissions. The company also needs a reliable way to remove access when an intern or employee leaves.



This project implements an Identity and Access Management (IAM) design using Microsoft Azure.



The project focuses on:



\- Least-privilege access

\- Microsoft Entra ID groups

\- Azure Role-Based Access Control (RBAC)

\- Scoped permissions

\- Intern onboarding

\- Access revocation

\- Offboarding verification

\- Evidence collection

\- Repeatable access management



\## Project Goal



The main goal is to make sure that:



1\. Interns receive only the access required for their roles.

2\. Access is limited to the appropriate Azure resources.

3\. Access is not unnecessarily granted at subscription level.

4\. Access can be removed when a person leaves.

5\. Access removal can be verified with before-and-after evidence.



\---



\## Azure Architecture



The project uses the following Azure structure:



```text

Azure Subscription

│

└── VerdantPay-IAM-RG

&#x20;   │

&#x20;   └── VerdantPay-VNet

&#x20;       │

&#x20;       ├── WebSubnet

&#x20;       │

&#x20;       └── DBSubnet

```



The Azure environment separates web and database resources into different subnets.



This allows access to be granted at a more specific scope rather than giving users unnecessary subscription-wide permissions.



\---



\## IAM Access Model



The project follows a group-based access model:



```text

&#x20;                   Azure Subscription

&#x20;                          │

&#x20;                          ▼

&#x20;                 VerdantPay-IAM-RG

&#x20;                          │

&#x20;                          ▼

&#x20;                   VerdantPay-VNet

&#x20;                          │

&#x20;                ┌─────────┴─────────┐

&#x20;                │                   │

&#x20;                ▼                   ▼

&#x20;            WebSubnet           DBSubnet

&#x20;                ▲                   ▲

&#x20;                │                   │

&#x20;           WebAdmins             DBAdmins

&#x20;                ▲                   ▲

&#x20;                │                   │

&#x20;           Web Intern            DB Intern

```



The intended access relationships are:



```text

Web Intern

&#x20;   │

&#x20;   ▼

WebAdmins

&#x20;   │

&#x20;   ▼

Reader

&#x20;   │

&#x20;   ▼

WebSubnet

```



and:



```text

DB Intern

&#x20;   │

&#x20;   ▼

DBAdmins

&#x20;   │

&#x20;   ▼

Reader

&#x20;   │

&#x20;   ▼

DBSubnet

```



The project uses Microsoft Entra security groups to manage access rather than assigning permissions individually to each user.



This makes access easier to manage and revoke.



\---



\## Role Assignments



The project uses the Azure `Reader` role at subnet scope.



| Group | Scope | Role | Purpose |

|---|---|---|---|

| WebAdmins | WebSubnet | Reader | Provides visibility into web-related resources |

| DBAdmins | DBSubnet | Reader | Provides visibility into database-related resources |



The permissions are intentionally scoped to the relevant subnet instead of being assigned at the subscription level.



This follows the principle of least privilege.



\---



\## Repository Structure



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

```



\### Directory Description



| Directory/File | Purpose |

|---|---|

| `.github/workflows/` | Contains GitHub Actions workflows used to automate IAM operations |

| `docs/` | Contains IAM design documentation and the offboarding procedure |

| `evidence/` | Contains BEFORE and AFTER evidence from IAM operations |

| `scripts/` | Contains PowerShell automation scripts |

| `README.md` | Provides an overview of the project and its implementation |



> \*\*Note:\*\* The `.github/workflows/iam-offboarding.yml` file represents the target CI/CD structure and will be added during the GitHub Actions implementation stage.



\---



\## IAM Automation Architecture



The target automation architecture is:



```text

&#x20;                        GITHUB

&#x20;                           │

&#x20;                           ▼

&#x20;                   GitHub Actions

&#x20;                           │

&#x20;                           ▼

&#x20;                Azure Authentication

&#x20;                           │

&#x20;                           ▼

&#x20;                 PowerShell Script

&#x20;                           │

&#x20;                           ▼

&#x20;                 Microsoft Entra ID

&#x20;                           │

&#x20;                ┌──────────┴──────────┐

&#x20;                │                     │

&#x20;                ▼                     ▼

&#x20;              Users                 Groups

&#x20;                                      │

&#x20;                                      ▼

&#x20;                                Azure RBAC

&#x20;                                      │

&#x20;                        ┌─────────────┴─────────────┐

&#x20;                        │                           │

&#x20;                        ▼                           ▼

&#x20;                    WebSubnet                   DBSubnet

```



GitHub Actions will provide the automation layer that executes the PowerShell IAM script in a controlled CI/CD environment.



\---



\## Automation Flow



The IAM automation follows this process:



```text

User Request

&#x20;    │

&#x20;    ▼

GitHub Actions

&#x20;    │

&#x20;    ▼

Authenticate to Azure

&#x20;    │

&#x20;    ▼

Resolve User

&#x20;    │

&#x20;    ▼

Resolve Group

&#x20;    │

&#x20;    ▼

Capture BEFORE Evidence

&#x20;    │

&#x20;    ▼

Remove User from Group

&#x20;    │

&#x20;    ▼

Capture AFTER Evidence

&#x20;    │

&#x20;    ▼

Verify Access Removal

&#x20;    │

&#x20;    ▼

Generate Evidence Report

```



The PowerShell automation removes the user's membership from the specified Microsoft Entra security group while preserving the group's existing Azure RBAC assignment.



This ensures that removing one user's access does not unintentionally remove the group's permissions for other members.



\---



\## Offboarding Process



The project uses a BEFORE-and-AFTER verification model.



```text

&#x20;                 OFFBOARDING

&#x20;                      │

&#x20;                      ▼

&#x20;             Capture BEFORE

&#x20;                      │

&#x20;                      ▼

&#x20;            Remove Group Member

&#x20;                      │

&#x20;                      ▼

&#x20;             Capture AFTER

&#x20;                      │

&#x20;                      ▼

&#x20;                 Compare

&#x20;                      │

&#x20;            ┌─────────┴─────────┐

&#x20;            │                   │

&#x20;            ▼                   ▼

&#x20;       Membership             RBAC

&#x20;         removed             preserved

&#x20;            │                   │

&#x20;            └─────────┬─────────┘

&#x20;                      ▼

&#x20;              OFFBOARDING

&#x20;                VERIFIED

```



The verification process demonstrates that the intended user's group membership was removed while the group's existing RBAC assignment remained intact.



\---



\## Manual Offboarding Test



The manual implementation was first tested using the Web Intern account.



The process included:



1\. Capturing the user's group membership.

2\. Capturing the group's Azure RBAC assignment.

3\. Removing the user from the WebAdmins group.

4\. Capturing the group membership after removal.

5\. Verifying that the user was no longer a member of WebAdmins.

6\. Confirming that the WebAdmins RBAC assignment remained intact.



This established the expected IAM behavior before automation was introduced.



\---



\## Automated Offboarding Test



The PowerShell automation was then tested using the DB Intern account.



The script performed the following:



1\. Resolved the user.

2\. Resolved the target group.

3\. Captured BEFORE evidence.

4\. Removed the user from the DBAdmins group.

5\. Captured AFTER evidence.

6\. Verified that the user was no longer a member.

7\. Verified that the group's RBAC assignment remained.

8\. Generated an offboarding result report.



The automated test produced the following verification:



```text

User was a group member before: True

User was a group member after: False

Group RBAC assignment remains: True



OFFBOARDING VERIFIED

```



\---



\## Evidence



The project maintains evidence for both manual and automated IAM operations.



```text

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

```



The BEFORE and AFTER evidence provides an audit trail showing the state of access before and after an offboarding operation.



\---



\## Security Principles



The project applies the following IAM principles:



\### Least Privilege



Users receive only the permissions required for their responsibilities.



\### Group-Based Access



Permissions are assigned to groups rather than directly to individual users wherever possible.



\### Scoped Permissions



RBAC assignments are applied at the appropriate resource scope instead of unnecessarily granting subscription-wide permissions.



\### Access Revocation



When a user leaves the project, their membership in the relevant access group is removed.



\### Verification



Access removal is verified using BEFORE and AFTER evidence.



\### Separation of Access



Web and database access are separated using different groups and subnet scopes.



\---



\## Technologies Used



\- Microsoft Azure

\- Microsoft Entra ID

\- Azure Role-Based Access Control (RBAC)

\- Azure Virtual Network

\- Azure Subnets

\- Azure CLI

\- PowerShell

\- Git

\- GitHub

\- GitHub Actions



\---



\## Project Status



\### Completed



\- Azure Resource Group

\- Azure Virtual Network

\- WebSubnet

\- DBSubnet

\- WebAdmins security group

\- DBAdmins security group

\- Web Intern user

\- DB Intern user

\- Group-based RBAC assignments

\- Manual offboarding

\- BEFORE/AFTER evidence collection

\- PowerShell offboarding automation

\- Automated offboarding verification

\- Git repository

\- GitHub repository



\### Next Stage



\- GitHub Actions workflow

\- Secure Azure authentication from GitHub Actions

\- Automated CI/CD-based IAM operation

\- Workflow validation and testing

