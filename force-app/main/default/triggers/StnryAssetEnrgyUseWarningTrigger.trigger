trigger StnryAssetEnrgyUseWarningTrigger on StnryAssetEnrgyUse (after insert, after update) {
    if (Trigger.isAfter) {
        if (Trigger.isInsert) {
            StnryAssetEnrgyUseWarningService.handleAfter(Trigger.new, null);
            NZCDataEntryApprovalRoutingService.handleAfter(Trigger.new, null);
        } else if (Trigger.isUpdate) {
            StnryAssetEnrgyUseWarningService.handleAfter(Trigger.new, Trigger.oldMap);
            NZCDataEntryApprovalRoutingService.handleAfter(Trigger.new, Trigger.oldMap);
        }
    }
}
