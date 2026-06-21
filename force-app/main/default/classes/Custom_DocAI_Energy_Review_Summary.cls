public with sharing class Custom_DocAI_Energy_Review_Summary {
    @InvocableMethod(label='Build Energy Review Summary')
    public static List<Results> execute(List<Requests> requestList) {
        List<Results> results = new List<Results>();
        for (Requests request : requestList) {
            List<StnryAssetEnrgyUse> lineItems = Custom_DocAI_EB_Parse.parseEnergyRecords(request.inputJsonString);
            Decimal previousFuelConsumption = getMostRecentFuelConsumption(request.stationaryAssetSourceId);

            Results result = new Results();
            result.lineItemCount = lineItems.size();
            result.reviewSummary = buildReviewSummary(lineItems);
            result.hasQuantityWarning = hasQuantityWarning(lineItems, previousFuelConsumption);
            result.warningMessage = buildWarningMessage(lineItems, previousFuelConsumption);
            result.previousFuelConsumption = previousFuelConsumption;
            results.add(result);
        }
        return results;
    }

    private static Decimal getMostRecentFuelConsumption(Id stationaryAssetSourceId) {
        if (stationaryAssetSourceId == null) {
            return null;
        }
        List<StnryAssetEnrgyUse> previous = [
            SELECT FuelConsumption
            FROM StnryAssetEnrgyUse
            WHERE StnryAssetEnvrSrcId = :stationaryAssetSourceId
            ORDER BY StartDate DESC
            LIMIT 1
        ];
        return previous.isEmpty() ? null : previous[0].FuelConsumption;
    }

    private static Boolean hasQuantityWarning(List<StnryAssetEnrgyUse> lineItems, Decimal previousFuelConsumption) {
        if (previousFuelConsumption == null || previousFuelConsumption <= 0) {
            return false;
        }
        Decimal threshold = previousFuelConsumption * Decimal.valueOf('1.1');
        for (StnryAssetEnrgyUse item : lineItems) {
            if (item.FuelConsumption != null && item.FuelConsumption > threshold) {
                return true;
            }
        }
        return false;
    }

    private static String buildWarningMessage(List<StnryAssetEnrgyUse> lineItems, Decimal previousFuelConsumption) {
        if (previousFuelConsumption == null || previousFuelConsumption <= 0) {
            return '';
        }
        Decimal threshold = previousFuelConsumption * Decimal.valueOf('1.1');
        List<String> warningLines = new List<String>();
        Integer rowIndex = 1;
        for (StnryAssetEnrgyUse item : lineItems) {
            if (item.FuelConsumption != null && item.FuelConsumption > threshold) {
                warningLines.add(
                    'Row ' + rowIndex + ': fuel consumption '
                    + String.valueOf(item.FuelConsumption)
                    + ' exceeds 10% threshold (' + String.valueOf(threshold) + ')'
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
