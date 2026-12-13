@IsTest
private class OrderSphereOrderCompatibilityServiceTest {
  private static Account createDealer() {
    Account dealer = new Account(Name = 'Compatibility Test Dealer');
    insert dealer;
    return dealer;
  }

  private static Product2 createProduct(String name) {
    Product2 product = new Product2(Name = name, IsActive = true);
    insert product;
    return product;
  }

  private static Inventory__c createInventory(
    Product2 product,
    Decimal available
  ) {
    Inventory__c inventoryRecord = new Inventory__c(
      Product__c = product.Id,
      Available_Quantity__c = available,
      Warehouse__c = 'Compatibility Test Warehouse'
    );
    insert inventoryRecord;
    return inventoryRecord;
  }

  private static OrderSphereOrderCompatibilityService.Request createRequest(
    Account dealer,
    List<Product2> products,
    List<Inventory__c> inventoryRecords,
    List<Decimal> quantities,
    List<Decimal> unitPrices
  ) {
    OrderSphereOrderCompatibilityService.Request request = new OrderSphereOrderCompatibilityService.Request();
    request.dealerAccountId = dealer.Id;
    request.orderDate = Date.newInstance(2026, 12, 3);
    request.productIds = new List<Id>();
    request.inventoryIds = new List<Id>();
    for (Product2 product : products) {
      request.productIds.add(product.Id);
    }
    for (Inventory__c inventoryRecord : inventoryRecords) {
      request.inventoryIds.add(inventoryRecord.Id);
    }
    request.quantities = quantities;
    request.unitPrices = unitPrices;
    return request;
  }

  @IsTest
  static void createsMappedHeadersAndAllOrderItems() {
    Account dealer = createDealer();
    Product2 firstProduct = createProduct('Compatibility Product One');
    Product2 secondProduct = createProduct('Compatibility Product Two');
    Inventory__c firstInventory = createInventory(firstProduct, 20);
    Inventory__c secondInventory = createInventory(secondProduct, 30);
    List<OrderSphereOrderCompatibilityService.Request> requests = new List<OrderSphereOrderCompatibilityService.Request>{
      createRequest(
        dealer,
        new List<Product2>{ firstProduct, secondProduct },
        new List<Inventory__c>{ firstInventory, secondInventory },
        new List<Decimal>{ 2, 3 },
        new List<Decimal>{ 10, 12 }
      )
    };

    Test.startTest();
    List<OrderSphereOrderCompatibilityService.Result> results = OrderSphereOrderCompatibilityService.createOrders(
      requests
    );
    Test.stopTest();

    System.assertEquals(1, results.size());
    Dealer_Order__c dealerOrder = [
      SELECT
        Id,
        Dealer__c,
        Order_Date__c,
        Status__c,
        Total_Amount__c,
        Legacy_Order__c,
        Legacy_Order_Key__c,
        Inventory_Deducted__c
      FROM Dealer_Order__c
      WHERE Id = :results[0].dealerOrderId
    ];
    Order__c legacyOrder = [
      SELECT Id, Order_Status__c, OrderSphere_Dealer_Order_Key__c
      FROM Order__c
      WHERE Id = :results[0].legacyOrderId
    ];
    List<Order_Item__c> items = [
      SELECT
        Order__c,
        OrderSphere_Dealer_Order__c,
        OrderSphere_Product__c,
        Inventory__c,
        OrderSphere_Quantity__c,
        Unit_Price__c,
        Subtotal__c
      FROM Order_Item__c
      WHERE OrderSphere_Dealer_Order__c = :dealerOrder.Id
    ];

    System.assertEquals(dealer.Id, dealerOrder.Dealer__c);
    System.assertEquals(
      Date.newInstance(2026, 12, 3),
      dealerOrder.Order_Date__c
    );
    System.assertEquals('Draft', dealerOrder.Status__c);
    System.assertEquals(56, dealerOrder.Total_Amount__c);
    System.assertEquals(legacyOrder.Id, dealerOrder.Legacy_Order__c);
    System.assertEquals(
      String.valueOf(legacyOrder.Id),
      dealerOrder.Legacy_Order_Key__c
    );
    System.assertEquals('Draft', legacyOrder.Order_Status__c);
    System.assertEquals(
      String.valueOf(dealerOrder.Id),
      legacyOrder.OrderSphere_Dealer_Order_Key__c
    );
    System.assertEquals(2, items.size());
    for (Order_Item__c item : items) {
      System.assertEquals(legacyOrder.Id, item.Order__c);
      System.assertEquals(dealerOrder.Id, item.OrderSphere_Dealer_Order__c);
      System.assert(item.Subtotal__c != null);
    }
    System.assertEquals(20, firstInventory.Available_Quantity__c);
    System.assertEquals(30, secondInventory.Available_Quantity__c);
    System.assertEquals(false, dealerOrder.Inventory_Deducted__c);
  }

  @IsTest
  static void rejectsDuplicateOrderMappings() {
    Account dealer = createDealer();
    Dealer_Order__c firstDealerOrder = new Dealer_Order__c(
      Dealer__c = dealer.Id,
      Order_Date__c = Date.today(),
      Status__c = 'Draft'
    );
    Dealer_Order__c secondDealerOrder = new Dealer_Order__c(
      Dealer__c = dealer.Id,
      Order_Date__c = Date.today(),
      Status__c = 'Draft'
    );
    insert new List<Dealer_Order__c>{ firstDealerOrder, secondDealerOrder };

    Order__c legacyOrder = new Order__c(Order_Status__c = 'Draft');
    insert legacyOrder;
    firstDealerOrder.Legacy_Order__c = legacyOrder.Id;
    firstDealerOrder.Legacy_Order_Key__c = String.valueOf(legacyOrder.Id);
    secondDealerOrder.Legacy_Order__c = legacyOrder.Id;
    secondDealerOrder.Legacy_Order_Key__c = String.valueOf(legacyOrder.Id);

    Boolean rejected = false;
    try {
      OrderSphereOrderCompatibilityService.validateMappings(
        new List<Dealer_Order__c>{ firstDealerOrder, secondDealerOrder },
        new List<Order__c>{ legacyOrder, legacyOrder }
      );
    } catch (OrderSphereOrderCompatibilityService.OrderCompatibilityException e) {
      rejected = e.getMessage().contains('more than one dealer order');
    }
    System.assertEquals(true, rejected);
  }

  @IsTest
  static void rejectsMismatchedCrossReferenceKeys() {
    Account dealer = createDealer();
    Dealer_Order__c dealerOrder = new Dealer_Order__c(
      Dealer__c = dealer.Id,
      Order_Date__c = Date.today(),
      Status__c = 'Draft'
    );
    insert dealerOrder;
    Order__c legacyOrder = new Order__c(
      Order_Status__c = 'Draft',
      OrderSphere_Dealer_Order_Key__c = String.valueOf(dealerOrder.Id)
    );
    insert legacyOrder;
    dealerOrder.Legacy_Order__c = legacyOrder.Id;
    dealerOrder.Legacy_Order_Key__c = String.valueOf(legacyOrder.Id);

    Boolean rejected = false;
    try {
      OrderSphereOrderCompatibilityService.validateMappings(
        new List<Dealer_Order__c>{ dealerOrder },
        new List<Order__c>{
          new Order__c(
            Id = legacyOrder.Id,
            OrderSphere_Dealer_Order_Key__c = '001000000000001AAA'
          )
        }
      );
    } catch (OrderSphereOrderCompatibilityService.OrderCompatibilityException e) {
      rejected = e.getMessage().contains('mismatched dealer order mapping');
    }
    System.assertEquals(true, rejected);
  }

  @IsTest
  static void rejectsInvalidInputBeforeCreatingHeaders() {
    Account dealer = createDealer();
    Product2 product = createProduct('Invalid Input Product');
    Inventory__c inventoryRecord = createInventory(product, 10);
    OrderSphereOrderCompatibilityService.Request request = createRequest(
      dealer,
      new List<Product2>{ product },
      new List<Inventory__c>{ inventoryRecord },
      new List<Decimal>{ 0 },
      new List<Decimal>{ 10 }
    );

    Boolean rejected = false;
    try {
      OrderSphereOrderCompatibilityService.createOrders(
        new List<OrderSphereOrderCompatibilityService.Request>{ request }
      );
    } catch (OrderSphereOrderCompatibilityService.OrderCompatibilityException e) {
      rejected = e.getMessage().contains('quantity must be positive');
    }
    System.assertEquals(true, rejected);
    System.assertEquals(0, [SELECT COUNT() FROM Dealer_Order__c]);
    System.assertEquals(0, [SELECT COUNT() FROM Order__c]);
    System.assertEquals(0, [SELECT COUNT() FROM Order_Item__c]);
  }

  @IsTest
  static void rejectsProductInventoryMismatch() {
    Account dealer = createDealer();
    Product2 selectedProduct = createProduct('Selected Compatibility Product');
    Product2 inventoryProduct = createProduct(
      'Mismatched Compatibility Product'
    );
    Inventory__c inventoryRecord = createInventory(inventoryProduct, 10);
    OrderSphereOrderCompatibilityService.Request request = createRequest(
      dealer,
      new List<Product2>{ selectedProduct },
      new List<Inventory__c>{ inventoryRecord },
      new List<Decimal>{ 1 },
      new List<Decimal>{ 10 }
    );

    Boolean rejected = false;
    try {
      OrderSphereOrderCompatibilityService.createOrders(
        new List<OrderSphereOrderCompatibilityService.Request>{ request }
      );
    } catch (OrderSphereOrderCompatibilityService.OrderCompatibilityException e) {
      rejected = e.getMessage().contains('does not match');
    }
    System.assertEquals(true, rejected);
    System.assertEquals(0, [SELECT COUNT() FROM Dealer_Order__c]);
    System.assertEquals(0, [SELECT COUNT() FROM Order__c]);
    System.assertEquals(0, [SELECT COUNT() FROM Order_Item__c]);
  }

  @IsTest
  static void rollsBackAllHeadersWhenItemCreationFails() {
    Account dealer = createDealer();
    Product2 product = createProduct('Rollback Compatibility Product');
    Inventory__c inventoryRecord = createInventory(product, 10);
    OrderSphereOrderCompatibilityService.Request request = createRequest(
      dealer,
      new List<Product2>{ product },
      new List<Inventory__c>{ inventoryRecord },
      new List<Decimal>{ 1 },
      new List<Decimal>{ 10 }
    );
    OrderSphereOrderCompatibilityService.failAfterHeadersForTest = true;

    Boolean rolledBack = false;
    try {
      OrderSphereOrderCompatibilityService.createOrders(
        new List<OrderSphereOrderCompatibilityService.Request>{ request }
      );
    } catch (OrderSphereOrderCompatibilityService.OrderCompatibilityException e) {
      rolledBack =
        e.getMessage().contains('all compatibility records were rolled back') &&
        e.getMessage().contains('Injected failure before order item creation.');
    } finally {
      OrderSphereOrderCompatibilityService.failAfterHeadersForTest = false;
    }

    System.assertEquals(true, rolledBack);
    System.assertEquals(0, [SELECT COUNT() FROM Dealer_Order__c]);
    System.assertEquals(0, [SELECT COUNT() FROM Order__c]);
    System.assertEquals(0, [SELECT COUNT() FROM Order_Item__c]);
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
