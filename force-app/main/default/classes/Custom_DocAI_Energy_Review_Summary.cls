public with sharing class Custom_DocAI_Energy_Review_Summary {
    @InvocableMethod(label='Build Energy Review Summary')
    public static List<Results> execute(List<Requests> requestList) {
        List<Results> results = new List<Results>();
        for (Requests request : requestList) {
            List<StnryAssetEnrgyUse> lineItems = Custom_DocAI_EB_Parse.parseEnergyRecords(request.inputJsonString);
            Map<String, Decimal> previousByComparisonKey = getMostRecentFuelConsumptionByComparisonKey(
                request.stationaryAssetSourceId
            );

            Results result = new Results();
            result.lineItemCount = lineItems.size();
            result.reviewSummary = buildReviewSummary(lineItems);
            result.hasQuantityWarning = hasQuantityWarning(lineItems, previousByComparisonKey);
            result.warningMessage = buildWarningMessage(lineItems, previousByComparisonKey);
            result.previousFuelConsumption = getFirstComparablePreviousFuelConsumption(lineItems, previousByComparisonKey);
            results.add(result);
        }
        return results;
    }

    private static Map<String, Decimal> getMostRecentFuelConsumptionByComparisonKey(Id stationaryAssetSourceId) {
        Map<String, Decimal> previousByKey = new Map<String, Decimal>();
        if (stationaryAssetSourceId == null) {
            return previousByKey;
        }
        List<StnryAssetEnrgyUse> previous = [
            SELECT FuelConsumption, FuelType, FuelConsumptionUnit
            FROM StnryAssetEnrgyUse
            WHERE StnryAssetEnvrSrcId = :stationaryAssetSourceId
            ORDER BY StartDate DESC
            LIMIT 200
        ];
        for (StnryAssetEnrgyUse prior : previous) {
            String key = buildComparisonKey(prior);
            if (!String.isBlank(key)
                && prior.FuelConsumption != null
                && !previousByKey.containsKey(key)
            ) {
                previousByKey.put(key, prior.FuelConsumption);
            }
        }
        return previousByKey;
    }

    private static Boolean hasQuantityWarning(
        List<StnryAssetEnrgyUse> lineItems,
        Map<String, Decimal> previousByComparisonKey
    ) {
        for (StnryAssetEnrgyUse item : lineItems) {
            Decimal previousFuelConsumption = getComparablePreviousFuelConsumption(item, previousByComparisonKey);
            if (previousFuelConsumption == null || previousFuelConsumption <= 0 || item.FuelConsumption == null) {
                continue;
            }
            Decimal threshold = previousFuelConsumption * Decimal.valueOf('1.2');
            if (item.FuelConsumption > threshold) {
                return true;
            }
        }
        return false;
    }

    private static String buildWarningMessage(
        List<StnryAssetEnrgyUse> lineItems,
        Map<String, Decimal> previousByComparisonKey
    ) {
        List<String> warningLines = new List<String>();
        Integer rowIndex = 1;
        for (StnryAssetEnrgyUse item : lineItems) {
            Decimal previousFuelConsumption = getComparablePreviousFuelConsumption(item, previousByComparisonKey);
            if (previousFuelConsumption != null
                && previousFuelConsumption > 0
                && item.FuelConsumption != null
            ) {
                Decimal threshold = previousFuelConsumption * Decimal.valueOf('1.2');
                if (item.FuelConsumption <= threshold) {
                    rowIndex++;
                    continue;
                }
                warningLines.add(
                    'Row ' + rowIndex + ': fuel consumption '
                    + String.valueOf(item.FuelConsumption)
                    + ' exceeds 20% threshold (' + String.valueOf(threshold) + ')'
                    + ' based on prior ' + nullSafe(item.FuelType) + ' '
                    + nullSafe(item.FuelConsumptionUnit) + ' entry ('
                    + String.valueOf(previousFuelConsumption) + ')'
                );
            }
            rowIndex++;
        }
        return String.join(warningLines, '\n');
    }

    private static String buildReviewSummary(List<StnryAssetEnrgyUse> lineItems) {
        List<String> lines = new List<String>();
        Integer rowIndex = 1;
        for (StnryAssetEnrgyUse item : lineItems) {
            lines.add(
                rowIndex + ') '
                + 'Start: ' + nullSafe(item.StartDate)
                + ' | End: ' + nullSafe(item.EndDate)
                + ' | Fuel Type: ' + nullSafe(item.FuelType)
                + ' | Fuel Consumption: ' + nullSafe(item.FuelConsumption)
                + ' ' + nullSafe(item.FuelConsumptionUnit)
                + ' | Invoice Date: ' + nullSafe(item.CarbonFootprintReportDate)
            );
            rowIndex++;
        }
        return String.join(lines, '\n');
    }

    private static String nullSafe(Object value) {
        return value == null ? '' : String.valueOf(value);
    }

    private static String buildComparisonKey(StnryAssetEnrgyUse record) {
        if (record == null) {
            return null;
        }
        String fuelType = normalizeToken(record.FuelType);
        String fuelUnit = normalizeToken(record.FuelConsumptionUnit);
        if (String.isBlank(fuelType) || String.isBlank(fuelUnit)) {
            return null;
        }
        return fuelType + '|' + fuelUnit;
    }

    private static Decimal getComparablePreviousFuelConsumption(
        StnryAssetEnrgyUse item,
        Map<String, Decimal> previousByComparisonKey
    ) {
        if (item == null || previousByComparisonKey == null || previousByComparisonKey.isEmpty()) {
            return null;
        }
        String key = buildComparisonKey(item);
        if (String.isBlank(key) || !previousByComparisonKey.containsKey(key)) {
            return null;
        }
        return previousByComparisonKey.get(key);
    }

    private static Decimal getFirstComparablePreviousFuelConsumption(
        List<StnryAssetEnrgyUse> lineItems,
        Map<String, Decimal> previousByComparisonKey
    ) {
        if (lineItems == null || lineItems.isEmpty()) {
            return null;
        }
        for (StnryAssetEnrgyUse item : lineItems) {
            Decimal previousFuelConsumption = getComparablePreviousFuelConsumption(item, previousByComparisonKey);
            if (previousFuelConsumption != null) {
                return previousFuelConsumption;
            }
        }
        return null;
    }

    private static String normalizeToken(String value) {
        if (String.isBlank(value)) {
            return null;
        }
        return value.trim().toLowerCase();
    }

    public class Requests {
        @InvocableVariable(label='JSON String' required=true)
        public String inputJsonString;

        @InvocableVariable(label='Stationary Asset Source Id')
        public Id stationaryAssetSourceId;
    }

    public class Results {
        @InvocableVariable(label='Line Item Count')
        public Integer lineItemCount;

        @InvocableVariable(label='Review Summary')
        public String reviewSummary;

        @InvocableVariable(label='Has Quantity Warning')
        public Boolean hasQuantityWarning;

        @InvocableVariable(label='Warning Message')
        public String warningMessage;

        @InvocableVariable(label='Previous Fuel Consumption')
        public Decimal previousFuelConsumption;
    }
}
