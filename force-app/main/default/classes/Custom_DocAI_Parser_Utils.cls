public with sharing class Custom_DocAI_Parser_Utils {
    public static String normalizeNullableString(String valueString) {
        if (String.isBlank(valueString)) {
            return null;
        }
        String trimmed = valueString.trim();
        if (trimmed.toLowerCase() == 'null') {
            return null;
        }
        return trimmed;
    }

    public static String normalizeToken(String rawName) {
        if (String.isBlank(rawName)) {
            return null;
        }
        String normalized = rawName.toLowerCase().trim();
        normalized = normalized.replace('&', ' and ');
        normalized = normalized.replaceAll('[^a-z0-9 ]', ' ');
        normalized = normalized.replaceAll('\\s+', ' ').trim();
        return String.isBlank(normalized) ? null : normalized;
    }

    public static String escapeSoqlLikeValue(String rawValue) {
        if (rawValue == null) {
            return null;
        }
        String escaped = rawValue.replace('\\', '\\\\');
        escaped = escaped.replace('%', '\\%');
        escaped = escaped.replace('_', '\\_');
        return escaped;
    }

    public static Date parseMonthNameDate(String rawValue) {
        if (String.isBlank(rawValue)) {
            return null;
        }

        String cleaned = rawValue.replace(',', '');
        List<String> parts = cleaned.split('\\s+');
        if (parts.size() != 3) {
            return null;
        }

        Map<String, Integer> monthsByName = new Map<String, Integer>{
            'jan' => 1, 'january' => 1,
            'feb' => 2, 'february' => 2,
            'mar' => 3, 'march' => 3,
            'apr' => 4, 'april' => 4,
            'may' => 5,
            'jun' => 6, 'june' => 6,
            'jul' => 7, 'july' => 7,
            'aug' => 8, 'august' => 8,
            'sep' => 9, 'sept' => 9, 'september' => 9,
            'oct' => 10, 'october' => 10,
            'nov' => 11, 'november' => 11,
            'dec' => 12, 'december' => 12
        };

        Integer month = monthsByName.get(parts[0].toLowerCase());
        if (month == null) {
            return null;
        }

        try {
            Integer day = Integer.valueOf(parts[1]);
            Integer year = Integer.valueOf(parts[2]);
            return Date.newInstance(year, month, day);
        } catch (Exception ignored) {
            return null;
        }
    }

    public static String resolvePicklistValue(
        Map<String, Schema.SObjectField> describeFields,
        String fieldApi,
        String rawValue,
        Map<String, String> synonyms
    ) {
        if (String.isBlank(rawValue) || !describeFields.containsKey(fieldApi)) {
            return null;
        }
        Schema.DescribeFieldResult fieldDescribe = describeFields.get(fieldApi).getDescribe();
        List<Schema.PicklistEntry> entries = fieldDescribe.getPicklistValues();
        if (entries == null || entries.isEmpty()) {
            return rawValue;
        }

        String normalizedRaw = normalizeToken(rawValue);
        String canonicalCandidate = rawValue;
        if (synonyms != null && !String.isBlank(normalizedRaw) && synonyms.containsKey(normalizedRaw)) {
            canonicalCandidate = synonyms.get(normalizedRaw);
        }
        String normalizedCanonical = normalizeToken(canonicalCandidate);

        for (Schema.PicklistEntry entry : entries) {
            if (!entry.isActive()) {
                continue;
            }
            String entryValue = entry.getValue();
            if (entryValue == canonicalCandidate) {
                return entryValue;
            }
            if (normalizeToken(entryValue) == normalizedCanonical) {
                return entryValue;
            }
        }
        return null;
    }

    public static Id findSupplierIdByName(String supplierName) {
        String exactInput = String.isBlank(supplierName) ? null : supplierName.trim();
        String normalizedInput = normalizeToken(supplierName);
        if (String.isBlank(exactInput) || String.isBlank(normalizedInput)) {
            return null;
        }
        try {
            List<SObject> exactMatches = querySupplierCandidates('Name = :exactInput', exactInput, null);
            if (!exactMatches.isEmpty()) {
                return (Id) exactMatches[0].get('Id');
            }
            String likePattern = '%' + escapeSoqlLikeValue(exactInput) + '%';
            List<SObject> fuzzyCandidates = querySupplierCandidates('Name LIKE :likePattern', null, likePattern);
            if (fuzzyCandidates.isEmpty()) {
                return null;
            }
            SObject containsCandidate;
            for (SObject candidate : fuzzyCandidates) {
                String normalizedCandidate = normalizeToken((String) candidate.get('Name'));
                if (String.isBlank(normalizedCandidate)) {
                    continue;
                }
                if (normalizedCandidate == normalizedInput) {
                    return (Id) candidate.get('Id');
                }
                if (containsCandidate == null && (normalizedCandidate.contains(normalizedInput) || normalizedInput.contains(normalizedCandidate))) {
                    containsCandidate = candidate;
                }
            }
            if (containsCandidate != null) {
                return (Id) containsCandidate.get('Id');
            }
            SObject bestCandidate = selectBestSupplierCandidate(fuzzyCandidates);
            return bestCandidate == null ? null : (Id) bestCandidate.get('Id');
        } catch (Exception ignored) {
            return null;
        }
    }

    public static SObject selectBestSupplierCandidate(List<SObject> candidates) {
        if (candidates == null || candidates.isEmpty()) {
            return null;
        }
        SObject bestCandidate = candidates[0];
        Integer bestScore = scoreSupplierCandidate(bestCandidate);
        for (Integer i = 1; i < candidates.size(); i++) {
            Integer score = scoreSupplierCandidate(candidates[i]);
            if (score > bestScore) {
                bestCandidate = candidates[i];
                bestScore = score;
            }
        }
        return bestCandidate;
    }

    public static Integer scoreSupplierCandidate(SObject candidate) {
        if (candidate == null) {
            return -2147483647;
        }
        Integer score = 0;
        for (String fieldName : new List<String>{ 'Stage_Status__c', 'Current_CSR_Assessment_Stage__c', 'CompanyRelationshipType', 'Focus__c' }) {
            String signalValue = normalizeToken((String) candidate.get(fieldName));
            if (String.isBlank(signalValue)) {
                continue;
            }
            if (signalValue.contains('active') || signalValue.contains('approved') || signalValue.contains('current') || signalValue.contains('onboard')) {
                score += 4;
            }
            if (signalValue.contains('preferred') || signalValue.contains('strategic') || signalValue.contains('primary')) {
                score += 3;
            }
        }
        return score;
    }

    private static List<SObject> querySupplierCandidates(String whereClause, String exactInput, String likePattern) {
        List<String> selectFields = new List<String>{ 'Id', 'Name', 'LastModifiedDate' };
        Map<String, Schema.SObjectField> supplierFields = Schema.getGlobalDescribe().get('Supplier').getDescribe().fields.getMap();
        for (String fieldName : new List<String>{ 'Stage_Status__c', 'Current_CSR_Assessment_Stage__c', 'CompanyRelationshipType', 'Focus__c' }) {
            if (supplierFields.containsKey(fieldName)) {
                selectFields.add(fieldName);
            }
        }
        String soql = 'SELECT ' + String.join(selectFields, ', ') + ' FROM Supplier WHERE ' + whereClause + ' ORDER BY LastModifiedDate DESC LIMIT 50';
        return Database.query(soql);
    }
}