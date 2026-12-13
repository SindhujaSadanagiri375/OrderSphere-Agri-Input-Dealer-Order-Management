@IsTest
private class OrderSphereInventoryDeductionTest {
  private static Account createDealer() {
    Account dealer = new Account(Name = 'Inventory Deduction Test Dealer');
    insert dealer;
    return dealer;
  }

  private static Product2 createProduct(String name) {
    Product2 product = new Product2(Name = name, IsActive = true);
    insert product;
    return product;
  }

  private static Dealer_Order__c createOrder(
    Account dealer,
    String status,
    Boolean inventoryDeducted
  ) {
    Dealer_Order__c dealerOrder = new Dealer_Order__c(
      Dealer__c = dealer.Id,
      Order_Date__c = Date.today(),
      Status__c = status,
      Total_Amount__c = 100,
      Inventory_Deducted__c = inventoryDeducted
    );
    insert dealerOrder;

    Order__c legacyOrder = new Order__c(
      Order_Status__c = 'Draft',
      OrderSphere_Dealer_Order_Key__c = String.valueOf(dealerOrder.Id)
    );
    insert legacyOrder;

    dealerOrder.Legacy_Order__c = legacyOrder.Id;
    dealerOrder.Legacy_Order_Key__c = String.valueOf(legacyOrder.Id);
    update dealerOrder;
    return dealerOrder;
  }

  private static Inventory__c createInventory(
    Product2 product,
    Decimal available
  ) {
    Inventory__c inventoryRecord = new Inventory__c(
      Product__c = product.Id,
      Available_Quantity__c = available,
      Warehouse__c = 'Test Warehouse'
    );
    insert inventoryRecord;
    return inventoryRecord;
  }

  private static void createOrderItem(
    Dealer_Order__c dealerOrder,
    Product2 product,
    Inventory__c inventoryRecord,
    Decimal quantity
  ) {
    insert new Order_Item__c(
      Order__c = dealerOrder.Legacy_Order__c,
      OrderSphere_Dealer_Order__c = dealerOrder.Id,
      OrderSphere_Product__c = product.Id,
      Inventory__c = inventoryRecord.Id,
      OrderSphere_Quantity__c = quantity,
      Unit_Price__c = 10
    );
  }

  @IsTest
  static void deductsAggregatedQuantitiesOnlyOnce() {
    Account dealer = createDealer();
    Product2 product = createProduct('Deduction Product');
    Inventory__c inventoryRecord = createInventory(product, 10);
    Dealer_Order__c dealerOrder = createOrder(dealer, 'Approved', false);
    createOrderItem(dealerOrder, product, inventoryRecord, 2);
    createOrderItem(dealerOrder, product, inventoryRecord, 3);

    Test.startTest();
    OrderSphereInventoryDeduction.deductInventory(
      new List<Id>{ dealerOrder.Id }
    );
    OrderSphereInventoryDeduction.deductInventory(
      new List<Id>{ dealerOrder.Id }
    );
    Test.stopTest();

    Inventory__c updatedInventory = [
      SELECT Available_Quantity__c
      FROM Inventory__c
      WHERE Id = :inventoryRecord.Id
    ];
    Dealer_Order__c updatedOrder = [
      SELECT Inventory_Deducted__c
      FROM Dealer_Order__c
      WHERE Id = :dealerOrder.Id
    ];
    System.assertEquals(5, updatedInventory.Available_Quantity__c);
    System.assertEquals(true, updatedOrder.Inventory_Deducted__c);
  }

  @IsTest
  static void insufficientStockDoesNotPartiallyDeduct() {
    Account dealer = createDealer();
    Product2 firstProduct = createProduct('Sufficient Stock Product');
    Product2 secondProduct = createProduct('Insufficient Stock Product');
    Inventory__c firstInventory = createInventory(firstProduct, 10);
    Inventory__c secondInventory = createInventory(secondProduct, 2);
    Dealer_Order__c dealerOrder = createOrder(dealer, 'Approved', false);
    createOrderItem(dealerOrder, firstProduct, firstInventory, 3);
    createOrderItem(dealerOrder, secondProduct, secondInventory, 5);

    Boolean failedAsExpected = false;
    Test.startTest();
    try {
      OrderSphereInventoryDeduction.deductInventory(
        new List<Id>{ dealerOrder.Id }
      );
    } catch (OrderSphereInventoryDeduction.DeductionException e) {
      failedAsExpected = e.getMessage().contains('insufficient');
    }
    Test.stopTest();

    Set<Id> inventoryIds = new Set<Id>{ firstInventory.Id, secondInventory.Id };
    Map<Id, Inventory__c> inventoryById = new Map<Id, Inventory__c>(
      [
        SELECT Id, Available_Quantity__c
        FROM Inventory__c
        WHERE Id IN :inventoryIds
      ]
    );
    Dealer_Order__c unchangedOrder = [
      SELECT Inventory_Deducted__c
      FROM Dealer_Order__c
      WHERE Id = :dealerOrder.Id
    ];
    System.assertEquals(true, failedAsExpected);
    System.assertEquals(
      10,
      inventoryById.get(firstInventory.Id).Available_Quantity__c
    );
    System.assertEquals(
      2,
      inventoryById.get(secondInventory.Id).Available_Quantity__c
    );
    System.assertEquals(false, unchangedOrder.Inventory_Deducted__c);
  }

  @IsTest
  static void ignoresOrdersThatAreNotApproved() {
    Account dealer = createDealer();
    Product2 product = createProduct('Non-approved Order Product');
    Inventory__c inventoryRecord = createInventory(product, 20);
    List<Dealer_Order__c> dealerOrders = new List<Dealer_Order__c>();
    for (
      String status : new List<String>{
        'Draft',
        'Submitted',
        'Pending Approval',
        'Rejected'
      }
    ) {
      Dealer_Order__c dealerOrder = createOrder(dealer, status, false);
      createOrderItem(dealerOrder, product, inventoryRecord, 2);
      dealerOrders.add(dealerOrder);
    }
    List<Id> dealerOrderIds = new List<Id>();
    for (Dealer_Order__c dealerOrder : dealerOrders) {
      dealerOrderIds.add(dealerOrder.Id);
    }

    Test.startTest();
    OrderSphereInventoryDeduction.deductInventory(dealerOrderIds);
    Test.stopTest();

    System.assertEquals(
      20,
      [
        SELECT Available_Quantity__c
        FROM Inventory__c
        WHERE Id = :inventoryRecord.Id
      ]
      .Available_Quantity__c
    );
    for (Dealer_Order__c dealerOrder : [
      SELECT Inventory_Deducted__c
      FROM Dealer_Order__c
      WHERE Id IN :dealerOrderIds
    ]) {
      System.assertEquals(false, dealerOrder.Inventory_Deducted__c);
    }
  }

  @IsTest
  static void rejectsAnItemWithMismatchedLegacyOrder() {
    Account dealer = createDealer();
    Product2 product = createProduct('Mismatched Order Product');
    Inventory__c inventoryRecord = createInventory(product, 8);
    Dealer_Order__c canonicalOrder = createOrder(dealer, 'Approved', false);
    Dealer_Order__c otherOrder = createOrder(dealer, 'Draft', false);
    insert new Order_Item__c(
      Order__c = otherOrder.Legacy_Order__c,
      OrderSphere_Dealer_Order__c = canonicalOrder.Id,
      OrderSphere_Product__c = product.Id,
      Inventory__c = inventoryRecord.Id,
      OrderSphere_Quantity__c = 2,
      Unit_Price__c = 10
    );

    Boolean failedAsExpected = false;
    Test.startTest();
    try {
      OrderSphereInventoryDeduction.deductInventory(
        new List<Id>{ canonicalOrder.Id }
      );
    } catch (OrderSphereInventoryDeduction.DeductionException e) {
      failedAsExpected = e.getMessage().contains('legacy order mapped');
    }
    Test.stopTest();

    System.assertEquals(true, failedAsExpected);
    System.assertEquals(
      8,
      [
        SELECT Available_Quantity__c
        FROM Inventory__c
        WHERE Id = :inventoryRecord.Id
      ]
      .Available_Quantity__c
    );
    System.assertEquals(
      false,
      [
        SELECT Inventory_Deducted__c
        FROM Dealer_Order__c
        WHERE Id = :canonicalOrder.Id
      ]
      .Inventory_Deducted__c
    );
  }

  @IsTest
  static void rollsBackInventoryWhenLaterUpdateFails() {
    Account dealer = createDealer();
    Product2 product = createProduct('Rollback Product');
    Inventory__c inventoryRecord = createInventory(product, 10);
    Dealer_Order__c dealerOrder = createOrder(dealer, 'Approved', false);
    createOrderItem(dealerOrder, product, inventoryRecord, 4);
    OrderSphereInventoryDeduction.failAfterInventoryUpdateForTest = true;

    Boolean rolledBack = false;
    Test.startTest();
    try {
      OrderSphereInventoryDeduction.deductInventory(
        new List<Id>{ dealerOrder.Id }
      );
    } catch (OrderSphereInventoryDeduction.DeductionException e) {
      rolledBack = e.getMessage()
        .contains('Injected failure after inventory update');
    } finally {
      OrderSphereInventoryDeduction.failAfterInventoryUpdateForTest = false;
    }
    Test.stopTest();

    System.assertEquals(true, rolledBack);
    System.assertEquals(
      10,
      [
        SELECT Available_Quantity__c
        FROM Inventory__c
        WHERE Id = :inventoryRecord.Id
      ]
      .Available_Quantity__c
    );
    System.assertEquals(
      false,
      [
        SELECT Inventory_Deducted__c
        FROM Dealer_Order__c
        WHERE Id = :dealerOrder.Id
      ]
      .Inventory_Deducted__c
    );
  }

  @IsTest
  static void rejectsInvalidOrderIdsAndMissingOrders() {
    Boolean nullListRejected = false;
    try {
      OrderSphereInventoryDeduction.deductInventory(null);
    } catch (OrderSphereInventoryDeduction.DeductionException e) {
      nullListRejected = e.getMessage()
        .contains('At least one dealer order ID');
    }
    System.assertEquals(true, nullListRejected);

    Boolean emptyListRejected = false;
    try {
      OrderSphereInventoryDeduction.deductInventory(new List<Id>());
    } catch (OrderSphereInventoryDeduction.DeductionException e) {
      emptyListRejected = e.getMessage()
        .contains('At least one dealer order ID');
    }
    System.assertEquals(true, emptyListRejected);

    Boolean nullIdRejected = false;
    try {
      OrderSphereInventoryDeduction.deductInventory(new List<Id>{ null });
    } catch (OrderSphereInventoryDeduction.DeductionException e) {
      nullIdRejected = e.getMessage().contains('A dealer order ID is required');
    }
    System.assertEquals(true, nullIdRejected);

    Account dealer = createDealer();
    Boolean missingOrderRejected = false;
    try {
      OrderSphereInventoryDeduction.deductInventory(new List<Id>{ dealer.Id });
    } catch (OrderSphereInventoryDeduction.DeductionException e) {
      missingOrderRejected = e.getMessage().contains('could not be found');
    }
    System.assertEquals(true, missingOrderRejected);
  }

  @IsTest
  static void rejectsApprovedOrdersWithoutLegacyOrderOrItems() {
    Account dealer = createDealer();
    Dealer_Order__c unmappedOrder = new Dealer_Order__c(
      Dealer__c = dealer.Id,
      Order_Date__c = Date.today(),
      Status__c = 'Approved'
    );
    insert unmappedOrder;

    Boolean missingLegacyRejected = false;
    try {
      OrderSphereInventoryDeduction.deductInventory(
        new List<Id>{ unmappedOrder.Id }
      );
    } catch (OrderSphereInventoryDeduction.DeductionException e) {
      missingLegacyRejected = e.getMessage().contains('canonical legacy order');
    }
    System.assertEquals(true, missingLegacyRejected);

    Dealer_Order__c emptyOrder = createOrder(dealer, 'Approved', false);
    Boolean missingItemsRejected = false;
    try {
      OrderSphereInventoryDeduction.deductInventory(
        new List<Id>{ emptyOrder.Id }
      );
    } catch (OrderSphereInventoryDeduction.DeductionException e) {
      missingItemsRejected = e.getMessage().contains('at least one order item');
    }
    System.assertEquals(true, missingItemsRejected);
  }

  @IsTest
  static void rejectsOrderItemsWithMissingReferencesInvalidQuantityAndWrongProduct() {
    Account dealer = createDealer();
    Product2 selectedProduct = createProduct('Selected Product');
    Product2 inventoryProduct = createProduct('Inventory Product');
    Inventory__c inventoryRecord = createInventory(inventoryProduct, 10);
    Dealer_Order__c dealerOrder = createOrder(dealer, 'Approved', false);

    Order_Item__c item = new Order_Item__c(
      Order__c = dealerOrder.Legacy_Order__c,
      OrderSphere_Dealer_Order__c = dealerOrder.Id,
      OrderSphere_Quantity__c = 1
    );
    insert item;

    Boolean missingReferencesRejected = false;
    try {
      OrderSphereInventoryDeduction.deductInventory(
        new List<Id>{ dealerOrder.Id }
      );
    } catch (OrderSphereInventoryDeduction.DeductionException e) {
      missingReferencesRejected = e.getMessage()
        .contains('product and inventory');
    }
    System.assertEquals(true, missingReferencesRejected);

    update new Order_Item__c(
      Id = item.Id,
      OrderSphere_Product__c = selectedProduct.Id,
      Inventory__c = inventoryRecord.Id,
      OrderSphere_Quantity__c = 0
    );

    Boolean invalidQuantityRejected = false;
    try {
      OrderSphereInventoryDeduction.deductInventory(
        new List<Id>{ dealerOrder.Id }
      );
    } catch (OrderSphereInventoryDeduction.DeductionException e) {
      invalidQuantityRejected = e.getMessage()
        .contains('quantity greater than zero');
    }
    System.assertEquals(true, invalidQuantityRejected);

    update new Order_Item__c(Id = item.Id, OrderSphere_Quantity__c = 1);

    Boolean mismatchedProductRejected = false;
    try {
      OrderSphereInventoryDeduction.deductInventory(
        new List<Id>{ dealerOrder.Id }
      );
    } catch (OrderSphereInventoryDeduction.DeductionException e) {
      mismatchedProductRejected = e.getMessage()
        .contains('product does not match');
    }
    System.assertEquals(true, mismatchedProductRejected);
    System.assertEquals(
      10,
      [
        SELECT Available_Quantity__c
        FROM Inventory__c
        WHERE Id = :inventoryRecord.Id
      ]
      .Available_Quantity__c
    );
  }
}
