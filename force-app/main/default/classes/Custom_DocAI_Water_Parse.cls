public with sharing class Custom_DocAI_Water_Parse {
    private static final String TARGET_OBJECT_API_NAME = 'StnryAssetWaterActvty';

    private static final Map<String, String> KEY_TO_FIELD_API = new Map<String, String>{
        'Activity Source Type' => 'ActivitySourceType',
        'Water Quantity' => 'Quantity',
        'Water Record Start Date' => 'StartDate',
        'Water Activity Type' => 'ActivityType',
        'Treatment Type' => 'TreatmentType',
        'Water Record End Date' => 'EndDate',
        'Water Unit' => 'QuantityUnit'
    };

    @InvocableMethod(label='Parse Document AI Water Values')
    public static List<Results> execute(List<Requests> requestList) {
        List<Results> results = new List<Results>();
        for (Requests request : requestList) {
            Results result = new Results();
            List<SObject> parsedItems = parseWaterRecords(request.inputJsonString);
            result.parentRecord = parsedItems.isEmpty() ? null : parsedItems[0];
            results.add(result);
        }
        return results;
    }

    public static List<SObject> parseWaterRecords(String inputJsonString) {
        Map<String, Object> docMap = extractDataMap(inputJsonString);
        List<Map<String, Object>> lineItemMaps = extractLineItemMaps(docMap);
        List<SObject> parsedItems = new List<SObject>();
        if (lineItemMaps.isEmpty()) {
            SObject parent = buildParentRecord(docMap);
            if (parent != null) {
                parsedItems.add(parent);
            }
        } else {
            for (Map<String, Object> lineItemMap : lineItemMaps) {
                Map<String, Object> mergedLineMap = mergeLineItemWithRoot(docMap, lineItemMap);
                SObject parent = buildParentRecord(mergedLineMap);
                if (parent != null) {
                    parsedItems.add(parent);
                }
            }
        }

        Integer sequence = 1;
        for (SObject parsedItem : parsedItems) {
            if (String.isBlank((String) parsedItem.get('Name'))) {
                String activityType = (String) parsedItem.get('ActivityType');
                String activityToken = String.isBlank(activityType) ? 'Line Item' : activityType;
                parsedItem.put('Name', activityToken + ' #' + String.valueOf(sequence));
            }
            sequence++;
        }
        return parsedItems;
    }

    @TestVisible
    private static Map<String, Object> extractDataMap(String inputJsonString) {
        if (String.isBlank(inputJsonString)) {
            return new Map<String, Object>();
        }

        Object payload = JSON.deserializeUntyped(inputJsonString);
        Map<String, Object> itemMap;
        if (payload instanceof List<Object>) {
            List<Object> payloadList = (List<Object>) payload;
            if (payloadList.isEmpty()) {
                return new Map<String, Object>();
            }
            itemMap = (Map<String, Object>) payloadList[0];
        } else if (payload instanceof Map<String, Object>) {
            itemMap = (Map<String, Object>) payload;
        } else {
            return new Map<String, Object>();
        }

        Object dataObject = itemMap.get('data');
        if (dataObject == null) {
            return new Map<String, Object>();
        }

        if (dataObject instanceof String) {
            String jsonString = ((String) dataObject).unescapeHtml4();
            return (Map<String, Object>) JSON.deserializeUntyped(jsonString);
        }

        if (dataObject instanceof Map<String, Object>) {
            return (Map<String, Object>) dataObject;
        }

        return new Map<String, Object>();
    }

    private static SObject buildParentRecord(Map<String, Object> docMap) {
        Schema.SObjectType sObjectType = Schema.getGlobalDescribe().get(TARGET_OBJECT_API_NAME);
        if (sObjectType == null) {
            return null;
        }

        SObject parentRecord = sObjectType.newSObject();
        Map<String, Schema.SObjectField> describeFields = sObjectType.getDescribe().fields.getMap();

        putPicklist(
            parentRecord,
            describeFields,
            docMap,
            'Activity Source Type',
            new Map<String, String>{
                'groundwater renewable' => 'Ground Water - Renewable',
                'ground water renewable' => 'Ground Water - Renewable',
                'groundwater nonrenewable' => 'Ground Water - Non-Renewable',
                'ground water non renewable' => 'Ground Water - Non-Renewable',
                'surface water' => 'Surface Water',
                'municipal water' => 'Municipal Water',
                'reclaimed water' => 'Reclaimed Water'
            }
        );
        putNumber(parentRecord, describeFields, docMap, 'Water Quantity');
        putDateWithFallback(parentRecord, describeFields, docMap, new List<String>{ 'Water Record Start Date', 'Start Date', 'StartDate' }, 'StartDate');
        putSupplier(parentRecord, describeFields, docMap, 'Water Supplier');
        Map<String, String> activityTypeSynonyms = new Map<String, String>{
            'withdrawal' => 'Withdrawal',
            'discharge' => 'Discharge',
            'consumption' => 'Consumption',
            'recycled' => 'Recycled'
        };
        putPicklistWithFallbackKeys(
            parentRecord,
            describeFields,
            docMap,
            new List<String>{ 'Water Activity Type', 'Activity Type', 'ActivityType' },
            'ActivityType',
            activityTypeSynonyms
        );
        ensureRequiredActivityType(parentRecord, describeFields, docMap);
        putPicklist(
            parentRecord,
            describeFields,
            docMap,
            'Treatment Type',
            new Map<String, String>{
                'none' => 'None',
                'primary' => 'Primary',
                'secondary' => 'Secondary',
                'tertiary' => 'Tertiary'
            }
        );
        putDateWithFallback(parentRecord, describeFields, docMap, new List<String>{ 'Water Record End Date', 'End Date', 'EndDate' }, 'EndDate');
        putPicklist(
            parentRecord,
            describeFields,
            docMap,
            'Water Unit',
            new Map<String, String>{
                'kilolitres' => 'Kilolitres',
                'kiloliter' => 'Kilolitres',
                'kl' => 'Kilolitres',
                'm3' => 'Cubic Metres',
                'cubic metre' => 'Cubic Metres',
                'cubic metres' => 'Cubic Metres',
                'litres' => 'Litres',
                'liters' => 'Litres'
            }
        );

        return parentRecord;
    }

    private static void putString(
        SObject parentRecord,
        Map<String, Schema.SObjectField> describeFields,
        Map<String, Object> docMap,
        String keyName
    ) {
        String fieldApi = KEY_TO_FIELD_API.get(keyName);
        if (!describeFields.containsKey(fieldApi)) {
            return;
        }
        String valueString = getStringValue(docMap, keyName);
        if (valueString != null) {
            parentRecord.put(fieldApi, valueString);
        }
    }

    private static void putDate(
        SObject parentRecord,
        Map<String, Schema.SObjectField> describeFields,
        Map<String, Object> docMap,
        String keyName
    ) {
        String fieldApi = KEY_TO_FIELD_API.get(keyName);
        if (!describeFields.containsKey(fieldApi)) {
            return;
        }
        Date dateValue = getDateValue(docMap, keyName);
        if (dateValue != null) {
            parentRecord.put(fieldApi, dateValue);
        }
    }

    private static void putDateWithFallback(
        SObject parentRecord,
        Map<String, Schema.SObjectField> describeFields,
        Map<String, Object> docMap,
        List<String> keyNames,
        String targetFieldApi
    ) {
        if (!describeFields.containsKey(targetFieldApi)) {
            return;
        }
        for (String keyName : keyNames) {
            Date dateValue = getDateValue(docMap, keyName);
            if (dateValue != null) {
                parentRecord.put(targetFieldApi, dateValue);
                return;
            }
        }
    }

    private static void putNumber(
        SObject parentRecord,
        Map<String, Schema.SObjectField> describeFields,
        Map<String, Object> docMap,
        String keyName
    ) {
        String fieldApi = KEY_TO_FIELD_API.get(keyName);
        if (!describeFields.containsKey(fieldApi)) {
            return;
        }
        Decimal numberValue = getNumberValue(docMap, keyName);
        if (numberValue != null) {
            parentRecord.put(fieldApi, numberValue);
        }
    }

    private static void putPicklist(
        SObject parentRecord,
        Map<String, Schema.SObjectField> describeFields,
        Map<String, Object> docMap,
        String keyName,
        Map<String, String> synonyms
    ) {
        String fieldApi = KEY_TO_FIELD_API.get(keyName);
        if (!describeFields.containsKey(fieldApi)) {
            return;
        }
        String rawValue = getStringValue(docMap, keyName);
        String resolvedValue = resolvePicklistValue(describeFields, fieldApi, rawValue, synonyms);
        if (resolvedValue != null) {
            parentRecord.put(fieldApi, resolvedValue);
        }
    }

    private static void putPicklistWithFallbackKeys(
        SObject parentRecord,
        Map<String, Schema.SObjectField> describeFields,
        Map<String, Object> docMap,
        List<String> keyNames,
        String targetFieldApi,
        Map<String, String> synonyms
    ) {
        if (!describeFields.containsKey(targetFieldApi) || keyNames == null || keyNames.isEmpty()) {
            return;
        }
        for (String keyName : keyNames) {
            String rawValue = getStringValue(docMap, keyName);
            String resolvedValue = resolvePicklistValue(describeFields, targetFieldApi, rawValue, synonyms);
            if (resolvedValue != null) {
                parentRecord.put(targetFieldApi, resolvedValue);
                return;
            }
        }
    }

    /**
     * ActivityType is required on StnryAssetWaterActvty. Some OCR payloads
     * provide non-standard labels/values (for example "water consumption" or
     * "activity: discharge"). Derive a valid value heuristically, then apply
     * a conservative default to avoid hard DML failures in Flow.
     */
    private static void ensureRequiredActivityType(
        SObject parentRecord,
        Map<String, Schema.SObjectField> describeFields,
        Map<String, Object> docMap
    ) {
        if (!describeFields.containsKey('ActivityType')) {
            return;
        }
        if (!String.isBlank((String) parentRecord.get('ActivityType'))) {
            return;
        }

        String inferred = inferActivityTypeFromText(docMap);
        if (!String.isBlank(inferred)) {
            parentRecord.put('ActivityType', inferred);
            return;
        }

        // Final fallback to keep the flow from failing on required field.
        parentRecord.put('ActivityType', 'Consumption');
    }

    @TestVisible
    private static String inferActivityTypeFromText(Map<String, Object> docMap) {
        if (docMap == null || docMap.isEmpty()) {
            return null;
        }
        List<String> candidateKeys = new List<String>{
            'Water Activity Type',
            'Activity Type',
            'ActivityType',
            'Activity',
            'Type'
        };
        for (String keyName : candidateKeys) {
            String raw = getStringValue(docMap, keyName);
            String inferred = inferActivityTypeFromString(raw);
            if (!String.isBlank(inferred)) {
                return inferred;
            }
        }
        return null;
    }

    @TestVisible
    private static String inferActivityTypeFromString(String rawValue) {
        if (String.isBlank(rawValue)) {
            return null;
        }
        String normalized = rawValue.toLowerCase();
        if (normalized.contains('withdraw')) {
            return 'Withdrawal';
        }
        if (normalized.contains('discharg')) {
            return 'Discharge';
        }
        if (normalized.contains('consump') || normalized.contains('use')) {
            return 'Consumption';
        }
        if (normalized.contains('recycl') || normalized.contains('reuse')) {
            return 'Recycled';
        }
        return null;
    }

    private static void putSupplier(
        SObject parentRecord,
        Map<String, Schema.SObjectField> describeFields,
        Map<String, Object> docMap,
        String keyName
    ) {
        String supplierName = getStringValue(docMap, keyName);
        if (String.isBlank(supplierName) || !describeFields.containsKey('ServiceProviderId')) {
            return;
        }

        Id supplierId = Custom_DocAI_Parser_Utils.findSupplierIdByName(supplierName);
        if (supplierId != null) {
            parentRecord.put('ServiceProviderId', supplierId);
        }
    }

    @TestVisible
    private static Id findSupplierIdByName(String supplierName) {
        return Custom_DocAI_Parser_Utils.findSupplierIdByName(supplierName);
    }

    @TestVisible
    private static SObject selectBestSupplierCandidate(List<SObject> candidates) {
        return Custom_DocAI_Parser_Utils.selectBestSupplierCandidate(candidates);
    }

    @TestVisible
    private static Integer scoreSupplierCandidate(SObject candidate) {
        return Custom_DocAI_Parser_Utils.scoreSupplierCandidate(candidate);
    }

    @TestVisible
    private static String normalizeSupplierName(String rawName) {
        return Custom_DocAI_Parser_Utils.normalizeToken(rawName);
    }

    @TestVisible
    private static String escapeSoqlLikeValue(String rawValue) {
        return Custom_DocAI_Parser_Utils.escapeSoqlLikeValue(rawValue);
    }

    @TestVisible
    private static String resolvePicklistValue(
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

        return Custom_DocAI_Parser_Utils.resolvePicklistValue(describeFields, fieldApi, rawValue, synonyms);
    }

    @TestVisible
    private static String getStringValue(Map<String, Object> docMap, String keyName) {
        Object valueObject = getFieldValue(docMap, keyName);
        if (valueObject == null) {
            return null;
        }
        return Custom_DocAI_Parser_Utils.normalizeNullableString(String.valueOf(valueObject));
    }

    @TestVisible
    private static Date getDateValue(Map<String, Object> docMap, String keyName) {
        String valueString = getStringValue(docMap, keyName);
        if (String.isBlank(valueString)) {
            return null;
        }

        Date dateValue = SDO_DataCloud_DocAI_DocParser.parseDate(valueString);
        if (dateValue != null) {
            return dateValue;
        }

        // Handles month-name format like "May 01, 2026".
        return Custom_DocAI_Parser_Utils.parseMonthNameDate(valueString);
    }

    @TestVisible
    private static Decimal getNumberValue(Map<String, Object> docMap, String keyName) {
        String valueString = getStringValue(docMap, keyName);
        if (String.isBlank(valueString)) {
            return null;
        }
        return SDO_DataCloud_DocAI_DocParser.parseNumber(valueString);
    }

    @TestVisible
    private static Date parseMonthNameDate(String rawValue) {
        return Custom_DocAI_Parser_Utils.parseMonthNameDate(rawValue);
    }

    private static Map<String, Object> getFieldMap(Map<String, Object> docMap, String keyName) {
        if (docMap == null || !docMap.containsKey(keyName)) {
            return new Map<String, Object>();
        }
        Object valueObject = docMap.get(keyName);
        if (!(valueObject instanceof Map<String, Object>)) {
            return new Map<String, Object>();
        }
        return (Map<String, Object>) valueObject;
    }

    private static Object getFieldValue(Map<String, Object> docMap, String keyName) {
        if (docMap == null || !docMap.containsKey(keyName)) {
            return null;
        }
        Object valueObject = docMap.get(keyName);
        if (valueObject instanceof Map<String, Object>) {
            Map<String, Object> fieldMap = (Map<String, Object>) valueObject;
            if (fieldMap.containsKey('value')) {
                return fieldMap.get('value');
            }
        }
        return valueObject;
    }

    @TestVisible
    private static List<Map<String, Object>> extractLineItemMaps(Map<String, Object> docMap) {
        if (docMap == null || docMap.isEmpty()) {
            return new List<Map<String, Object>>();
        }
        List<String> candidateKeys = new List<String>{ 'Line Items', 'LineItems', 'line_items', 'Items', 'Water Line Items' };
        for (String keyName : candidateKeys) {
            if (!docMap.containsKey(keyName)) {
                continue;
            }
            Object rawItems = docMap.get(keyName);
            if (rawItems instanceof Map<String, Object>) {
                Map<String, Object> wrappedField = (Map<String, Object>) rawItems;
                if (wrappedField.containsKey('value')) {
                    rawItems = wrappedField.get('value');
                }
            }
            if (!(rawItems instanceof List<Object>)) {
                continue;
            }
            List<Map<String, Object>> normalizedItems = new List<Map<String, Object>>();
            for (Object rawItem : (List<Object>) rawItems) {
                if (!(rawItem instanceof Map<String, Object>)) {
                    continue;
                }
                Map<String, Object> rawItemMap = (Map<String, Object>) rawItem;
                if (rawItemMap.containsKey('data') && rawItemMap.get('data') instanceof Map<String, Object>) {
                    normalizedItems.add((Map<String, Object>) rawItemMap.get('data'));
                } else if (rawItemMap.containsKey('value') && rawItemMap.get('value') instanceof Map<String, Object>) {
                    normalizedItems.add((Map<String, Object>) rawItemMap.get('value'));
                } else {
                    normalizedItems.add(rawItemMap);
                }
            }
            if (!normalizedItems.isEmpty()) {
                return normalizedItems;
            }
        }
        return new List<Map<String, Object>>();
    }

    /**
     * Doc AI often emits shared/header fields at the document root and only
     * variable values in each line item. Merge root values first, then allow
     * line-item values to override so each generated record is complete.
     */
    @TestVisible
    private static Map<String, Object> mergeLineItemWithRoot(
        Map<String, Object> rootDocMap,
        Map<String, Object> lineItemMap
    ) {
        Map<String, Object> merged = new Map<String, Object>();
        if (rootDocMap != null) {
            merged.putAll(rootDocMap);
        }
        if (lineItemMap != null) {
            merged.putAll(lineItemMap);
        }
        return merged;
    }

    @TestVisible
    private static String normalizeNullableString(String valueString) {
        return Custom_DocAI_Parser_Utils.normalizeNullableString(valueString);
    }

    public class Requests {
        @InvocableVariable(label='JSON String' required=true)
        public String inputJsonString;
    }

    public class Results {
        @InvocableVariable(label='Parent Record')
        public SObject parentRecord;
    }

}