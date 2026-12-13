public with sharing class OrderSphereInventoryDeduction {
  public class DeductionException extends Exception {
  }

  @TestVisible
  private static Boolean failAfterInventoryUpdateForTest = false;

  @InvocableMethod(
    label='Deduct Approved Order Inventory'
    description='Locks and revalidates inventory for approved dealer orders before deducting stock.'
  )
  public static void deductInventory(List<Id> dealerOrderIds) {
    if (dealerOrderIds == null || dealerOrderIds.isEmpty()) {
      throw new DeductionException('At least one dealer order ID is required.');
    }

    Set<Id> orderIds = new Set<Id>();
    for (Id orderId : dealerOrderIds) {
      if (orderId == null) {
        throw new DeductionException('A dealer order ID is required.');
      }
      orderIds.add(orderId);
    }

    Savepoint deductionSavepoint = Database.setSavepoint();
    try {
      List<Dealer_Order__c> lockedOrders = [
        SELECT Id, Status__c, Inventory_Deducted__c, Legacy_Order__c
        FROM Dealer_Order__c
        WHERE Id IN :orderIds
        FOR UPDATE
      ];
      if (lockedOrders.size() != orderIds.size()) {
        throw new DeductionException(
          'One or more dealer orders could not be found.'
        );
      }

      Set<Id> eligibleOrderIds = new Set<Id>();
      Map<Id, Id> legacyOrderIdsByDealerOrderId = new Map<Id, Id>();
      for (Dealer_Order__c orderRecord : lockedOrders) {
        if (
          orderRecord.Inventory_Deducted__c ||
          orderRecord.Status__c != 'Approved'
        ) {
          continue;
        }
        if (orderRecord.Legacy_Order__c == null) {
          throw new DeductionException(
            'Every approved dealer order must reference its canonical legacy order.'
          );
        }
        eligibleOrderIds.add(orderRecord.Id);
        legacyOrderIdsByDealerOrderId.put(
          orderRecord.Id,
          orderRecord.Legacy_Order__c
        );
      }
      if (eligibleOrderIds.isEmpty()) {
        return;
      }

      List<Order_Item__c> orderItems = [
        SELECT
          Id,
          Order__c,
          OrderSphere_Dealer_Order__c,
          OrderSphere_Product__c,
          Inventory__c,
          OrderSphere_Quantity__c
        FROM Order_Item__c
        WHERE OrderSphere_Dealer_Order__c IN :eligibleOrderIds
      ];

      Map<Id, Decimal> requestedByInventoryId = new Map<Id, Decimal>();
      Set<Id> ordersWithItems = new Set<Id>();
      for (Order_Item__c orderItem : orderItems) {
        Id dealerOrderId = orderItem.OrderSphere_Dealer_Order__c;
        if (
          orderItem.Order__c == null ||
          orderItem.Order__c != legacyOrderIdsByDealerOrderId.get(dealerOrderId)
        ) {
          throw new DeductionException(
            'Every order item must reference the legacy order mapped to its dealer order.'
          );
        }
        if (
          orderItem.Inventory__c == null ||
          orderItem.OrderSphere_Product__c == null
        ) {
          throw new DeductionException(
            'Every order item must reference a product and inventory record.'
          );
        }
        if (
          orderItem.OrderSphere_Quantity__c == null ||
          orderItem.OrderSphere_Quantity__c <= 0
        ) {
          throw new DeductionException(
            'Every order item must have a quantity greater than zero.'
          );
        }

        Decimal requested = requestedByInventoryId.get(orderItem.Inventory__c);
        requestedByInventoryId.put(
          orderItem.Inventory__c,
          (requested == null ? 0 : requested) +
          orderItem.OrderSphere_Quantity__c
        );
        ordersWithItems.add(dealerOrderId);
      }
      if (ordersWithItems.size() != eligibleOrderIds.size()) {
        throw new DeductionException(
          'Every approved dealer order must contain at least one order item.'
        );
      }

      Set<Id> inventoryIds = requestedByInventoryId.keySet();
      List<Inventory__c> lockedInventory = [
        SELECT Id, Product__c, Available_Quantity__c
        FROM Inventory__c
        WHERE Id IN :inventoryIds
        FOR UPDATE
      ];
      if (lockedInventory.size() != inventoryIds.size()) {
        throw new DeductionException(
          'One or more selected inventory records could not be found.'
        );
      }

      Map<Id, Inventory__c> inventoryById = new Map<Id, Inventory__c>(
        lockedInventory
      );
      for (Order_Item__c orderItem : orderItems) {
        if (
          inventoryById.get(orderItem.Inventory__c).Product__c !=
          orderItem.OrderSphere_Product__c
        ) {
          throw new DeductionException(
            'An order item product does not match its selected inventory record.'
          );
        }
      }

      List<Inventory__c> inventoryUpdates = new List<Inventory__c>();
      for (Inventory__c inventoryRecord : lockedInventory) {
        Decimal requested = requestedByInventoryId.get(inventoryRecord.Id);
        if (
          inventoryRecord.Available_Quantity__c == null ||
          inventoryRecord.Available_Quantity__c < requested
        ) {
          throw new DeductionException(
            'Available inventory is insufficient for the approved order.'
          );
        }
        inventoryUpdates.add(
          new Inventory__c(
            Id = inventoryRecord.Id,
            Available_Quantity__c = inventoryRecord.Available_Quantity__c -
              requested
          )
        );
      }

      List<Dealer_Order__c> orderUpdates = new List<Dealer_Order__c>();
      for (Id orderId : eligibleOrderIds) {
        orderUpdates.add(
          new Dealer_Order__c(Id = orderId, Inventory_Deducted__c = true)
        );
      }

      update inventoryUpdates;
      if (Test.isRunningTest() && failAfterInventoryUpdateForTest) {
        failAfterInventoryUpdateForTest = false;
        throw new DeductionException(
          'Injected failure after inventory update.'
        );
      }
      update orderUpdates;
    } catch (Exception e) {
      Database.rollback(deductionSavepoint);
      if (e instanceof DeductionException) {
        throw e;
      }
      throw new DeductionException(
        'Inventory deduction failed; no inventory deduction was committed. ' +
        e.getMessage()
      );
    }
  }
}
