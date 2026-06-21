public with sharing class Custom_DocAI_Waste_Review_Summary {
    @InvocableMethod(label='Build Waste Review Summary')
    public static List<Results> execute(List<Requests> requestList) {
        List<Results> results = new List<Results>();
        for (Requests request : requestList) {
            List<GeneratedWaste> lineItems = Custom_DocAI_Waste_Parse.parseWasteRecords(request.inputJsonString);
            Decimal previousQuantity = getMostRecentDisposedQuantity(request.stationaryAssetSourceId);

            Results result = new Results();
            result.lineItemCount = lineItems.size();
            result.reviewSummary = buildReviewSummary(lineItems);
            result.hasQuantityWarning = hasQuantityWarning(lineItems, previousQuantity);
            result.warningMessage = buildWarningMessage(lineItems, previousQuantity);
            result.previousQuantity = previousQuantity;
            results.add(result);
        }
        return results;
    }

    private static Decimal getMostRecentDisposedQuantity(Id stationaryAssetSourceId) {
        if (stationaryAssetSourceId == null) {
            return null;
        }
        List<GeneratedWaste> previous = [
            SELECT DisposedWasteQuantity
            FROM GeneratedWaste
            WHERE StnryAssetEnvrSrcId = :stationaryAssetSourceId
            ORDER BY StartDate DESC
            LIMIT 1
        ];
        return previous.isEmpty() ? null : previous[0].DisposedWasteQuantity;
    }

    private static Boolean hasQuantityWarning(List<GeneratedWaste> lineItems, Decimal previousQuantity) {
        if (previousQuantity == null || previousQuantity <= 0) {
            return false;
        }
        Decimal threshold = previousQuantity * Decimal.valueOf('1.1');
        for (GeneratedWaste item : lineItems) {
            if (item.DisposedWasteQuantity != null && item.DisposedWasteQuantity > threshold) {
                return true;
            }
        }
        return false;
    }

    private static String buildWarningMessage(List<GeneratedWaste> lineItems, Decimal previousQuantity) {
        if (previousQuantity == null || previousQuantity <= 0) {
            return '';
        }
        Decimal threshold = previousQuantity * Decimal.valueOf('1.1');
        List<String> warningLines = new List<String>();
        Integer rowIndex = 1;
        for (GeneratedWaste item : lineItems) {
            if (item.DisposedWasteQuantity != null && item.DisposedWasteQuantity > threshold) {
                warningLines.add(
                    'Row ' + rowIndex + ': quantity '
                    + String.valueOf(item.DisposedWasteQuantity)
                    + ' exceeds 10% threshold (' + String.valueOf(threshold) + ')'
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
