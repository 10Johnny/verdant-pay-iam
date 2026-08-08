\# Verdant Pay IAM Offboarding Evidence



\## Offboarded User



\- User: Web Intern

\- UPN: web-intern@onuife11gmail.onmicrosoft.com

\- Object ID: 933a54e0-eb1b-4f57-9bee-5eb804265e2c

\- Previous Group: WebAdmins

\- Previous Azure Role: Reader

\- Previous Scope: WebSubnet



\## Before



Web Intern was a member of the WebAdmins group.



WebAdmins had the Reader role assigned at the WebSubnet scope.



DB Intern was a member of DBAdmins and had Reader access to DBSubnet.



\## Offboarding Action



Web Intern was removed from the WebAdmins Microsoft Entra security group.



The WebAdmins RBAC assignment was intentionally retained because the RBAC assignment belongs to the group and may be required by other WebAdmins members.



\## After Verification



WebAdmins no longer contains Web Intern.



DBAdmins still contains DB Intern.



The WebAdmins Reader assignment on WebSubnet remains present.



The DBAdmins Reader assignment on DBSubnet remains present.



\## Result



Web Intern's project group membership was successfully removed.



The existing group-based RBAC configuration was preserved.



DB Intern's access was not affected.



\## Evidence Files



\- groups-before.txt

\- groups-after.txt

\- web-rbac-before.txt

\- web-rbac-after.txt

\- db-rbac-before.txt

\- db-rbac-after.txt



\## Verification Status



OFFBOARDING VERIFIED



The BEFORE and AFTER evidence demonstrates that the intended group membership was removed while unrelated access remained unchanged.

