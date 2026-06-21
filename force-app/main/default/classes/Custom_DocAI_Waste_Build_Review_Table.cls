public with sharing class Custom_DocAI_Waste_Build_Review_Table {
    @InvocableMethod(label='Build Waste Review Table')
    public static List<Results> execute(List<Requests> requestList) {
        List<Results> results = new List<Results>();
        for (Requests request : requestList) {
            List<GeneratedWaste> lineItems = Custom_DocAI_Waste_Parse.parseWasteRecords(request.inputJsonString);
            Results result = new Results();
            result.lineItemCount = lineItems.size();
            result.reviewTableHtml = buildTableHtml(lineItems);
            results.add(result);
        }
        return results;
    }

    private static String buildTableHtml(List<GeneratedWaste> lineItems) {
        String html = '<table border="1" cellpadding="4" cellspacing="0" style="border-collapse:collapse;width:100%;">'
            + '<tr>'
            + '<th>Start Date</th>'
            + '<th>End Date</th>'
            + '<th>Waste Type</th>'
            + '<th>Quantity</th>'
            + '<th>Unit</th>'
            + '<th>Disposal Type</th>'
            + '<th>Hazardous</th>'
            + '</tr>';
        for (GeneratedWaste lineItem : lineItems) {
            html += '<tr>'
                + '<td>' + htmlEscape(lineItem.StartDate == null ? '' : String.valueOf(lineItem.StartDate)) + '</td>'
                + '<td>' + htmlEscape(lineItem.EndDate == null ? '' : String.valueOf(lineItem.EndDate)) + '</td>'
                + '<td>' + htmlEscape(lineItem.WasteType == null ? '' : lineItem.WasteType) + '</td>'
                + '<td>' + htmlEscape(lineItem.DisposedWasteQuantity == null ? '' : String.valueOf(lineItem.DisposedWasteQuantity)) + '</td>'
                + '<td>' + htmlEscape(lineItem.DisposedWasteQuantityUnit == null ? '' : lineItem.DisposedWasteQuantityUnit) + '</td>'
                + '<td>' + htmlEscape(lineItem.DisposalType == null ? '' : lineItem.DisposalType) + '</td>'
                + '<td>' + htmlEscape(lineItem.IsHazardous == null ? '' : String.valueOf(lineItem.IsHazardous)) + '</td>'
                + '</tr>';
        }
        html += '</table>';
        return html;
    }

    private static String htmlEscape(String value) {
        if (value == null) {
            return '';
        }
        return value
            .replace('&', '&amp;')
            .replace('<', '&lt;')
            .replace('>', '&gt;')
            .replace('"', '&quot;')
            .replace('\'', '&#39;');
    }

    public class Requests {
        @InvocableVariable(label='JSON String' required=true)
        public String inputJsonString;
    }

    public class Results {
        @InvocableVariable(label='Line Item Count')
        public Integer lineItemCount;

        @InvocableVariable(label='Review Table HTML')
        public String reviewTableHtml;
    }
}
