public with sharing class Custom_DocAI_Waste_Parse {
    @InvocableMethod(label='Parse Document AI Waste Values')
    public static List<Results> execute(List<Requests> requestList) {
        List<Results> results = new List<Results>();
        for (Requests request : requestList) {
            Results result = new Results();
            Map<String, Object> docMap = extractDataMap(request.inputJsonString);
            result.parentRecord = buildParentRecord(docMap);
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

        // Explicit business rule: default all parsed waste records to non-hazardous.
        putBoolean(parentRecord, describeFields, 'IsHazardous', false);
        putDate(parentRecord, describeFields, 'StartDate', getDateValue(docMap, 'Start Date'));
        putDate(parentRecord, describeFields, 'EndDate', getDateValue(docMap, 'End Date'));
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

    private static Boolean isWritableField(Map<String, Schema.SObjectField> describeFields, String fieldApi) {
        return describeFields.containsKey(fieldApi) && describeFields.get(fieldApi).getDescribe().isUpdateable();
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
        Map<String, Object> fieldMap = getFieldMap(docMap, keyName);
        Object valueObject = fieldMap.get('value');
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
        Map<String, Object> fieldMap = getFieldMap(docMap, keyName);
        Object valueObject = fieldMap.get('value');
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

    public class Requests {
        @InvocableVariable(label='JSON String' required=true)
        public String inputJsonString;
    }

    public class Results {
        @InvocableVariable(label='Parent Record')
        public GeneratedWaste parentRecord;
    }
}