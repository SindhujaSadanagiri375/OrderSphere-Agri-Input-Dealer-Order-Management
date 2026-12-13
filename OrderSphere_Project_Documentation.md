# OrderSphere Project Documentation

## Objective and problem statement

OrderSphere is a Salesforce-based order, inventory, payment, and delivery management application for an agricultural-input dealer business. It organizes dealer accounts and contacts, products and inventory, dealer order approval, stock deduction, payment tracking, and delivery status in one Salesforce Lightning application.

The project addresses fragmented order and inventory handling by linking a canonical `Dealer_Order__c` to legacy `Order__c` records, keeping order items linked to both order structures, and moving stock only after approval.

## Architecture

The DX project uses Salesforce metadata in `force-app/main/default` and the connected org alias `OrderSphereOrg` (Developer Edition, API 68.0). The project source API version is 67.0.

Main layers:

1. **User interface:** Lightning app `OrderSphere`, standard Salesforce navigation, custom-object tabs, layouts, Screen Flows, reports, and a dashboard.
2. **Business automation:** Screen Flows for dealer, product, order, payment, and delivery operations; record-triggered Flows for statuses and inventory deduction; a standard Approval Process for dealer orders.
3. **Apex services:** Invocable compatibility service for atomic order creation and an invocable inventory deduction service.
4. **Data:** Standard `Account` and `Product2`, plus the custom/legacy objects listed below.

No OrderSphere Lightning Web Components or local Apex triggers are present in the project. The live org has other unrelated Apex classes and an active `AccountAddressTrigger`; they are not part of the OrderSphere package changes.

## Salesforce objects and relationships

### Account (standard)

- `Dealer_Type__c` — Picklist: `Retailer`, `Wholesaler`, `Distributor`.
- Standard Salesforce Account fields continue to hold dealer identity and contact/address information.

### Product2 (standard)

- `Product_Category__c` — Picklist: `Seeds`, `Fertilizers`, `Pesticides`, `Farming Equipment`.
- Standard product name, active flag, code, and SKU fields are used by the product Flow.

### Dealer_Order__c

Fields include:

- `Dealer__c` — Lookup to `Account`.
- `Legacy_Order__c` — Lookup to legacy `Order__c`.
- `Legacy_Order_Key__c` — Text cross-reference.
- `Order_Date__c` — Date.
- `Status__c` — `Draft`, `Submitted`, `Pending Approval`, `Approved`, `Rejected`, `Processing`, `Dispatched`, `Delivered`, `Cancelled`.
- `Total_Amount__c` — Currency(16,2).
- `Inventory_Deducted__c` — Checkbox idempotency guard.

### Order__c (legacy order)

The live legacy order contains `Order_Status__c` (`Draft`, `Pending`, `Confirmed`, `Processing`, `Shipped`, `Delivered`, `Cancelled`, `Rejected`), `OrderSphere_Dealer_Order_Key__c`, and additional existing fields such as `Customer__c`, dates, shipping address, and total amount.

### Order_Item__c

- `Order__c` — Master-detail to legacy `Order__c` in the live org.
- `OrderSphere_Dealer_Order__c` — Lookup to `Dealer_Order__c`.
- `OrderSphere_Product__c` — Lookup to `Product2`.
- `Inventory__c` — Lookup to `Inventory__c`.
- `OrderSphere_Quantity__c` — Number(16,2); `Unit_Price__c` — Currency(18,2).
- `Subtotal__c` — Currency(18,2) formula: `OrderSphere_Quantity__c * Unit_Price__c`.
- `Product__c` — legacy lookup to the separate `Product__c` object; the OrderSphere Product2 lookup is `OrderSphere_Product__c`.
- The live org also contains legacy `Quantity__c` (Number(18,0)) and `Line_Total__c` (Currency).

### Inventory__c

- `Product__c` — Lookup to `Product2`.
- `Available_Quantity__c`, `Reorder_Level__c` — Number(16,2); `Warehouse__c` — Text(100).

### Payment__c

- `Name` — Auto Number with format `PAY-{00000}`.
- `OrderSphere_Dealer_Order__c` — Lookup to `Dealer_Order__c`.
- `Order__c` — Lookup to legacy `Order__c`.
- `Payment_Amount__c` — Currency(18,2); `Payment_Date__c` — Date; `Transaction_Reference__c` — Text(255).
- `Payment_Method__c`: `Cash`, `Card`, `Bank Transfer`, `UPI`, `Other`.
- `Payment_Mode__c`: `Cash`, `Bank Transfer`, `UPI`, `Cheque`.
- `Payment_Status__c`: `Pending`, `Successful`, `Failed`, `Refunded`.
- `Status__c`: `Pending`, `Completed`, `Failed`.

### Delivery__c

- `Order__c` — Lookup to `Dealer_Order__c`.
- `Delivery_Status__c`: `Pending`, `Processing`, `Dispatched`, `In Transit`, `Delivered`, `Delayed`.
- `Dispatch_Date__c`, `Expected_Date__c`.

### Data-model caution

The three relevant local/live Order Item differences have been reconciled in local source: `Order_Item__c.Order__c` is Master-Detail to legacy `Order__c`; `Product__c` looks up to the separate legacy `Product__c`; and `Subtotal__c` is Currency(18,2). The formula expression was not changed. `Unit_Price__c` is Currency(18,2), and legacy `Quantity__c` is Number(18,0). These definitions now match live. Check-only validation succeeded for the three reconciled field components; no field deployment was made because the live definitions were already correct.

Eighteen unrelated live-only fields remain intentionally unmanaged: ten Account fields, `Contact.Languages__c` and `Contact.Level__c`, five legacy Order__c fields (`Customer__c`, `Order_Date__c`, `Expected_Delivery_Date__c`, `Shipping_Address__c`, `Total_Amount__c`), and `Order_Item__c.Line_Total__c`. All locally defined core picklist values checked against live active values matched. Do not deploy broad standard/legacy object metadata that could overwrite org-owned fields.

## Dealer-to-payment workflow

1. Register a dealer Account and primary Contact.
2. Create an active Product2 record with its category.
3. Maintain Inventory__c quantity for the product and warehouse.
4. Use Order Entry to select the dealer, active product, warehouse, quantity, and unit price.
5. `OrderSphereOrderCompatibilityService` creates a Dealer Order, linked legacy Order, and order items in one transaction. Each item carries the required legacy-order and Dealer Order relationships. `Subtotal__c` is calculated by formula. Inventory remains unchanged while the order is Draft.
6. Submit the Dealer Order for approval. The active approval process requires `Status__c = Submitted`; initial submission sets `Pending Approval`.
7. Approval changes the Dealer Order to `Approved`. Status synchronization maps the legacy order to `Confirmed`; inventory automation deducts stock once and sets `Inventory_Deducted__c`.
8. Rejection sets Dealer Order and legacy order statuses to `Rejected` and does not deduct stock. Insufficient stock blocks approval/deduction transactionally.
9. Enter a Payment against a Dealer Order. The Payment Flow starts it as `Pending` and links the corresponding legacy order when present. Payment status synchronization maps `Successful` to `Completed`, `Failed` to `Failed`, and `Pending` to `Pending`; `Refunded` leaves `Status__c` unchanged. The system never marks a payment successful automatically.
10. Create a Delivery for the Dealer Order and later update its delivery status using the Delivery Status Update Flow.

## Flows and Apex

### Business Screen Flows

- `OrderSphere_Dealer_Registration`: creates an Account and primary Contact; includes validation and fault screens.
- `OrderSphere_Product_Management`: creates Product2 records.
- `OrderSphere_Order_Entry`: validates selection, stock, positive quantity and price, then calls the compatibility service.
- `OrderSphere_Payment_Entry`: collects a Dealer Order and payment details; amount must be positive, payment date cannot be in the future, and initial status is Pending.
- `OrderSphere_Delivery_Management`: creates a Delivery linked to a Dealer Order; expected date cannot precede dispatch.
- `OrderSphere_Delivery_Status_Update`: selects an existing Delivery and updates its status.

### Record-triggered/automated Flows

- `OrderSphere_Dealer_Order_Status_Synchronization`: maps Dealer Order status to the legacy order status (for example Approved → Confirmed; Dispatched → Shipped).
- `OrderSphere_Order_Inventory_Deduction`: invokes the inventory service after an approved status change.
- `OrderSphere_Payment_Status_Synchronization`: synchronizes payment status before save.
- `OrderSphere_Payment_Status_Synv`: older live version 1 remains active; version 2 is Draft.

The live org also has three active diagnostic Screen Flows: Button Diagnostic, Footer Comparison, and Product Screen Diagnostic. Their definitions describe test/navigation behavior and do not create business records.

Live active versions do not always match the status stored in local source. Local `OrderSphere_Order_Entry`, `OrderSphere_Order_Inventory_Deduction`, `OrderSphere_Dealer_Order_Status_Synchronization`, `OrderSphere_Button_Diagnostic`, `OrderSphere_Footer_Comparison`, and `OrderSphere_Product_Screen_Diagnostic` files say Draft while the corresponding live versions are Active. The local `OrderSphere_Payment_Status_Synv` file is absent, while live v1 is Active and v2 is Draft; a separate payment synchronization Flow is also active. Do not deploy the whole local Flow directory or deactivate either payment Flow without version/behavior reconciliation.

### Apex services

- `OrderSphereOrderCompatibilityService`: validates dealer/product/inventory references, active products, positive values and stock; creates the Dealer Order, legacy Order, and items; checks cross-reference mappings; rolls back the whole creation on error.
- `OrderSphereInventoryDeduction`: locks orders and inventory, processes only approved orders, validates item relationships and stock, aggregates quantities, rolls back failures, and prevents repeat deductions using `Inventory_Deducted__c`.
- Test classes: `OrderSphereOrderCompatibilityServiceTest` and `OrderSphereInventoryDeductionTest`.

## Approval process

`Dealer_Order_Approval` is active on `Dealer_Order__c`. Entry criteria require `Status__c = Submitted`. The configured approver is the System Administrator. Initial submission, final approval, and final rejection actions set `Pending Approval`, `Approved`, and `Rejected`, respectively.

## Lightning app, reports, and dashboard

Lightning app `OrderSphere` includes Home, Accounts, Contacts, Products, Inventory, Dealer Orders, Order Items, Payments, Deliveries, Reports, and Dashboards.

The report folder contains 12 reports:

- Total Dealer Orders; Orders by Status; Orders by Dealer.
- Product and Inventory Overview; Low Stock Inventory.
- Payment Status Summary; Successful Payments; Pending Payments.
- Delivery Status Summary; Delayed Deliveries.
- Pending Orders and Approved Orders, used by dashboard components.

`OrderSphere Business Overview Dashboard` has 11 components covering order count/revenue, pending and approved order counts, low stock count, successful and pending payment totals, order/payment/delivery status charts, and delayed-delivery count. It runs as the logged-in user.

All reports execute. They currently return empty results because no matching business records exist. The dashboard API likewise returns `NO_DATA` without component errors.

## Security

`OrderSphere_Order_Management_Access` contains minimum read/create/edit access required for OrderSphere work and is assigned only to the System Administrator. The live object permissions have no Delete, View All Records, or Modify All Records grants. Phase 7 added three scoped FlowAccess entries to existing permission sets; no permission-set assignments changed. External dealer login is outside scope and requires separate Experience Cloud setup/licensing.

## Technologies

- Salesforce DX and Salesforce CLI.
- Salesforce Lightning App, standard objects, custom objects, layouts, tabs, Reports, and Dashboards.
- Screen Flows and record-triggered Flows.
- Apex invocable services, Apex tests, SOQL, approval processing.
- Salesforce Metadata API, Tooling API, Analytics API.
- Salesforce org API version 68.0; project source API 67.0.

## Testing and known limitations

An earlier `RunLocalTests` run `707aj00001XJhXy` ran 51 tests: all passed, none failed or were skipped. Org-wide coverage was 85%. OrderSphere-specific coverage was 91% for `OrderSphereOrderCompatibilityService` and 96% for `OrderSphereInventoryDeduction`. The latest full regression `707aj00001XVSfp` also passed 51/51.

The 2026-12-04 local environment check verified Node.js 26.14.0, npm 11.21.3, Salesforce CLI 2.150.6, and VS Code 1.149.0. `npm.cmd install` completed and created `package-lock.json`; that earlier audit found six development-dependency vulnerabilities (three low, three moderate). No automatic dependency remediation was applied. The then-current Apex regression passed and Salesforce check-only validation succeeded for 92/92 components with 50/50 validation tests. Later verification is recorded below: latest regression passed 51/51 and check-only validation succeeded for 94 components with 50/50 tests. The local lint command has no Aura/LWC JavaScript files to lint; Jest found no test files; Prettier reported 103 existing files out of format. No bulk formatting was applied.

Rollback-safe org smoke tests verified payment mappings, delivery relationships/status updates, order creation and formula subtotal, approval/rejection status mapping, inventory deduction once, duplicate protection, and insufficient-stock rollback. All smoke-test records were rolled back.

Dealer Registration v2 was executed in the authenticated Salesforce UI. Required Account Name and Contact Last Name messages, invalid-email validation, and the success path were observed. Approved test Account `001aj00004NwhIDAAZ` is saved with Dealer Type `Retailer`; Contact `003aj00002ekMBxAAM` points to that Account and has the expected QA email. A read-only count confirmed no Dealer Order side effect.

Product Management v3 (`301aj00004MtXr3AAF`) was run validation-only. With Product Name blank, the UI displayed `Complete this field.` and remained on Product Information before the Create Product element. This required-field assertion passed. No Product2 was saved; valid-save, saved-value, and other invalid-input checks remain untested, so the suite is BLOCKED. The user declined the proposed Product2 test record.

In the latest authenticated UI continuation, Order Entry v3 (`301aj00004NS6imAAD`) displayed `Please select a choice.` for both blank required selectors. This assertion passed, but the suite is BLOCKED: existing test product `Test seeds` (`01taj00000ZYlTOAA1`) has no eligible positive-stock Inventory record, and the proposed TEST inventory plus Draft-order scenario was declined. Payment Entry v1 (`301aj00004NqFmuAAF`) and Delivery Management v1 (`301aj00004NqFmsAAF`) each showed only `--None--` for the required Dealer Order selector, with no Next control; Delivery Status Update v1 (`301aj00004NqFmtAAF`) showed only `--None--` for Delivery. Those three suites are BLOCKED because no approved TEST order/delivery records exist. No additional records or statuses were created or changed. Browser snapshots, active Flow-version queries, and read-only SOQL are the evidence; no screenshot files were saved.

Latest release verification: Apex full regression `707aj00001XVSfp` passed 51/51 (85% org coverage, compatibility 91%, inventory 96%); focused OrderSphere tests `707aj00001XUShz` passed 14/14. Salesforce check-only validation `0Afaj00000u0ZQXCA2` succeeded with 94 components and 50/50 validation tests; no deployment occurred. `npm test` found zero JavaScript tests. `npm audit` identified 29 vulnerabilities in the development dependency tree (2 low, 27 moderate, 0 high/critical); production dependencies have zero findings. No dependency upgrade was applied.

The local Order Item relationships and precision were confirmed against current live describes; 18 unrelated live-only fields remain intentionally unmanaged. All six Flow active/latest pointers match; the approval process is Active. Four OrderSphere permission sets remain assigned only to the System Administrator, and current object-permission checks confirm no Delete, View All Records, or Modify All Records grants. External dealer access is not configured.

## Initial verification refresh — 2026-12-05, before approvals

The latest full org-local Apex run `707aj00001Xb2Iv` passed 51/51 tests. Current Tooling API coverage for the two OrderSphere production classes is 235/254 executable lines (92.52%); this is not org-wide coverage. Salesforce check-only validation `0Afaj00000u2UZdCAM` succeeded for 92 components with 50/50 validation tests, and `checkOnly=true`; no metadata was deployed.

The six active Screen Flow versions were reconfirmed by Tooling API. Dealer Registration remains passed from prior authenticated UI evidence. At that stage Product Management valid-save testing and Payment/Delivery creation remained approval-gated; Order Entry's existing test data was verified but the Flow UI was not rerun. `ORD-0021` remained Draft and not inventory-deducted; `INV-0004` remained at 10. No new test record had yet been created.

The live Analytics API lists all 12 OrderSphere reports and the Business Overview Dashboard (`01Zaj00000CJQr7EAH`); the dashboard's local definition has 11 components. Four OrderSphere permission sets remain assigned to the System Administrator, and the queried object permissions deny Delete for in-scope business objects. LWC and Aura directories are empty, so Jest is not applicable. Prettier verification passes after formatting 105 files and excluding three permission-set XML files to preserve exact Flow reference values.

At that read-only stage browser runtime diagnostics passed, but the Lightning Home tab had not yet been claimed. The later authenticated UI evidence is recorded below.

Post-format review initially caught semicolons appended to six permission-set Flow references. The exact Flow names were restored; the three containing permission-set files are narrowly excluded from Prettier. The final check-only validation `0Afaj00000u2WMvCAM` then passed (92 components, 50/50 validation tests), without deployment. The final Apex run `707aj00001Xb9aT` passed 51/51.

## Approved Flow test execution — 2026-12-05

The authenticated Salesforce browser displayed Lightning Home and the signed-in user's greeting. Product Management v3 was then run through its Screen Flow after explicit approval. It completed successfully and created Product2 `01taj00000ZgOBRAA3`: `TEST - OrderSphere Product Management - 20261205-1326`, inactive, code/SKU `OS-TEST-PM-20261205-1326`, category Seeds, TEST-only description. The Product2 has no relationship fields.

Payment Entry v1 and Delivery Management v1 were opened. Each displayed `ORD-0021` in its required Dealer Order selector. After selection, neither screen rendered a Next/Finish button, despite active metadata specifying `showFooter=true`, `allowFinish=false`, `allowPause=false`, and a connector to the next element. Both interviews stopped at `Dealer_Order_Selection`; no Payment details were entered, no Payment/Delivery record was saved, and no direct API insertion was used. The runtime/configuration cause is unresolved; investigate before proposing a correction. Any change to active Flow metadata or deployment requires separate approval.

Order Entry was not rerun. Delivery Status Update remains blocked because no Delivery exists. Read-only checks confirm `ORD-0021` is Draft, `Inventory_Deducted__c=false`, and `INV-0004` quantity is unchanged at 10.
