public with sharing class Custom_DocAI_Waste_Create_Records {
    @InvocableMethod(label='Create Document AI Waste Records')
    public static List<Results> execute(List<Requests> requestList) {
        List<Results> results = new List<Results>();
        for (Requests request : requestList) {
            Results result = new Results();
            try {
                List<GeneratedWaste> recordsToInsert = Custom_DocAI_Waste_Parse.parseWasteRecords(request.inputJsonString);
                String sourceSiteName = getSourceSiteName(request.stationaryAssetSourceId);
                Integer sequence = 1;
                for (GeneratedWaste wasteRecord : recordsToInsert) {
                    if (request.stationaryAssetSourceId != null) {
                        wasteRecord.StnryAssetEnvrSrcId = request.stationaryAssetSourceId;
                    }
                    wasteRecord.Name = buildRecordName(wasteRecord, sourceSiteName, sequence);
                    sequence++;
                }

                List<Id> createdRecordIds = new List<Id>();
                List<String> insertErrors = new List<String>();
                if (!recordsToInsert.isEmpty()) {
                    Database.SaveResult[] insertResults = Database.insert(recordsToInsert, false);
                    for (Integer i = 0; i < insertResults.size(); i++) {
                        if (insertResults[i].isSuccess()) {
                            createdRecordIds.add(insertResults[i].getId());
                        } else if (insertResults[i].getErrors() != null && !insertResults[i].getErrors().isEmpty()) {
                            insertErrors.add('Row ' + String.valueOf(i + 1) + ': ' + insertResults[i].getErrors()[0].getMessage());
                        }
                    }

                    if (request.contentDocumentId != null && !createdRecordIds.isEmpty()) {
                        List<ContentDocumentLink> linksToInsert = new List<ContentDocumentLink>();
                        for (Id createdRecordId : createdRecordIds) {
                            linksToInsert.add(new ContentDocumentLink(
                                ContentDocumentId = request.contentDocumentId,
                                LinkedEntityId = createdRecordId,
                                ShareType = 'V',
                                Visibility = 'AllUsers'
                            ));
                        }
                        Database.SaveResult[] linkResults = Database.insert(linksToInsert, false);
                        for (Database.SaveResult linkResult : linkResults) {
                            if (!linkResult.isSuccess() && linkResult.getErrors() != null && !linkResult.getErrors().isEmpty()) {
                                insertErrors.add('File link: ' + linkResult.getErrors()[0].getMessage());
                                break;
                            }
                        }
                    }
                }

                result.createdCount = createdRecordIds.size();
                result.firstCreatedRecordId = createdRecordIds.isEmpty() ? null : createdRecordIds[0];
                if (!insertErrors.isEmpty()) {
                    result.errorMessage = String.join(insertErrors, '\n');
                }
            } catch (Exception ex) {
                result.createdCount = 0;
                result.firstCreatedRecordId = null;
                result.errorMessage = ex.getMessage();
            }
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

    private static String buildRecordName(GeneratedWaste wasteRecord, String sourceSiteName, Integer sequence) {
        Date nameDate = wasteRecord.StartDate == null ? Date.today() : wasteRecord.StartDate;
        String yearToken = String.valueOf(nameDate.year());
        String siteToken = String.isBlank(sourceSiteName) ? 'Waste Site' : sourceSiteName;
        String baseName = String.isBlank(wasteRecord.Name) ? ('Line Item #' + String.valueOf(sequence)) : wasteRecord.Name;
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

        @InvocableVariable(label='Error Message')
        public String errorMessage;
    }
}
