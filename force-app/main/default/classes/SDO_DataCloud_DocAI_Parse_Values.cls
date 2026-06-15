public class SDO_DataCloud_DocAI_Parse_Values {

    @InvocableMethod(label='Parse values extracted from Document AI')
    public static List<Results> execute (List<Requests> requestList) {
        List<Results> results = new List<Results>();
        for (Requests request : requestList) {
            Results result = new Results();

            List<Object> extractedDataArray = (List<Object>) JSON.deserializeUntyped(request.inputJsonString);
            Map<String,Object> firstItem = (Map<String,Object>) extractedDataArray[0];
            String htmlEncodedJson = (String) firstItem.get('data');

            // api returns escaped html json
            String jsonString = htmlEncodedJson.unescapeHtml4();

            result.parsedData = (SDO_DataCloud_DocAI_ID_Document) SDO_DataCloud_DocAI_DocParser.deserializeWithDates(jsonString, SDO_DataCloud_DocAI_ID_Document.class);

            results.add(result);
        }
        return results;
    }

    public class Requests {
        @InvocableVariable(label='JSON String' required=true)
        public String inputJsonString;
    }

    public class Results {
        @InvocableVariable(label='Parsed Data')
        public SDO_DataCloud_DocAI_ID_Document parsedData;
    }
}