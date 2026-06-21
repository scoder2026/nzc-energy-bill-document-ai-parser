public with sharing class Custom_DocAI_Waste_Parse {
    public static List<GeneratedWaste> parseWasteRecords(String inputJsonString) {
        Map<String, Object> docMap = extractDataMap(inputJsonString);
        List<Map<String, Object>> lineItemMaps = extractLineItemMaps(docMap);
        List<GeneratedWaste> parsedItems = new List<GeneratedWaste>();
        if (lineItemMaps.isEmpty()) {
            parsedItems.add(buildParentRecord(docMap));
        } else {
            for (Map<String, Object> lineItemMap : lineItemMaps) {
                parsedItems.add(buildParentRecord(lineItemMap));
            }
        }
        Integer sequence = 1;
        for (GeneratedWaste parsedItem : parsedItems) {
            if (String.isBlank(parsedItem.Name)) {
                String wasteTypeToken = String.isBlank(parsedItem.WasteType) ? 'Line Item' : parsedItem.WasteType;
                parsedItem.Name = wasteTypeToken + ' #' + String.valueOf(sequence);
            }
            sequence++;
        }
        return parsedItems;
    }

    @InvocableMethod(label='Parse Document AI Waste Values')
    public static List<Results> execute(List<Requests> requestList) {
        List<Results> results = new List<Results>();
        for (Requests request : requestList) {
            Results result = new Results();
            List<GeneratedWaste> parsedItems = parseWasteRecords(request.inputJsonString);
            result.parentRecord = parsedItems.isEmpty() ? null : parsedItems[0];
            result.lineItemRecords = parsedItems;
            results.add(result);
        }
        return results;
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

    private static GeneratedWaste buildParentRecord(Map<String, Object> docMap) {
        GeneratedWaste parentRecord = new GeneratedWaste();
        Map<String, Schema.SObjectField> describeFields = GeneratedWaste.SObjectType.getDescribe().fields.getMap();

        String rawWasteType = getStringValue(docMap, 'Waste Type');
        String resolvedWasteType = Custom_DocAI_Parser_Utils.resolvePicklistValue(
            describeFields,
            'WasteType',
            rawWasteType,
            new Map<String, String>{
                // Non-hazardous canonical mappings (English API values).
                'paper' => 'Office Paper',
                'papel' => 'Office Paper',
                'papier' => 'Office Paper',
                'office paper' => 'Office Paper',
                'mixed paper' => 'Mixed Paper (general)',
                'mixed paper general' => 'Mixed Paper (general)',
                'carton' => 'Corrugated Containers',
                'cardboard' => 'Corrugated Containers',
                'corrugated' => 'Corrugated Containers',
                'aluminum cans' => 'Aluminum Cans',
                'latas de aluminio' => 'Aluminum Cans',
                'food waste' => 'Food Waste',
                'residuos alimentarios' => 'Food Waste',
                'mixed recyclables' => 'Mixed Recyclables',
                'recyclables mixtos' => 'Mixed Recyclables',
                'mixed msw' => 'Mixed MSW (municipal solid waste)',
                'municipal solid waste' => 'Mixed MSW (municipal solid waste)'
            }
        );
        if (resolvedWasteType == null) {
            resolvedWasteType = getSafeWasteTypeFallback(describeFields);
        }
        putString(parentRecord, describeFields, 'WasteType', resolvedWasteType);

        Boolean hazardousValue = getBooleanValue(docMap, 'Hazardous');
        putBoolean(parentRecord, describeFields, 'IsHazardous', hazardousValue == null ? false : hazardousValue);
        putDate(parentRecord, describeFields, 'StartDate', getDateValueWithFallback(docMap, new List<String>{ 'Start Date', 'StartDate' }));
        putDate(parentRecord, describeFields, 'EndDate', getDateValueWithFallback(docMap, new List<String>{ 'End Date', 'EndDate', 'Billing End Date' }));
        putNumber(parentRecord, describeFields, 'DisposedWasteQuantity', getNumberValue(docMap, 'Disposal Waste Quantity'));
        String resolvedQuantityUnit = Custom_DocAI_Parser_Utils.resolvePicklistValue(
            describeFields,
            'DisposedWasteQuantityUnit',
            getStringValueWithFallback(docMap, new List<String>{ 'Wast Quantity Unit', 'Waste Quantity Unit' }),
            new Map<String, String>{
                'mt' => 'MT',
                'tonelada metrica' => 'MT',
                'tonelada métrica' => 'MT',
                'metric ton' => 'MT',
                'metric tons' => 'MT',
                'tonne' => 'MT',
                'tonnes' => 'MT',
                'kg' => 'KG',
                'kilogramo' => 'KG',
                'kilogramos' => 'KG',
                'kilogram' => 'KG',
                'kilograms' => 'KG',
                'lb' => 'LB',
                'lbs' => 'LB'
            }
        );
        if (resolvedQuantityUnit == null) {
            resolvedQuantityUnit = getSafeQuantityUnitFallback(describeFields);
        }
        putString(parentRecord, describeFields, 'DisposedWasteQuantityUnit', resolvedQuantityUnit);

        String resolvedDisposalType = Custom_DocAI_Parser_Utils.resolvePicklistValue(
            describeFields,
            'DisposalType',
            getStringValue(docMap, 'Disposal Type'),
            new Map<String, String>{
                'incineration with energy recovery' => 'Incineration with Energy Recovery',
                'incineracion con recuperacion de energia' => 'Incineration with Energy Recovery',
                'incinération avec récupération d énergie' => 'Incineration with Energy Recovery',
                'incineration' => 'Incineration',
                'recycling' => 'Recycling',
                'reciclaje' => 'Recycling',
                'recyclage' => 'Recycling',
                'landfill' => 'Landfill',
                'vertedero' => 'Landfill',
                'mise en décharge' => 'Landfill',
                'composting' => 'Composting'
            }
        );
        if (resolvedDisposalType == null) {
            resolvedDisposalType = getSafeDisposalTypeFallback(describeFields);
        }
        putString(parentRecord, describeFields, 'DisposalType', resolvedDisposalType);
        putNumber(parentRecord, describeFields, 'NetWeight', getNumberValue(docMap, 'Net Weight'));
        putNumber(parentRecord, describeFields, 'GrossWeight', getNumberValue(docMap, 'Gross Weight'));
        putString(parentRecord, describeFields, 'HazardousWasteCodes', getStringValue(docMap, 'Hazardous Waste Codes'));
        putString(parentRecord, describeFields, 'OriginatingSiteOrCostCenter', getStringValue(docMap, 'Originating Site/Cost Center'));
        putString(parentRecord, describeFields, 'FacilityVendorName', getStringValue(docMap, 'Facility/Vendor Name'));
        putStringToFirstWritable(
            parentRecord,
            describeFields,
            new List<String>{ 'FacilityVendorName', 'ServiceProviderName', 'ServiceProviderId' },
            getStringValue(docMap, 'Facility/Vendor Name')
        );
        putStringToFirstWritable(
            parentRecord,
            describeFields,
            new List<String>{ 'OriginatingSiteOrCostCenter', 'SourceSite', 'CostCenter' },
            getStringValue(docMap, 'Originating Site/Cost Center')
        );
        putStringToFirstWritable(
            parentRecord,
            describeFields,
            new List<String>{ 'HazardousWasteCodes', 'WasteCodes', 'RegulatoryWasteCode' },
            getStringValue(docMap, 'Hazardous Waste Codes')
        );
        putPicklistToFirstWritable(
            parentRecord,
            describeFields,
            new List<String>{ 'UnitOfMeasure', 'DisposedWasteQuantityUnit' },
            getStringValue(docMap, 'Unit of Measure (UOM)'),
            new Map<String, String>{
                'mt' => 'MT',
                'metric ton' => 'MT',
                'metric tons' => 'MT',
                'tonne' => 'MT',
                'tonnes' => 'MT',
                'kg' => 'KG',
                'kilogram' => 'KG',
                'kilograms' => 'KG',
                'lb' => 'LB',
                'lbs' => 'LB'
            }
        );

        return parentRecord;
    }

    private static String getSafeWasteTypeFallback(Map<String, Schema.SObjectField> describeFields) {
        List<String> preferredDefaults = new List<String>{
            'Mixed MSW (municipal solid waste)',
            'Mixed Recyclables',
            'Office Paper'
        };
        for (String preferred : preferredDefaults) {
            String resolved = Custom_DocAI_Parser_Utils.resolvePicklistValue(
                describeFields,
                'WasteType',
                preferred,
                null
            );
            if (resolved != null) {
                return resolved;
            }
        }
        return getFirstActivePicklistValue(describeFields, 'WasteType');
    }

    private static void putDate(SObject recordValue, Map<String, Schema.SObjectField> describeFields, String fieldApi, Date value) {
        if (value == null || !isWritableField(describeFields, fieldApi)) {
            return;
        }
        recordValue.put(fieldApi, value);
    }

    private static void putString(SObject recordValue, Map<String, Schema.SObjectField> describeFields, String fieldApi, String value) {
        if (String.isBlank(value) || !isWritableField(describeFields, fieldApi)) {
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

    private static void putBoolean(SObject recordValue, Map<String, Schema.SObjectField> describeFields, String fieldApi, Boolean value) {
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

    private static void putStringToFirstWritable(
        SObject recordValue,
        Map<String, Schema.SObjectField> describeFields,
        List<String> fieldApis,
        String value
    ) {
        if (String.isBlank(value)) {
            return;
        }
        for (String fieldApi : fieldApis) {
            if (isWritableField(describeFields, fieldApi)) {
                recordValue.put(fieldApi, value);
                return;
            }
        }
    }

    private static void putPicklistToFirstWritable(
        SObject recordValue,
        Map<String, Schema.SObjectField> describeFields,
        List<String> fieldApis,
        String rawValue,
        Map<String, String> synonyms
    ) {
        if (String.isBlank(rawValue)) {
            return;
        }
        for (String fieldApi : fieldApis) {
            if (!isWritableField(describeFields, fieldApi)) {
                continue;
            }
            String resolvedValue = Custom_DocAI_Parser_Utils.resolvePicklistValue(describeFields, fieldApi, rawValue, synonyms);
            if (resolvedValue != null) {
                recordValue.put(fieldApi, resolvedValue);
                return;
            }
        }
    }

    private static Boolean isWritableField(Map<String, Schema.SObjectField> describeFields, String fieldApi) {
        return describeFields.containsKey(fieldApi);
    }

    private static String getFirstActivePicklistValue(Map<String, Schema.SObjectField> describeFields, String fieldApi) {
        if (!describeFields.containsKey(fieldApi)) {
            return null;
        }
        for (Schema.PicklistEntry entry : describeFields.get(fieldApi).getDescribe().getPicklistValues()) {
            if (entry.isActive()) {
                return entry.getValue();
            }
        }
        return null;
    }

    private static String getSafeDisposalTypeFallback(Map<String, Schema.SObjectField> describeFields) {
        List<String> preferredDefaults = new List<String>{ 'Landfill', 'Recycling', 'Composting' };
        for (String preferred : preferredDefaults) {
            String resolved = Custom_DocAI_Parser_Utils.resolvePicklistValue(describeFields, 'DisposalType', preferred, null);
            if (resolved != null) {
                return resolved;
            }
        }
        return getFirstActivePicklistValue(describeFields, 'DisposalType');
    }

    private static String getSafeQuantityUnitFallback(Map<String, Schema.SObjectField> describeFields) {
        List<String> preferredDefaults = new List<String>{ 'KG', 'MT', 'LB' };
        for (String preferred : preferredDefaults) {
            String resolved = Custom_DocAI_Parser_Utils.resolvePicklistValue(describeFields, 'DisposedWasteQuantityUnit', preferred, null);
            if (resolved != null) {
                return resolved;
            }
        }
        return getFirstActivePicklistValue(describeFields, 'DisposedWasteQuantityUnit');
    }

    @TestVisible
    private static String getStringValue(Map<String, Object> docMap, String keyName) {
        Object valueObject = getFieldValue(docMap, keyName);
        if (valueObject == null) {
            return null;
        }
        return Custom_DocAI_Parser_Utils.normalizeNullableString(String.valueOf(valueObject));
    }

    private static String getStringValueWithFallback(Map<String, Object> docMap, List<String> keyNames) {
        for (String keyName : keyNames) {
            String value = getStringValue(docMap, keyName);
            if (!String.isBlank(value)) {
                return value;
            }
        }
        return null;
    }

    @TestVisible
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
            Date parsedDate = getDateValue(docMap, keyName);
            if (parsedDate != null) {
                return parsedDate;
            }
        }
        return null;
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
        List<String> candidateKeys = new List<String>{ 'Line Items', 'LineItems', 'line_items', 'Items', 'Waste Line Items' };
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
        public GeneratedWaste parentRecord;

        @InvocableVariable(label='Line Item Records')
        public List<GeneratedWaste> lineItemRecords;
    }
}