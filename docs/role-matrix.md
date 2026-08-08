# Verdant Pay IAM Role Matrix



## Purpose



This document defines the access requirements for the Verdant Pay intern environment before any Azure groups, users, or role assignments are created.



The design follows the principle of least privilege. Each group should receive only the permissions required for its responsibilities, at the smallest appropriate scope, and for only the required period.



## Role Matrix



| Group/Role | Scope (resource group/subnet/etc.) | Permission Level | Time-Bound? (yes until when / no) | Why this level and not higher |

|---|---|---|---|---|

| WebAdmins | Web-related resources / WebSubnet | Reader initially | Yes - 6-week intern sprint | WebAdmins need visibility into the web environment, but do not need subscription-wide administrative access or control over unrelated database resources. |

| DBAdmins | Database-related resources / DBSubnet | Reader | Yes - 6-week intern sprint | The project brief gives Reader for DBAdmins on DB subnet resources as an example of scoped access. This avoids giving database users broader permissions than required. |




