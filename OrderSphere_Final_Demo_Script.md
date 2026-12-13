# OrderSphere Final Demo Script

## Demo objective

Demonstrate the dealer-to-order-to-approval-to-payment-and-delivery workflow, with inventory deduction only after approval and reports/dashboard summarizing the resulting business data.

## Prerequisites

- Use an authenticated OrderSphere internal Salesforce session in an approved test org.
- An authenticated Salesforce Edge tab was shared for the latest read-only Flow inspections. For a later live presentation, confirm the authenticated tab is still available and use only approved TEST records.
- Use only clearly marked demo records. Do not use existing business records or claim the app is publicly accessible.
- One approved Dealer Registration QA Account/Contact already exists (`001aj00004NwhIDAAZ`, `003aj00002ekMBxAAM`). Do not rerun with the same test data, edit these records, or delete them; no cleanup was approved.
- Confirm the presenter has appropriate permissions and access to the active Screen Flows.
- The latest full regression passed 51/51 Apex tests (`707aj00001XVSfp`; org coverage 85%), and focused tests passed 14/14 (`707aj00001XUShz`). Check-only validation passed for 94 components with 50/50 validation tests (`0Afaj00000u0ZQXCA2`); no metadata was deployed.
- Dealer Registration v2 (`301aj00004NP31qAAD`) passed with saved Account/Contact evidence. Product Management v3 (`301aj00004MtXr3AAF`) required-field validation passed, but its suite remains BLOCKED because no Product2 was saved. Order Entry v3 (`301aj00004NS6imAAD`) required-selector validation passed, but its suite remains BLOCKED because no eligible test inventory exists and the proposed test-data setup was declined. Payment Entry v1 (`301aj00004NqFmuAAF`), Delivery Management v1 (`301aj00004NqFmsAAF`), and Delivery Status Update v1 (`301aj00004NqFmtAAF`) were opened but could not progress because no TEST Dealer Order or Delivery was available. Do not present those workflows as executed or the full walkthrough as completed.

## Suggested walkthrough

1. **Register a dealer**
   - Dealer Registration v2 has already passed in a prior UI run. For a live repeat, obtain approval for a new unique QA Account and Contact first; do not reuse the existing QA pair.
   - Show the validation checks and completion message, then verify the saved Dealer Type and Contact's Account relationship through a read-only record query.

2. **Create a product and inventory**
   - Product Management's required-field behavior has been observed, but a successful save has not been tested. Obtain explicit approval for a unique demo Product2 before proceeding; do not use the declined test record.
   - Open Product Management; create a demo active product with a category only after that approval.
   - Create an Inventory record for that product with a known test quantity and warehouse.

3. **Create an order**
   - Open Order Entry and select the demo dealer, product, and inventory.
   - Enter a positive quantity and unit price.
   - Show the success message, Dealer Order, linked legacy Order, Order Item parent relationships, and formula subtotal.
   - Confirm inventory is unchanged before approval.

4. **Submit and approve**
   - Submit the Dealer Order for approval.
   - Show Pending Approval and the mapped pending legacy status.
   - Approve as the authorized approver.
   - Verify both order statuses, inventory reduced by exactly the ordered quantity, and `Inventory_Deducted__c` set.
   - If the demo permits a controlled repeat check, confirm it does not deduct again.

5. **Show rejection and insufficient stock**
   - Use a separate demo order to show rejection leaves inventory unchanged.
   - If demonstrating stock protection, arrange a separate test order whose stock is insufficient at approval time; show that approval is blocked and no partial deduction occurs.

6. **Enter a payment**
   - Open Payment Entry and select the approved demo order.
   - Enter positive amount, date, and method; keep the initial status Pending.
   - Show the Dealer Order relationship and Pending status. In a controlled test only, change Payment Status to Successful and show Status becomes Completed. Do not present an unconfirmed payment as Successful.

7. **Track delivery**
   - Create a Delivery against the demo Dealer Order with dispatch and expected dates.
   - Update it through Delivery Status Update and show the new status.

8. **Review reports and dashboard**
   - Open the OrderSphere reports and dashboard.
   - Show order counts/revenue, order/payment/delivery status, low-stock count, and delayed-delivery count.
   - Explain that a new/empty org shows no rows until demo records exist.

## Cleanup and close

- Do not delete or alter existing business records.
- Clean up only the demo records created for this walkthrough, and only after confirming the record list with the org owner.
- Current evidence includes Dealer Registration UI execution and persisted-field verification, Product Management and Order Entry required-field validation without saving, read-only blocker evidence for Payment Entry and both Delivery Flows, rollback-safe workflow checks, 51 passing Apex tests, and successful full-project check-only validation. Five Screen Flow suites remain incomplete; no screenshot files were saved for the latest attempts. The user declined the proposed Order Entry test data. Do not claim the complete UI walkthrough has been performed; obtain specific approval before creating test records or changing a Delivery status.
- Mention that Experience Cloud dealer login is outside the current project scope.

## Initial verification — 2026-12-05, before approvals

- Apex run `707aj00001Xb2Iv`: 51/51 passed; OrderSphere class coverage is 92.52% (235/254 lines).
- Check-only metadata validation `0Afaj00000u2UZdCAM`: 92 components and 50/50 tests passed; no deployment.
- Six active Flow versions were verified, but only Dealer Registration has earlier saved-value UI pass evidence. Product Management valid-save and Payment/Delivery/status UI tests remain blocked or not executed. Order Entry data is verified, but the Flow was not rerun.
- Twelve OrderSphere reports, the Business Overview Dashboard with 11 local components, and four permission-set assignments were verified by read-only APIs. Visual rendering was not verified.
- At that stage the Browser activation diagnostics passed, but the user tab had not been claimed.
- At that stage no new Product, Payment, or Delivery records had been created. The later approved Product Flow execution is recorded below.
- Jest is not applicable because no LWC/Aura files exist. Prettier verification passes after formatting 105 files and excluding three permission-set files to preserve valid Flow references.

This is not a complete end-to-end demo. Keep each unexecuted Flow visibly labeled as blocked/not executed until it is genuinely run and verified.

Final post-format evidence: Apex run `707aj00001Xb9aT` passed 51/51. Check-only validation `0Afaj00000u2WMvCAM` passed 92 components and 50/50 validation tests; no deployment. The formatter's semicolon corruption of Flow access names was caught, corrected, and prevented by the narrow exclusions before the successful validation.

## Approved execution update — 2026-12-05

The authenticated Lightning Home page was verified. Product Management v3 completed successfully and saved the approved inactive TEST Product2 `01taj00000ZgOBRAA3`; its exact values are in the Final Testing Report.

Payment Entry v1 and Delivery Management v1 both presented `ORD-0021` in the Dealer Order selector, but neither rendered a Next/Finish control. Their active metadata specifies `showFooter=true` and a next-element connector; the reason Next is absent is unresolved. No Payment or Delivery was created, no payment details were entered, and Delivery Status Update was not attempted. The order remains Draft and inventory remains unchanged. Do not present these three Flow tests as passed; investigate before proposing any Flow/UI correction, and obtain approval before changing or deploying active metadata.
