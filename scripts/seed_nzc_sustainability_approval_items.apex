Id sourceId = [
    SELECT Id
    FROM StnryAssetEnvrSrc
    WHERE Name = 'MIL'
    LIMIT 1
].Id;

Date monthStart = Date.today().toStartOfMonth().addMonths(-1);
Date monthEnd = monthStart.addMonths(1).addDays(-1);

List<StnryAssetEnrgyUse> recordsToUpsert = new List<StnryAssetEnrgyUse>{
    new StnryAssetEnrgyUse(
        Name = 'NZC Approval - Activity Data Variance Exception',
        External_Id__c = 'NZC-APPROVAL-VARIANCE-' + String.valueOf(monthStart),
        StnryAssetEnvrSrcId = sourceId,
        FuelType = 'Diesel',
        FuelConsumptionUnit = 'Liters',
        FuelConsumption = 9999,
        StartDate = monthStart,
        EndDate = monthEnd
    ),
    new StnryAssetEnrgyUse(
        Name = 'NZC Approval - Data Gap Fill Request',
        External_Id__c = 'NZC-APPROVAL-GAPFILL-' + String.valueOf(monthStart),
        StnryAssetEnvrSrcId = sourceId,
        FuelType = 'NaturalGas',
        FuelConsumptionUnit = 'kWh',
        FuelConsumption = 12000,
        StartDate = monthStart,
        EndDate = monthEnd
    ),
    new StnryAssetEnrgyUse(
        Name = 'NZC Approval - Emission Factor Override',
        External_Id__c = 'NZC-APPROVAL-EF-' + String.valueOf(monthStart),
        StnryAssetEnvrSrcId = sourceId,
        FuelType = 'Refrigerant',
        FuelConsumptionUnit = 'kG',
        FuelConsumption = 1450,
        StartDate = monthStart,
        EndDate = monthEnd
    )
};

upsert recordsToUpsert External_Id__c;

Map<String, StnryAssetEnrgyUse> refreshedByName = new Map<String, StnryAssetEnrgyUse>();
for (StnryAssetEnrgyUse rec : [
    SELECT Id, Name
    FROM StnryAssetEnrgyUse
    WHERE External_Id__c IN :new List<String>{
        recordsToUpsert[0].External_Id__c,
        recordsToUpsert[1].External_Id__c,
        recordsToUpsert[2].External_Id__c
    }
]) {
    refreshedByName.put(rec.Name, rec);
}

List<String> scenarioOrder = new List<String>{
    'NZC Approval - Activity Data Variance Exception',
    'NZC Approval - Data Gap Fill Request',
    'NZC Approval - Emission Factor Override'
};

Integer submitted = 0;
Integer failed = 0;

for (Integer i = 0; i < scenarioOrder.size(); i++) {
    String scenarioName = scenarioOrder[i];
    StnryAssetEnrgyUse target = refreshedByName.get(scenarioName);
    if (target == null) {
        failed++;
        System.debug('Scenario record missing after upsert: ' + scenarioName);
        continue;
    }

    try {
        NZCDataEntryApprovalRoutingService.submitRecordsForApproval(
            new List<Id>{ target.Id },
            'Seeded scenario item for NZC approver demo: ' + scenarioName
        );
        submitted++;
    } catch (Exception e) {
        failed++;
        System.debug('Submit failed for scenario "' + scenarioName + '": ' + e.getMessage());
    }
}

System.debug('NZC sustainability approval seed complete. Submitted=' + submitted + ', Failed=' + failed);
