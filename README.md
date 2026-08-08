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



\## Architecture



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

