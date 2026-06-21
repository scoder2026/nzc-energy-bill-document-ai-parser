public with sharing class Custom_DocAI_Water_Review_Summary {
    @InvocableMethod(label='Build Water Review Summary')
    public static List<Results> execute(List<Requests> requestList) {
        List<Results> results = new List<Results>();
        for (Requests request : requestList) {
            List<SObject> lineItems = Custom_DocAI_Water_Parse.parseWaterRecords(request.inputJsonString);
            Decimal previousQuantity = getMostRecentQuantity(request.stationaryAssetSourceId);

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

    private static Decimal getMostRecentQuantity(Id stationaryAssetSourceId) {
        if (stationaryAssetSourceId == null) {
            return null;
        }
        List<StnryAssetWaterActvty> previous = [
            SELECT Quantity
            FROM StnryAssetWaterActvty
            WHERE StnryAssetEnvrSrcId = :stationaryAssetSourceId
            ORDER BY StartDate DESC
            LIMIT 1
        ];
        return previous.isEmpty() ? null : previous[0].Quantity;
    }

    private static Boolean hasQuantityWarning(List<SObject> lineItems, Decimal previousQuantity) {
        if (previousQuantity == null || previousQuantity <= 0) {
            return false;
        }
        Decimal threshold = previousQuantity * Decimal.valueOf('1.1');
        for (SObject item : lineItems) {
            Decimal quantity = (Decimal) item.get('Quantity');
            if (quantity != null && quantity > threshold) {
                return true;
            }
        }
        return false;
    }

    private static String buildWarningMessage(List<SObject> lineItems, Decimal previousQuantity) {
        if (previousQuantity == null || previousQuantity <= 0) {
            return '';
        }
        Decimal threshold = previousQuantity * Decimal.valueOf('1.1');
        List<String> warningLines = new List<String>();
        Integer rowIndex = 1;
        for (SObject item : lineItems) {
            Decimal quantity = (Decimal) item.get('Quantity');
            if (quantity != null && quantity > threshold) {
                warningLines.add(
                    'Row ' + rowIndex + ': quantity '
                    + String.valueOf(quantity)
                    + ' exceeds 10% threshold (' + String.valueOf(threshold) + ')'
                );
            }
            rowIndex++;
        }
        return String.join(warningLines, '\n');
    }

    private static String buildReviewSummary(List<SObject> lineItems) {
        List<String> lines = new List<String>();
        Integer rowIndex = 1;
        for (SObject item : lineItems) {
            lines.add(
                rowIndex + ') '
                + 'Start: ' + nullSafe(item.get('StartDate'))
                + ' | End: ' + nullSafe(item.get('EndDate'))
                + ' | Activity: ' + nullSafe(item.get('ActivityType'))
                + ' | Quantity: ' + nullSafe(item.get('Quantity'))
                + ' ' + nullSafe(item.get('QuantityUnit'))
                + ' | Source Type: ' + nullSafe(item.get('ActivitySourceType'))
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
