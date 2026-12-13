# OrderSphere - Features To Demonstrate

Use this list to keep the academic demo accurate. "Verified" describes the cited evidence type; it does not imply that every feature has been accepted through the Screen Flow UI.

| Feature                      | What to show or explain                                                                                        | Evidence / status                                                                                                           |
| ---------------------------- | -------------------------------------------------------------------------------------------------------------- | --------------------------------------------------------------------------------------------------------------------------- |
| Salesforce app navigation    | Accounts, Contacts, Products, Inventory, Dealer Orders, Order Items, Payments, Deliveries, Reports, Dashboards | Live app/navigation inspection                                                                                              |
| Dealer Registration          | Required Account/Contact fields, invalid email, success path, Dealer Type, Account-Contact link                | **UI suite PASS**, active v2 `301aj00004NP31qAAD`; approved test Account `001aj00004NwhIDAAZ`, Contact `003aj00002ekMBxAAM` |
| Product Management form      | Product Name, Product Code, SKU, Product Category, Description, Active                                         | Active v3 `301aj00004MtXr3AAF`; blank Product Name validation **passed**; complete suite **BLOCKED**; no Product2 saved     |
| Product categories           | Seeds, Fertilizers, Pesticides, Farming Equipment                                                              | Rendered dropdown inspection; no product created                                                                            |
| Dealer Order and Order Items | Dealer relationship, product lines, legacy/canonical links, subtotal behavior                                  | Apex regression and transaction-safe checks; Order Entry UI suite **BLOCKED**                                               |
| Approval process             | Pending/Approved/Rejected states and active `Dealer_Order_Approval` process                                    | Live activation inspection and Apex/transaction-safe regression; approval UI walkthrough not claimed                        |
| Inventory deduction          | No deduction before approval; one-time deduction after approval; rejection and insufficient-stock rollback     | Apex/transaction-safe regression; Order Entry UI suite **BLOCKED**                                                          |
| Payment workflow             | Canonical Dealer Order link and Pending/Completed/Failed synchronization                                       | Apex/transaction-safe checks; Payment Entry UI suite **BLOCKED**                                                            |
| Delivery workflow            | Dealer Order relationship, dates, status update behavior                                                       | Apex/transaction-safe checks; both Delivery UI suites **BLOCKED**                                                           |
| Reports and dashboard        | 12 reports and 11 dashboard components                                                                         | API execution succeeded; current data is empty (`NO_DATA`)                                                                  |
| Security posture             | Admin-only assignments; no Delete/View All/Modify All grants in reviewed permissions                           | Read-only permission audit                                                                                                  |
| Regression quality           | Full and focused Apex suites; check-only metadata validation                                                   | Full Apex 51/51; focused 14/14; check-only 94 components and 50/50 tests                                                    |

## Presentation guardrails

- Dealer Registration is the only complete Screen Flow suite currently marked PASS.
- Product Management has one verified required-field assertion, not a successful create test.
- Order Entry, Payment Entry, Delivery Management, and Delivery Status Update have no UI test execution evidence.
- Apex or transaction-safe results must not be described as successful UI Flow tests.
- No Salesforce record changes or deployment are part of the read-only academic presentation.
