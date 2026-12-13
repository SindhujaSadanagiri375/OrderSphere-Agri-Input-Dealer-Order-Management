# OrderSphere - 5 to 7 Minute Academic Demo Script

**Target length:** 6 minutes 20 seconds  
**Demo mode:** Read-only presentation of the current application and verified evidence. Do not create, edit, or delete Salesforce records during this presentation.

## Before the demo

- Open the OrderSphere DX project and this submission report.
- If Salesforce is shown live, use the authenticated approved org and only read-only pages.
- Do not re-run Dealer Registration with the existing QA details. The approved QA Account and Contact already exist.
- Do not submit a valid Product Management form: the proposed Product2 test record was declined. The existing required-field validation evidence is sufficient for this presentation.
- Treat the four unlaunched Flow suites as BLOCKED, not as passing demos.

## Timed walkthrough

### 0:00-0:40 - Introduce the project

**Say:**  
"OrderSphere is a Salesforce-based agricultural dealer order and revenue management application. It connects dealer registration, a product catalog, dealer orders, approval, inventory, payments, deliveries, and reporting. I will distinguish what was verified in the UI from what was verified by automated or transaction-safe tests."

### 0:40-1:20 - Show the Salesforce application

Show the OrderSphere application navigation and available business areas: Accounts, Contacts, Products, Inventory, Dealer Orders, Order Items, Payments, Deliveries, Reports, and Dashboards.

**Say:**  
"The app brings the principal dealer and order-management objects together in Salesforce. The current org has limited demonstration data, so report and dashboard components may show an empty state."

Do not open or edit an existing business record.

### 1:20-2:05 - Present Dealer Registration evidence

Use the Testing Report and its recorded browser-session evidence; do not recreate the Account or Contact.

**Say:**  
"Dealer Registration v2 was executed in the authenticated Salesforce UI. Missing Account Name and Contact Last Name showed required-field messages; invalid email showed a validation message. After approval, the Flow created a test Account and related Contact. Read-only verification confirmed Dealer Type `Retailer`, the Contact relationship and email, and no linked Dealer Order. This is the only complete Screen Flow suite currently marked PASS."

If asked for the record references, cite Account `001aj00004NwhIDAAZ`, Contact `003aj00002ekMBxAAM`, and Flow version `301aj00004NP31qAAD`.

### 2:05-2:50 - Present Product Management validation

Show the validation result in the Testing Report. If the authenticated tab is already open on the Product Information screen, show the blank Product Name error without entering a valid name or advancing the Flow.

**Say:**  
"Product Management v3 was opened for validation-only testing. With Product Name blank, the UI displayed `Complete this field.` and stayed on the input screen before the Create Product element. No Product2 was saved. The required-field assertion passed, but the full suite is BLOCKED: valid save, persisted values, and other invalid-input assertions were not tested because product creation was not approved."

### 2:50-3:45 - Explain Order Entry, approval, and inventory

Use the feature diagram/source view or describe the architecture; do not launch the untested Order Entry Flow or change order/inventory records.

**Say:**  
"The intended workflow links dealer orders and order items, calculates line subtotals, and routes submitted orders through the active approval process. Regression evidence covers approval and rejection status synchronization, one-time inventory deduction after approval, no deduction on rejection, and rollback when stock is insufficient. These are Apex/transaction-safe test results, not Screen Flow UI results."

### 3:45-4:30 - Explain payments and deliveries

Use the User Guide or report for relationship and status behavior. Do not create a payment or delivery and do not update a delivery status.

**Say:**  
"Payment and Delivery Flows are active. Transaction-safe checks cover canonical Dealer Order relationships, payment status mapping, delivery relationships, and status updates. Their actual Screen Flow UI suites have not been run, so I am presenting the verified backend behavior rather than claiming UI acceptance."

### 4:30-5:10 - Show reports and dashboard

Open report/dashboard metadata or report listing read-only, if available.

**Say:**  
"The 12 OrderSphere reports returned HTTP 200. The 11 dashboard components reported `NO_DATA` without component errors. The org currently has no matching business rows, so the empty result is documented rather than presented as populated reporting."

### 5:10-5:50 - Present quality and security evidence

Show the test-results table in the Final Submission Report.

**Say:**  
"The latest full Apex regression passed 51 of 51 tests, and the focused OrderSphere run passed 14 of 14. Salesforce check-only validation passed for 94 components and 50 of 50 validation tests; no deployment occurred during that validation. Jest found zero JavaScript tests. The dependency audit found 29 development-tree vulnerabilities, with zero production dependency findings. Reviewed permission sets remain admin-only and no Delete, View All, or Modify All grants were identified."

### 5:50-6:20 - Close with an accurate status

**Say:**  
"OrderSphere has meaningful implementation and regression evidence, but it is not 100% complete. The verified completion figure is 40% across the ten requested workstreams. Dealer Registration passed; Product Management has a passing required-field check but its suite is blocked; four other Flow UI suites are blocked. Completing those safely requires explicit test-data/change approval. The submission materials state these limitations clearly."

## Stop conditions

- Do not create, edit, or delete Salesforce records.
- Do not deploy metadata, alter permissions, or change active Flow versions.
- Do not submit Product Management with a valid Product Name.
- Do not describe backend/Apex evidence as Flow UI evidence.
- Do not claim all six suites passed or report 100% completion.
