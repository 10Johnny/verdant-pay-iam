# Verdant Pay Employee Offboarding Checklist



## Purpose



This checklist defines the steps to follow whenever an intern, employee, or contractor leaves Verdant Pay.



The goal is to verify that the specified access-removal actions have been completed and that evidence has been recorded. All other access paths must be reviewed separately.

## Automation Scope

The current Verdant Pay PowerShell automation removes membership from one specified Microsoft Entra security group and verifies the resulting membership state and preservation of the group's observed Azure RBAC assignments.

It does not remove direct user RBAC assignments, other group memberships, PIM access, or every possible source of effective access. These require separate review and authorised procedures.

Do not treat a successful group-membership verification as proof that all Azure access has been revoked.



## Offboarding Steps



### 1. Confirm the departing person



Confirm:



- Full name

- Work email address

- Last working date

- Department or team

- Role/group they belonged to



Do not begin access removal until the correct user account has been identified.



### 2. Identify the user's Microsoft Entra account



Find the person's Microsoft Entra ID account using their work identity.



Confirm that the account belongs to the person who is leaving.



### 3. Check the user's current group memberships



Before removing access, record the groups the user currently belongs to.



Pay particular attention to groups that provide access to Azure resources, including:



- WebAdmins

- DBAdmins

- Any other project access groups



Save the result as BEFORE evidence.



### 4. Check the user's current Azure RBAC access



Check whether the user has any direct Azure role assignments.



Record:



- Role

- Resource

- Scope



Pay particular attention to elevated permissions such as Contributor or Owner.



Save the result as BEFORE evidence.



### 5. Remove the user's project access



Remove the user from the Verdant Pay access groups that are no longer required.



This should be performed using the project's automated access-revocation process rather than relying on a one-off manual change.



### 6. Remove inappropriate direct Azure RBAC assignments



If the departing user has direct Azure RBAC assignments that should no longer exist, remove them.



The revocation process must remove access that is no longer required.



### 7. Verify group membership removal



Check the user's group memberships again.



Confirm that the user is no longer a member of the relevant Verdant Pay access groups.



Save the result as AFTER evidence.



### 8. Verify Azure RBAC removal



Check the user's Azure role assignments again.



Confirm that the relevant elevated or project-specific access has been removed.



Save the result as AFTER evidence.



### 9. Compare BEFORE and AFTER evidence



Compare the recorded access before and after the offboarding process.



The evidence must demonstrate that the access that needed to be removed is no longer present.



### 10. Record the result



Record:



- Date and time of offboarding

- User account

- Access removed

- Verification performed

- Result of verification

- Person or automation that performed the process



### 11. Store the evidence



Store the BEFORE and AFTER evidence with the project documentation.



The evidence should be sufficient for another person to verify that the access removal actually occurred.



### 12. Confirm completion



Mark the offboarding process as complete only after the access removal has been verified.



Do not mark the process complete simply because the removal script was executed.

