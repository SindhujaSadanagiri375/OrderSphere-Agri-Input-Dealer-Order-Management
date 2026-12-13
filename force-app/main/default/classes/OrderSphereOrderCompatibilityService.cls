public with sharing class OrderSphereOrderCompatibilityService {
  public class OrderCompatibilityException extends Exception {
  }

  public class Request {
    @InvocableVariable(required=true)
    public Id dealerAccountId;

    @InvocableVariable
    public Date orderDate;

    @InvocableVariable(required=true)
    public List<Id> productIds;

    @InvocableVariable(required=true)
    public List<Id> inventoryIds;

    @InvocableVariable(required=true)
    public List<Decimal> quantities;

    @InvocableVariable(required=true)
    public List<Decimal> unitPrices;
  }

  public class Result {
    @InvocableVariable
    public Id dealerOrderId;

    @InvocableVariable
    public Id legacyOrderId;
  }

  private class PreparedLine {
    Id productId;
    Id inventoryId;
    Decimal quantity;
    Decimal unitPrice;
  }

  private class PreparedOrder {
    Id dealerAccountId;
    Date orderDate;
    Decimal totalAmount = 0;
    Id dealerOrderId;
    Id legacyOrderId;
    List<PreparedLine> lines = new List<PreparedLine>();
  }

  @TestVisible
  private static Boolean failAfterHeadersForTest = false;

  @InvocableMethod(
    label='Create OrderSphere Compatible Orders'
    description='Creates a Dealer Order, its legacy Order, and all related order items atomically.'
  )
  public static List<Result> createOrders(List<Request> requests) {
    List<PreparedOrder> preparedOrders = validateAndPrepare(requests);
    Savepoint savepoint = Database.setSavepoint();

    try {
      List<Dealer_Order__c> dealerOrders = new List<Dealer_Order__c>();
      for (PreparedOrder prepared : preparedOrders) {
        dealerOrders.add(
          new Dealer_Order__c(
            Dealer__c = prepared.dealerAccountId,
            Order_Date__c = prepared.orderDate,
            Status__c = 'Draft',
            Total_Amount__c = prepared.totalAmount
          )
        );
      }
      insert dealerOrders;

      List<Order__c> legacyOrders = new List<Order__c>();
      for (Integer i = 0; i < preparedOrders.size(); i++) {
        PreparedOrder prepared = preparedOrders[i];
        prepared.dealerOrderId = dealerOrders[i].Id;
        legacyOrders.add(
          new Order__c(
            Order_Status__c = 'Draft',
            OrderSphere_Dealer_Order_Key__c = String.valueOf(
              prepared.dealerOrderId
            )
          )
        );
      }
      insert legacyOrders;

      List<Dealer_Order__c> dealerOrderUpdates = new List<Dealer_Order__c>();
      Set<Id> dealerOrderIds = new Set<Id>();
      Set<Id> legacyOrderIds = new Set<Id>();
      for (Integer i = 0; i < preparedOrders.size(); i++) {
        PreparedOrder prepared = preparedOrders[i];
        prepared.legacyOrderId = legacyOrders[i].Id;
        dealerOrderIds.add(prepared.dealerOrderId);
        legacyOrderIds.add(prepared.legacyOrderId);
        dealerOrderUpdates.add(
          new Dealer_Order__c(
            Id = prepared.dealerOrderId,
            Legacy_Order__c = prepared.legacyOrderId,
            Legacy_Order_Key__c = String.valueOf(prepared.legacyOrderId)
          )
        );
      }
      update dealerOrderUpdates;

      List<Dealer_Order__c> persistedDealerOrders = [
        SELECT Id, Legacy_Order__c, Legacy_Order_Key__c
        FROM Dealer_Order__c
        WHERE Id IN :dealerOrderIds
      ];
      List<Order__c> persistedLegacyOrders = [
        SELECT Id, OrderSphere_Dealer_Order_Key__c
        FROM Order__c
        WHERE Id IN :legacyOrderIds
      ];
      validateMappings(persistedDealerOrders, persistedLegacyOrders);

      if (Test.isRunningTest() && failAfterHeadersForTest) {
        failAfterHeadersForTest = false;
        throw new OrderCompatibilityException(
          'Injected failure before order item creation.'
        );
      }

      List<Order_Item__c> orderItems = new List<Order_Item__c>();
      for (PreparedOrder prepared : preparedOrders) {
        for (PreparedLine line : prepared.lines) {
          orderItems.add(
            new Order_Item__c(
              Order__c = prepared.legacyOrderId,
              OrderSphere_Dealer_Order__c = prepared.dealerOrderId,
              OrderSphere_Product__c = line.productId,
              Inventory__c = line.inventoryId,
              OrderSphere_Quantity__c = line.quantity,
              Unit_Price__c = line.unitPrice
            )
          );
        }
      }
      insert orderItems;

      List<Result> results = new List<Result>();
      for (PreparedOrder prepared : preparedOrders) {
        Result result = new Result();
        result.dealerOrderId = prepared.dealerOrderId;
        result.legacyOrderId = prepared.legacyOrderId;
        results.add(result);
      }
      return results;
    } catch (Exception e) {
      Database.rollback(savepoint);
      throw new OrderCompatibilityException(
        'Order creation failed; all compatibility records were rolled back. ' +
        e.getMessage()
      );
    }
  }

  private static List<PreparedOrder> validateAndPrepare(
    List<Request> requests
  ) {
    if (requests == null || requests.isEmpty()) {
      throw new OrderCompatibilityException(
        'At least one order request is required.'
      );
    }

    List<PreparedOrder> preparedOrders = new List<PreparedOrder>();
    Set<Id> dealerAccountIds = new Set<Id>();
    Set<Id> productIds = new Set<Id>();
    Set<Id> inventoryIds = new Set<Id>();
    Map<Id, Decimal> requestedByInventoryId = new Map<Id, Decimal>();

    for (Request request : requests) {
      if (request == null || request.dealerAccountId == null) {
        throw new OrderCompatibilityException(
          'A dealer Account is required for every order.'
        );
      }
      if (
        request.productIds == null ||
        request.inventoryIds == null ||
        request.quantities == null ||
        request.unitPrices == null ||
        request.productIds.isEmpty() ||
        request.productIds.size() != request.inventoryIds.size() ||
        request.productIds.size() != request.quantities.size() ||
        request.productIds.size() != request.unitPrices.size()
      ) {
        throw new OrderCompatibilityException(
          'Each order requires matching, non-empty product, inventory, quantity, and unit-price lists.'
        );
      }

      PreparedOrder prepared = new PreparedOrder();
      prepared.dealerAccountId = request.dealerAccountId;
      prepared.orderDate = request.orderDate == null
        ? Date.today()
        : request.orderDate;
      dealerAccountIds.add(request.dealerAccountId);

      for (Integer i = 0; i < request.productIds.size(); i++) {
        Id productId = request.productIds[i];
        Id inventoryId = request.inventoryIds[i];
        Decimal quantity = request.quantities[i];
        Decimal unitPrice = request.unitPrices[i];
        if (productId == null || inventoryId == null) {
          throw new OrderCompatibilityException(
            'Every order item requires a product and inventory record.'
          );
        }
        if (
          quantity == null ||
          quantity <= 0 ||
          quantity != quantity.setScale(2)
        ) {
          throw new OrderCompatibilityException(
            'Every order item quantity must be positive with at most two decimal places.'
          );
        }
        if (
          unitPrice == null ||
          unitPrice <= 0 ||
          unitPrice != unitPrice.setScale(2)
        ) {
          throw new OrderCompatibilityException(
            'Every order item unit price must be positive with at most two decimal places.'
          );
        }

        PreparedLine line = new PreparedLine();
        line.productId = productId;
        line.inventoryId = inventoryId;
        line.quantity = quantity;
        line.unitPrice = unitPrice;
        prepared.lines.add(line);

        productIds.add(productId);
        inventoryIds.add(inventoryId);
        Decimal lineTotal = (quantity * unitPrice)
          .setScale(2, RoundingMode.HALF_UP);
        prepared.totalAmount += lineTotal;

        Decimal requested = requestedByInventoryId.get(inventoryId);
        requestedByInventoryId.put(
          inventoryId,
          (requested == null ? 0 : requested) + quantity
        );
      }
      preparedOrders.add(prepared);
    }

    Set<Id> foundDealerIds = new Map<Id, Account>(
        [
          SELECT Id
          FROM Account
          WHERE Id IN :dealerAccountIds
        ]
      )
      .keySet();
    if (foundDealerIds.size() != dealerAccountIds.size()) {
      throw new OrderCompatibilityException(
        'One or more dealer Accounts could not be found.'
      );
    }

    Map<Id, Product2> productsById = new Map<Id, Product2>(
      [
        SELECT Id, IsActive
        FROM Product2
        WHERE Id IN :productIds
      ]
    );
    if (productsById.size() != productIds.size()) {
      throw new OrderCompatibilityException(
        'One or more products could not be found.'
      );
    }
    for (Product2 product : productsById.values()) {
      if (!product.IsActive) {
        throw new OrderCompatibilityException(
          'Every selected product must be active.'
        );
      }
    }

    Map<Id, Inventory__c> inventoryById = new Map<Id, Inventory__c>(
      [
        SELECT Id, Product__c, Available_Quantity__c
        FROM Inventory__c
        WHERE Id IN :inventoryIds
      ]
    );
    if (inventoryById.size() != inventoryIds.size()) {
      throw new OrderCompatibilityException(
        'One or more inventory records could not be found.'
      );
    }
    for (PreparedOrder prepared : preparedOrders) {
      for (PreparedLine line : prepared.lines) {
        Inventory__c inventoryRecord = inventoryById.get(line.inventoryId);
        if (inventoryRecord.Product__c != line.productId) {
          throw new OrderCompatibilityException(
            'An order item product does not match its selected inventory record.'
          );
        }
      }
    }
    for (Id inventoryId : requestedByInventoryId.keySet()) {
      Inventory__c inventoryRecord = inventoryById.get(inventoryId);
      if (
        inventoryRecord.Available_Quantity__c == null ||
        inventoryRecord.Available_Quantity__c <
        requestedByInventoryId.get(inventoryId)
      ) {
        throw new OrderCompatibilityException(
          'Available inventory is insufficient for the requested orders.'
        );
      }
    }

    return preparedOrders;
  }

  @TestVisible
  private static void validateMappings(
    List<Dealer_Order__c> dealerOrders,
    List<Order__c> legacyOrders
  ) {
    if (
      dealerOrders == null ||
      legacyOrders == null ||
      dealerOrders.size() != legacyOrders.size()
    ) {
      throw new OrderCompatibilityException(
        'Dealer and legacy order mappings are incomplete.'
      );
    }

    Map<String, Dealer_Order__c> dealerById = new Map<String, Dealer_Order__c>();
    Set<Id> mappedLegacyIds = new Set<Id>();
    for (Dealer_Order__c dealerOrder : dealerOrders) {
      if (
        dealerOrder.Id == null ||
        dealerById.containsKey(String.valueOf(dealerOrder.Id))
      ) {
        throw new OrderCompatibilityException(
          'A dealer order appears more than once in the mapping.'
        );
      }
      if (
        dealerOrder.Legacy_Order__c == null ||
        dealerOrder.Legacy_Order_Key__c !=
        String.valueOf(dealerOrder.Legacy_Order__c)
      ) {
        throw new OrderCompatibilityException(
          'A dealer order has a missing or mismatched legacy order mapping.'
        );
      }
      if (!mappedLegacyIds.add(dealerOrder.Legacy_Order__c)) {
        throw new OrderCompatibilityException(
          'A legacy order is mapped to more than one dealer order.'
        );
      }
      dealerById.put(String.valueOf(dealerOrder.Id), dealerOrder);
    }

    Set<Id> legacyIds = new Set<Id>();
    Set<String> mappedDealerIds = new Set<String>();
    for (Order__c legacyOrder : legacyOrders) {
      if (legacyOrder.Id == null || !legacyIds.add(legacyOrder.Id)) {
        throw new OrderCompatibilityException(
          'A legacy order appears more than once in the mapping.'
        );
      }
      String dealerOrderKey = legacyOrder.OrderSphere_Dealer_Order_Key__c;
      Dealer_Order__c mappedDealerOrder = dealerById.get(dealerOrderKey);
      if (
        mappedDealerOrder == null ||
        mappedDealerOrder.Legacy_Order__c != legacyOrder.Id ||
        !mappedDealerIds.add(dealerOrderKey)
      ) {
        throw new OrderCompatibilityException(
          'A legacy order has a missing, duplicate, or mismatched dealer order mapping.'
        );
      }
    }
    if (mappedDealerIds.size() != dealerById.size()) {
      throw new OrderCompatibilityException(
        'Every dealer order must map to exactly one legacy order.'
      );
    }
  }
}
