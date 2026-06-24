trigger StnryAssetEnrgyUseWarningTrigger on StnryAssetEnrgyUse (before update, after insert, after update) {
    if (Trigger.isBefore && Trigger.isUpdate) {
        NZCDataEntryApprovalRoutingService.validateApprovalStatusEditPermission(Trigger.new, Trigger.oldMap);
    } else if (Trigger.isAfter) {
        if (Trigger.isInsert) {
            StnryAssetEnrgyUseWarningService.handleAfter(Trigger.new, null);
            NZCDataEntryApprovalRoutingService.handleAfter(Trigger.new, null);
        } else if (Trigger.isUpdate) {
            StnryAssetEnrgyUseWarningService.handleAfter(Trigger.new, Trigger.oldMap);
            NZCDataEntryApprovalRoutingService.handleAfter(Trigger.new, Trigger.oldMap);
        }
    }
}
