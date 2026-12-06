# Verdant Pay IAM Offboarding Evidence

> **Evidence qualification:** This is historical mocked execution evidence from the previous workflow implementation. It is not evidence of a live Azure operation or a successful execution of the current implementation.


## 1. Target Information

- User UPN: mock-user@example.invalid
- User Object ID: 933a54e0-eb1b-4f57-9bee-5eb804265e2c
- Group: Mock-Test-Group
- Group Object ID: b11993d4-e3a0-43a7-bc00-2d199758038f
- Azure scope: /subscriptions/mock-sub/resourceGroups/mock-rg

## 2. Execution Details

- Execution timestamp: 2026-12-05 19:49:00
- Apply switch supplied: True
- Action taken: Removal command completed successfully.
- Final status: **VERIFIED**

## 3. Membership Verification

- Membership before: True
- Membership after: False
- Members before snapshot: mock-e2e-20261205d-groups-before.json
- Members after snapshot: mock-e2e-20261205d-groups-after.json

## 4. RBAC Verification

- Original assignment count: 1
- Final assignment count: 1
- RBAC verification performed: True
- Original assignments preserved: True
- RBAC before snapshot: mock-e2e-20261205d-rbac-before.json
- RBAC after snapshot: mock-e2e-20261205d-rbac-after.json

## 5. Errors and Warnings

- Removal command error: None
- Warning: None
- Failure reason: None reported

## 6. Scope and Limitations

This verification covers membership in the specified Microsoft Entra ID group and the specified group's Azure RBAC assignments at the supplied scope.

It does not establish that all other possible access paths have been removed. Other groups, direct role assignments, application permissions, credentials, and external access mechanisms are outside this workflow's verification scope.

A successful result confirms only the postconditions explicitly checked by this workflow.

## 7. Evidence Files

- Membership before: evidence/mock-e2e-20261205d-groups-before.json
- Membership after: evidence/mock-e2e-20261205d-groups-after.json
- RBAC before: evidence/mock-e2e-20261205d-rbac-before.json
- RBAC after: evidence/mock-e2e-20261205d-rbac-after.json
- Result report: evidence/mock-e2e-20261205d-result.md

## 8. Final Result

**VERIFIED**

Generated: 2026-12-05 19:49:00
