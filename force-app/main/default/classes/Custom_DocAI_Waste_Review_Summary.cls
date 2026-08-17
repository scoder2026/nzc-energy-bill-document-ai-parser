public with sharing class Custom_DocAI_Waste_Review_Summary {
    @InvocableMethod(label='Build Waste Review Summary')
    public static List<Results> execute(List<Requests> requestList) {
        List<Results> results = new List<Results>();
        for (Requests request : requestList) {
            List<GeneratedWaste> lineItems = Custom_DocAI_Waste_Parse.parseWasteRecords(request.inputJsonString);
            Map<String, Decimal> previousByComparisonKey = getMostRecentDisposedQuantityByComparisonKey(
                request.stationaryAssetSourceId
            );

            Results result = new Results();
            result.lineItemCount = lineItems.size();
            result.reviewSummary = buildReviewSummary(lineItems);
            result.hasQuantityWarning = hasQuantityWarning(lineItems, previousByComparisonKey);
            result.warningMessage = buildWarningMessage(lineItems, previousByComparisonKey);
            result.previousQuantity = getFirstComparablePreviousQuantity(lineItems, previousByComparisonKey);
            results.add(result);
        }
        return results;
    }

    private static Map<String, Decimal> getMostRecentDisposedQuantityByComparisonKey(Id stationaryAssetSourceId) {
        Map<String, Decimal> previousByKey = new Map<String, Decimal>();
        if (stationaryAssetSourceId == null) {
            return previousByKey;
        }
        List<GeneratedWaste> previous = [
            SELECT DisposedWasteQuantity, WasteType, DisposedWasteQuantityUnit
            FROM GeneratedWaste
            WHERE StnryAssetEnvrSrcId = :stationaryAssetSourceId
            ORDER BY StartDate DESC
            LIMIT 200
        ];
        for (GeneratedWaste prior : previous) {
            String key = buildComparisonKey(prior);
            if (!String.isBlank(key)
                && prior.DisposedWasteQuantity != null
                && !previousByKey.containsKey(key)
            ) {
                previousByKey.put(key, prior.DisposedWasteQuantity);
            }
        }
        return previousByKey;
    }

    private static Boolean hasQuantityWarning(
        List<GeneratedWaste> lineItems,
        Map<String, Decimal> previousByComparisonKey
    ) {
        for (GeneratedWaste item : lineItems) {
            Decimal previousQuantity = getComparablePreviousQuantity(item, previousByComparisonKey);
            if (previousQuantity == null || previousQuantity <= 0 || item.DisposedWasteQuantity == null) {
                continue;
            }
            Decimal threshold = previousQuantity * Decimal.valueOf('1.2');
            if (item.DisposedWasteQuantity > threshold) {
                return true;
            }
        }
        return false;
    }

    private static String buildWarningMessage(
        List<GeneratedWaste> lineItems,
        Map<String, Decimal> previousByComparisonKey
    ) {
        List<String> warningLines = new List<String>();
        Integer rowIndex = 1;
        for (GeneratedWaste item : lineItems) {
            Decimal previousQuantity = getComparablePreviousQuantity(item, previousByComparisonKey);
            if (previousQuantity != null
                && previousQuantity > 0
                && item.DisposedWasteQuantity != null
            ) {
                Decimal threshold = previousQuantity * Decimal.valueOf('1.2');
                if (item.DisposedWasteQuantity <= threshold) {
                    rowIndex++;
                    continue;
                }
                warningLines.add(
                    'Row ' + rowIndex + ': quantity '
                    + String.valueOf(item.DisposedWasteQuantity)
                    + ' exceeds 20% threshold (' + String.valueOf(threshold) + ')'
                    + ' based on prior ' + nullSafe(item.WasteType) + ' '
                    + nullSafe(item.DisposedWasteQuantityUnit) + ' entry ('
                    + String.valueOf(previousQuantity) + ')'
                );
            }
            rowIndex++;
        }
        return String.join(warningLines, '\n');
    }

    private static String buildReviewSummary(List<GeneratedWaste> lineItems) {
        List<String> lines = new List<String>();
        Integer rowIndex = 1;
        for (GeneratedWaste item : lineItems) {
            lines.add(
                rowIndex + ') '
                + 'Start: ' + nullSafe(item.StartDate)
                + ' | End: ' + nullSafe(item.EndDate)
                + ' | Waste Type: ' + nullSafe(item.WasteType)
                + ' | Quantity: ' + nullSafe(item.DisposedWasteQuantity)
                + ' ' + nullSafe(item.DisposedWasteQuantityUnit)
                + ' | Disposal: ' + nullSafe(item.DisposalType)
                + ' | Hazardous: ' + nullSafe(item.IsHazardous)
            );
            rowIndex++;
        }
        return String.join(lines, '\n');
    }

    private static String nullSafe(Object value) {
        return value == null ? '' : String.valueOf(value);
    }

    private static String buildComparisonKey(GeneratedWaste record) {
        if (record == null) {
            return null;
        }
        String wasteType = normalizeToken(record.WasteType);
        String quantityUnit = normalizeToken(record.DisposedWasteQuantityUnit);
        if (String.isBlank(wasteType) || String.isBlank(quantityUnit)) {
            return null;
        }
        return wasteType + '|' + quantityUnit;
    }

    private static Decimal getComparablePreviousQuantity(
        GeneratedWaste item,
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

    private static Decimal getFirstComparablePreviousQuantity(
        List<GeneratedWaste> lineItems,
        Map<String, Decimal> previousByComparisonKey
    ) {
        if (lineItems == null || lineItems.isEmpty()) {
            return null;
        }
        for (GeneratedWaste item : lineItems) {
            Decimal previousQuantity = getComparablePreviousQuantity(item, previousByComparisonKey);
            if (previousQuantity != null) {
                return previousQuantity;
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

        @InvocableVariable(label='Previous Quantity')
        public Decimal previousQuantity;
    }
}
