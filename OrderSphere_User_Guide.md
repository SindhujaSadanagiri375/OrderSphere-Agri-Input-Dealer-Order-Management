# OrderSphere User Guide

## Access and navigation

Open the **OrderSphere** Lightning app and choose the required navigation item: Accounts, Contacts, Products, Inventory, Dealer Orders, Order Items, Payments, Deliveries, Reports, or Dashboards.

The Order Management permission set is currently assigned only to the System Administrator. Other internal users need an administrator to confirm their role and assign the appropriate existing permission set. The application is not publicly accessible; external dealer login requires Experience Cloud setup and licensing.

## Register a dealer

1. Open the OrderSphere Dealer Registration Flow.
2. Enter the Account name and Dealer Type (Retailer, Wholesaler, or Distributor).
3. Enter address details and primary Contact details; the Contact last name is required.
4. If supplying an email, use a valid email address.
5. Review the success or error screen. A successful registration creates an Account and a related primary Contact.

## Create a product and inventory

1. Open the Product Management Flow.
2. Enter a product name and choose its Product Category (Seeds, Fertilizers, Pesticides, or Farming Equipment).
3. Optionally enter product code, SKU, description, and active state.
4. Save and review the confirmation screen.
5. Open Inventory and create/update the inventory row for the Product, available quantity, reorder level, and warehouse. Use a valid existing Product.

## Create and submit a dealer order

1. Open Order Entry.
2. Select an existing dealer, an active product, and a warehouse with inventory for that product.
3. Enter a quantity greater than zero and a positive unit price.
4. Review the confirmation. The flow creates the Dealer Order, legacy Order, and linked Order Item(s); the subtotal is formula-calculated.
5. Inventory is not deducted while the order is Draft.
6. From the Dealer Order record, use Salesforce's Submit for Approval action if available to the record owner. The order enters Pending Approval.
7. An authorized approver approves or rejects the order. Approval deducts stock once. Rejection does not deduct stock. Insufficient stock blocks approval/deduction and preserves inventory.

## Enter a payment

1. Open the Payment Entry Flow and select an existing Dealer Order.
2. Enter a positive amount and a payment date that is not in the future.
3. Select a payment method; payment mode and transaction reference are optional.
4. Save. The Payment begins with Payment Status `Pending`. It links to the selected Dealer Order and, when available, its legacy Order.
5. When an authorized user or system changes Payment Status, the synchronization maps Successful → Completed, Failed → Failed, and Pending → Pending. Refunded does not overwrite the existing Status. A payment is never marked Successful automatically.

## Create and update a delivery

1. Open Delivery Management and select an existing Dealer Order.
2. Enter dispatch date and expected delivery date; expected date must be on or after dispatch.
3. Choose a delivery status and save.
4. To update a delivery, open Delivery Status Update, select an existing Delivery, and choose its new status.

## Reports and dashboard

Use the Reports tab to open the OrderSphere report folder. The dashboard includes order, revenue, low-stock, payment, and delivery metrics and status charts. If the org has no matching records, an empty report/dashboard result is expected and does not itself indicate an error.

## Operational cautions

- Use the authenticated OrderSphere org; the app is not a public dealer portal.
- Do not mark a payment Successful unless the payment has actually been confirmed.
- Do not adjust legacy relationships or inventory manually to bypass the order workflow.
- The Order Item relationship and precision source definitions now match live. Do not deploy the entire local source tree until the remaining Flow-version/status drift and source ownership of unrelated live-only fields have been reviewed.
- For demonstrations or QA, use isolated, clearly marked data in an approved test environment and clean up only records created for that test.

## UI verification status

Dealer Registration v2 (`301aj00004NP31qAAD`) was executed in the authenticated Salesforce UI. Required Account Name and Contact Last Name messages, invalid-email validation, and successful registration were observed. Read-only Salesforce checks confirmed test Account `001aj00004NwhIDAAZ` saved `Dealer_Type__c = Retailer`, Contact `003aj00002ekMBxAAM` linked to that Account with the expected email, and no linked Dealer Order. This is a QA test pair already in the org; do not recreate or edit it.

Product Management v3 (`301aj00004MtXr3AAF`) was opened for validation-only testing. With Product Name blank, the rendered screen displayed `Complete this field.` and stayed on Product Information before the Create Product element; no Product2 was saved. The required-field assertion passed, but the suite remains BLOCKED because valid-save, saved-value, and other invalid-input assertions were not run. The proposed Product2 test-record creation was declined.

Order Entry v3 (`301aj00004NS6imAAD`) was opened in the authenticated UI. Submitting the initial screen with Dealer Account and Active Product blank displayed `Please select a choice.` for both fields. This selector-validation assertion passed; no order was saved. The existing active test product `Test seeds` has no eligible inventory. The user declined the exact proposed TEST inventory and Draft-order setup, so valid order, quantity/price validation, saved values, and relationships remain untested.

Payment Entry v1 (`301aj00004NqFmuAAF`) and Delivery Management v1 (`301aj00004NqFmsAAF`) rendered only `--None--` for the required Dealer Order selector and offered no Next control because no TEST Dealer Order exists. Delivery Status Update v1 (`301aj00004NqFmtAAF`) rendered only `--None--` for its required Delivery selector because no TEST Delivery exists. These three suites are BLOCKED; no Payment or Delivery was created and no Delivery status was changed. Browser snapshots and read-only Salesforce queries are the evidence; no screenshot files were saved. Obtain specific approval before creating test data or changing a Delivery status. Do not claim saved values or side effects for these incomplete Flows.

Release evidence: full Apex regression `707aj00001XVSfp` passed 51/51; focused suite `707aj00001XUShz` passed 14/14; check-only validation `0Afaj00000u0ZQXCA2` succeeded (94 components, 50/50 validation tests), with no deployment. `npm test` found zero JavaScript tests. No credentials, cookies, or session tokens should be shared in chat.

## Initial verification and proposal values — 2026-12-05, before approvals

The latest Apex regression passed 51/51 (`707aj00001Xb2Iv`); the current OrderSphere class coverage query reports 92.52% (235/254 lines). Check-only validation passed 92 components and 50/50 validation tests (`0Afaj00000u2UZdCAM`), with no deployment. The active Flow versions, 12 OrderSphere reports, dashboard presence, and four permission-set assignments were verified read-only.

Do not treat the proposals below as created data. Each record requires its own explicit approval:

- Product proposal: inactive `TEST - OrderSphere Product Management - 20261205-1326`, code/SKU `OS-TEST-PM-20261205-1326`, category Seeds, description TEST-only. It has no relationships.
- Payment proposal: `ORD-0021`, amount 10.00, date 2026-12-05, method Other, mode blank, reference `TEST-ONLY-NO-TRANSACTION`; Flow status Pending; linked to Dealer Order `ORD-0021` and legacy Order `ORD-00020`.
- Delivery proposal: Dealer Order `ORD-0021`, dispatch 2026-12-05, expected 2026-12-06, status Pending.

Delivery Status Update changes a record. If a TEST Delivery is approved and created, read its saved status and ask for separate approval of the exact status transition before updating it. No payment success, dispatch, order submission, inventory change, or cleanup is authorized.

At this read-only stage the browser tool had not yet claimed the shared Lightning Home tab. CLI/API access was connected. Never send credentials in chat.

### Approved TEST execution update — 2026-12-05

The Salesforce browser is now verified authenticated: Lightning Home and the signed-in user's greeting were visible. Product Management v3 successfully created Product2 `01taj00000ZgOBRAA3` with the approved inactive TEST values; it is not linked to any order or inventory.

Payment Entry and Delivery Management each showed `ORD-0021` as selectable, but their initial screens rendered no Next/Finish button. Active metadata specifies `showFooter=true` and a next-element connector; why the runtime omits Next is unresolved. Do not bypass these missing controls: neither record was created. The Payment Flow was not advanced to its payment-details screen. Delivery Status Update remains blocked until a TEST Delivery exists and a separate status-change approval is obtained. `ORD-0021` remains Draft and `INV-0004` remains at quantity 10. Any active Flow change or deployment requires separate approval.
