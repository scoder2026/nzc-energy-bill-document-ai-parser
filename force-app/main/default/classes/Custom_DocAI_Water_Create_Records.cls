public with sharing class Custom_DocAI_Water_Create_Records {
    @InvocableMethod(label='Create Document AI Water Records')
    public static List<Results> execute(List<Requests> requestList) {
        List<Results> results = new List<Results>();
        for (Requests request : requestList) {
            List<SObject> recordsToInsert = Custom_DocAI_Water_Parse.parseWaterRecords(request.inputJsonString);
            String sourceSiteName = getSourceSiteName(request.stationaryAssetSourceId);
            Integer sequence = 1;
            for (SObject waterRecord : recordsToInsert) {
                if (request.stationaryAssetSourceId != null) {
                    waterRecord.put('StnryAssetEnvrSrcId', request.stationaryAssetSourceId);
                }
                waterRecord.put('Name', buildRecordName(waterRecord, sourceSiteName, sequence));
                sequence++;
            }

            if (!recordsToInsert.isEmpty()) {
                insert recordsToInsert;
                if (request.contentDocumentId != null) {
                    List<ContentDocumentLink> linksToInsert = new List<ContentDocumentLink>();
                    for (SObject insertedRecord : recordsToInsert) {
                        linksToInsert.add(new ContentDocumentLink(
                            ContentDocumentId = request.contentDocumentId,
                            LinkedEntityId = (Id) insertedRecord.get('Id'),
                            ShareType = 'V',
                            Visibility = 'AllUsers'
                        ));
                    }
                    insert linksToInsert;
                }
            }

            Results result = new Results();
            result.createdCount = recordsToInsert.size();
            result.firstCreatedRecordId = recordsToInsert.isEmpty() ? null : (Id) recordsToInsert[0].get('Id');
            results.add(result);
        }
        return results;
    }

    private static String getSourceSiteName(Id stationaryAssetSourceId) {
        if (stationaryAssetSourceId == null) {
            return null;
        }
        List<StnryAssetEnvrSrc> sourceRecords = [
            SELECT Name
            FROM StnryAssetEnvrSrc
            WHERE Id = :stationaryAssetSourceId
            LIMIT 1
        ];
        return sourceRecords.isEmpty() ? null : sourceRecords[0].Name;
    }

    private static String buildRecordName(SObject waterRecord, String sourceSiteName, Integer sequence) {
        Date nameDate = (Date) waterRecord.get('StartDate');
        if (nameDate == null) {
            nameDate = Date.today();
        }
        String yearToken = String.valueOf(nameDate.year());
        String siteToken = String.isBlank(sourceSiteName) ? 'Water Site' : sourceSiteName;
        String activityType = (String) waterRecord.get('ActivityType');
        String baseName = String.isBlank(activityType) ? ('Line Item #' + String.valueOf(sequence)) : (activityType + ' #' + String.valueOf(sequence));
        String fullName = yearToken + ' ' + siteToken + ' - ' + baseName;
        if (fullName.length() > 80) {
            return fullName.substring(0, 80);
        }
        return fullName;
    }

    public class Requests {
        @InvocableVariable(label='JSON String' required=true)
        public String inputJsonString;

        @InvocableVariable(label='Stationary Asset Source Id')
        public Id stationaryAssetSourceId;

        @InvocableVariable(label='Content Document Id')
        public Id contentDocumentId;
    }

    public class Results {
        @InvocableVariable(label='Created Count')
        public Integer createdCount;

        @InvocableVariable(label='First Created Record Id')
        public Id firstCreatedRecordId;
    }
}
