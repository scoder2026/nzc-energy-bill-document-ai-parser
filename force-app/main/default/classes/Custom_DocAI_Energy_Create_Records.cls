public with sharing class Custom_DocAI_Energy_Create_Records {
    @InvocableMethod(label='Create Document AI Energy Records')
    public static List<Results> execute(List<Requests> requestList) {
        List<Results> results = new List<Results>();
        for (Requests request : requestList) {
            List<StnryAssetEnrgyUse> recordsToInsert = Custom_DocAI_EB_Parse.parseEnergyRecords(request.inputJsonString);
            String sourceSiteName = getSourceSiteName(request.stationaryAssetSourceId);
            Integer sequence = 1;
            for (StnryAssetEnrgyUse energyRecord : recordsToInsert) {
                if (request.stationaryAssetSourceId != null) {
                    energyRecord.StnryAssetEnvrSrcId = request.stationaryAssetSourceId;
                }
                energyRecord.Name = buildRecordName(energyRecord, sourceSiteName, sequence);
                sequence++;
            }

            if (!recordsToInsert.isEmpty()) {
                insert recordsToInsert;
                if (request.contentDocumentId != null) {
                    List<ContentDocumentLink> linksToInsert = new List<ContentDocumentLink>();
                    for (StnryAssetEnrgyUse insertedRecord : recordsToInsert) {
                        linksToInsert.add(new ContentDocumentLink(
                            ContentDocumentId = request.contentDocumentId,
                            LinkedEntityId = insertedRecord.Id,
                            ShareType = 'V',
                            Visibility = 'AllUsers'
                        ));
                    }
                    insert linksToInsert;
                }
            }

            Results result = new Results();
            result.createdCount = recordsToInsert.size();
            result.firstCreatedRecordId = recordsToInsert.isEmpty() ? null : recordsToInsert[0].Id;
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

    private static String buildRecordName(StnryAssetEnrgyUse energyRecord, String sourceSiteName, Integer sequence) {
        Date nameDate = energyRecord.StartDate == null ? Date.today() : energyRecord.StartDate;
        String yearToken = String.valueOf(nameDate.year());
        String siteToken = String.isBlank(sourceSiteName) ? 'Energy Site' : sourceSiteName;
        String baseName = String.isBlank(energyRecord.Name) ? ('Line Item #' + String.valueOf(sequence)) : energyRecord.Name;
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
