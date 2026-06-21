public with sharing class Custom_DocAI_EB_Parse {
    public static List<StnryAssetEnrgyUse> parseEnergyRecords(String inputJsonString) {
        Map<String, Object> docMap = extractDataMap(inputJsonString);
        List<Map<String, Object>> lineItemMaps = extractLineItemMaps(docMap);
        List<StnryAssetEnrgyUse> parsedItems = new List<StnryAssetEnrgyUse>();
        if (lineItemMaps.isEmpty()) {
            parsedItems.add(buildParentRecord(docMap));
        } else {
            for (Map<String, Object> lineItemMap : lineItemMaps) {
                parsedItems.add(buildParentRecord(lineItemMap));
            }
        }
        Integer sequence = 1;
        for (StnryAssetEnrgyUse parsedItem : parsedItems) {
            if (String.isBlank(parsedItem.Name)) {
                String typeToken = String.isBlank(parsedItem.FuelType) ? 'Line Item' : parsedItem.FuelType;
                parsedItem.Name = typeToken + ' #' + String.valueOf(sequence);
            }
            sequence++;
        }
        return parsedItems;
    }

    @InvocableMethod(label='Parse Document AI EnergyBill Values')
    public static List<Results> execute(List<Requests> requestList) {
        List<Results> results = new List<Results>();
        for (Requests request : requestList) {
            Results result = new Results();
            List<StnryAssetEnrgyUse> parsedItems = parseEnergyRecords(request.inputJsonString);
            result.parentRecord = parsedItems.isEmpty() ? null : parsedItems[0];
            results.add(result);
        }
        return results;
    }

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

    private static StnryAssetEnrgyUse buildParentRecord(Map<String, Object> docMap) {
        StnryAssetEnrgyUse parentRecord = new StnryAssetEnrgyUse();
        Map<String, Schema.SObjectField> describeFields = StnryAssetEnrgyUse.SObjectType.getDescribe().fields.getMap();

        putDate(parentRecord, describeFields, 'StartDate', getDateValueWithFallback(docMap, new List<String>{ 'Billing Start Date', 'Start Date', 'StartDate' }));
        putDate(parentRecord, describeFields, 'EndDate', getDateValueWithFallback(docMap, new List<String>{ 'Billing End Date', 'End Date', 'EndDate' }));
        putDate(parentRecord, describeFields, 'CarbonFootprintReportDate', getDateValue(docMap, 'Invoice Date'));
        putNumber(parentRecord, describeFields, 'FuelConsumptionInKwh', getNumberValue(docMap, 'Fuel Consumption (kWh)'));
        putNumber(parentRecord, describeFields, 'FinalEnergyConsumption', getNumberValue(docMap, 'Electricity Consumption kwh'));
        putNumber(parentRecord, describeFields, 'FuelConsumption', getNumberValue(docMap, 'Fuel Consumption'));
        putNumber(parentRecord, describeFields, 'FuelConsumptionInGigajoule', getNumberValue(docMap, 'Fuel Consumption (GJ)'));
        putPicklist(
            parentRecord,
            describeFields,
            'FuelConsumptionUnit',
            getStringValue(docMap, 'Unit of Measure'),
            new Map<String, String>{
                'kwh' => 'kWh',
                'kilowatt hour' => 'kWh',
                'kilowatt hours' => 'kWh',
                'kw h' => 'kWh',
                'therm' => 'Therms',
                'therms' => 'Therms',
                'gigajoule' => 'Gigajoules',
                'gigajoules' => 'Gigajoules',
                'gj' => 'Gigajoules'
            }
        );
        putPicklist(
            parentRecord,
            describeFields,
            'FuelType',
            getStringValue(docMap, 'Fuel Type'),
            new Map<String, String>{
                'natural gas' => 'Natural Gas',
                'nat gas' => 'Natural Gas',
                'diesel' => 'Diesel',
                'gasoline' => 'Gasoline',
                'petrol' => 'Gasoline',
                'lpg' => 'LPG'
            }
        );
        putRequiredPicklistFallback(
            parentRecord,
            describeFields,
            'FuelType',
            new List<String>{ 'Natural Gas', 'Diesel', 'Gasoline', 'LPG' }
        );
        putId(parentRecord, describeFields, 'SupplierId', findSupplierIdByName(getStringValue(docMap, 'Supplier Name')));

        return parentRecord;
    }

    private static void putString(SObject recordValue, Map<String, Schema.SObjectField> describeFields, String fieldApi, String value) {
        if (String.isBlank(value) || !isWritableField(describeFields, fieldApi)) {
            return;
        }
        recordValue.put(fieldApi, value);
    }

    private static void putDate(SObject recordValue, Map<String, Schema.SObjectField> describeFields, String fieldApi, Date value) {
        if (value == null || !isWritableField(describeFields, fieldApi)) {
            return;
        }
        recordValue.put(fieldApi, value);
    }

    private static void putNumber(SObject recordValue, Map<String, Schema.SObjectField> describeFields, String fieldApi, Decimal value) {
        if (value == null || !isWritableField(describeFields, fieldApi)) {
            return;
        }
        recordValue.put(fieldApi, value);
    }

    private static void putId(SObject recordValue, Map<String, Schema.SObjectField> describeFields, String fieldApi, Id value) {
        if (value == null || !isWritableField(describeFields, fieldApi)) {
            return;
        }
        recordValue.put(fieldApi, value);
    }

    private static void putPicklist(
        SObject recordValue,
        Map<String, Schema.SObjectField> describeFields,
        String fieldApi,
        String rawValue,
        Map<String, String> synonyms
    ) {
        if (String.isBlank(rawValue) || !isWritableField(describeFields, fieldApi)) {
            return;
        }
        String resolvedValue = Custom_DocAI_Parser_Utils.resolvePicklistValue(describeFields, fieldApi, rawValue, synonyms);
        if (resolvedValue != null) {
            recordValue.put(fieldApi, resolvedValue);
        }
    }

    private static void putRequiredPicklistFallback(
        SObject recordValue,
        Map<String, Schema.SObjectField> describeFields,
        String fieldApi,
        List<String> preferredValues
    ) {
        if (!isWritableField(describeFields, fieldApi)) {
            return;
        }
        Object existing = recordValue.get(fieldApi);
        if (existing != null && !String.isBlank(String.valueOf(existing))) {
            return;
        }
        Schema.DescribeFieldResult fieldDescribe = describeFields.get(fieldApi).getDescribe();
        List<Schema.PicklistEntry> entries = fieldDescribe.getPicklistValues();
        if (entries == null || entries.isEmpty()) {
            return;
        }

        Set<String> activeValues = new Set<String>();
        String firstActiveValue;
        for (Schema.PicklistEntry entry : entries) {
            if (!entry.isActive()) {
                continue;
            }
            if (firstActiveValue == null) {
                firstActiveValue = entry.getValue();
            }
            activeValues.add(entry.getValue());
        }
        for (String preferredValue : preferredValues) {
            if (activeValues.contains(preferredValue)) {
                recordValue.put(fieldApi, preferredValue);
                return;
            }
        }
        if (firstActiveValue != null) {
            recordValue.put(fieldApi, firstActiveValue);
        }
    }

    private static Boolean isWritableField(Map<String, Schema.SObjectField> describeFields, String fieldApi) {
        if (!describeFields.containsKey(fieldApi)) {
            return false;
        }
        Schema.DescribeFieldResult fieldDescribe = describeFields.get(fieldApi).getDescribe();
        return fieldDescribe.isCreateable() || fieldDescribe.isUpdateable();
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

    private static String getStringValue(Map<String, Object> docMap, String keyName) {
        Object valueObject = getFieldValue(docMap, keyName);
        if (valueObject == null) {
            return null;
        }
        return Custom_DocAI_Parser_Utils.normalizeNullableString(String.valueOf(valueObject));
    }

    private static Date getDateValue(Map<String, Object> docMap, String keyName) {
        String valueString = getStringValue(docMap, keyName);
        if (String.isBlank(valueString)) {
            return null;
        }
        Date parsedDate = SDO_DataCloud_DocAI_DocParser.parseDate(valueString);
        if (parsedDate != null) {
            return parsedDate;
        }
        return Custom_DocAI_Parser_Utils.parseMonthNameDate(valueString);
    }

    private static Date getDateValueWithFallback(Map<String, Object> docMap, List<String> keyNames) {
        for (String keyName : keyNames) {
            Date parsed = getDateValue(docMap, keyName);
            if (parsed != null) {
                return parsed;
            }
        }
        return null;
    }

    private static Decimal getNumberValue(Map<String, Object> docMap, String keyName) {
        String valueString = getStringValue(docMap, keyName);
        if (String.isBlank(valueString)) {
            return null;
        }
        return SDO_DataCloud_DocAI_DocParser.parseNumber(valueString);
    }

    private static Date parseMonthNameDate(String rawValue) {
        return Custom_DocAI_Parser_Utils.parseMonthNameDate(rawValue);
    }

    private static Boolean getBooleanValue(Map<String, Object> docMap, String keyName) {
        Object valueObject = getFieldValue(docMap, keyName);
        if (valueObject == null) {
            return null;
        }
        if (valueObject instanceof Boolean) {
            return (Boolean) valueObject;
        }
        String normalized = String.valueOf(valueObject).trim().toLowerCase();
        if (normalized == 'true' || normalized == 'yes' || normalized == 'y' || normalized == '1') {
            return true;
        }
        if (normalized == 'false' || normalized == 'no' || normalized == 'n' || normalized == '0') {
            return false;
        }
        return null;
    }

    private static String normalizeNullableString(String valueString) {
        return Custom_DocAI_Parser_Utils.normalizeNullableString(valueString);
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
        List<String> candidateKeys = new List<String>{ 'Line Items', 'LineItems', 'line_items', 'Items', 'Energy Line Items' };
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

    public class Requests {
        @InvocableVariable(label='JSON String' required=true)
        public String inputJsonString;
    }

    public class Results {
        @InvocableVariable(label='Parent Record')
        public StnryAssetEnrgyUse parentRecord;
    }
}