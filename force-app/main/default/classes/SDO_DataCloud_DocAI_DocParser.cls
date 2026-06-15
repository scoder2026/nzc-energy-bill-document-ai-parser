public class SDO_DataCloud_DocAI_DocParser {

    public static Object deserializeWithDates(String jsonString, Type apexType) {
        Map<String, Object> docMap = (Map<String, Object>) JSON.deserializeUntyped(jsonString);
        hydrateDateValuesRecursive(docMap);
        return JSON.deserialize(JSON.serialize(docMap), apexType);
    }

    private static void hydrateDateValuesRecursive(Map<String, Object> obj) {
        for (String key : obj.keySet()) {
            Object fieldObj = obj.get(key);
            if (!(fieldObj instanceof Map<String, Object>)) continue;
            Map<String, Object> fieldMap = (Map<String, Object>) fieldObj;
            if (fieldMap.containsKey('value') && fieldMap.get('value') instanceof String) {
                String val = (String) fieldMap.get('value');
                if (String.isNotBlank(val)) {
                    Date parsed = parseDate(val.trim());
                    if (parsed != null) {
                        fieldMap.put('dateValue', String.valueOf(parsed));
                    }
                    Decimal numberParsed = parseNumber(val.trim());
                    if (numberParsed != null) {
                        fieldMap.put('numberValue', numberParsed);
                    }
                }
            } else {
                hydrateDateValuesRecursive(fieldMap);
            }
        }
    }

    public static Date parseDate(String v) {
        Date result = tryParseISO(v);
        if (result != null) return result;

        result = tryParseSeparated(v, '/', true);
        if (result != null) return result;

        result = tryParseSeparated(v, '/', false);
        if (result != null) return result;

        result = tryParseSeparated(v, '-', true);
        if (result != null) return result;

        result = tryParseSeparated(v, '-', false);
        if (result != null) return result;

        return null;
    }

    private static Date tryParseISO(String v) {
        if (v.length() == 10 && v.substring(4, 5) == '-' && v.substring(7, 8) == '-') {
            try {
                Integer year = Integer.valueOf(v.substring(0, 4));
                Integer month = Integer.valueOf(v.substring(5, 7));
                Integer day = Integer.valueOf(v.substring(8, 10));
                if (isValidDate(year, month, day)) {
                    return Date.newInstance(year, month, day);
                }
            } catch (Exception e) {
                return null;
            }
        }
        return null;
    }

    private static Date tryParseSeparated(String v, String separator, Boolean monthFirst) {
        List<String> parts = v.split('\\' + separator);
        if (parts.size() != 3) return null;
        try {
            Integer first = Integer.valueOf(parts[0]);
            Integer second = Integer.valueOf(parts[1]);
            Integer year = Integer.valueOf(parts[2]);
            if (year < 100) year += 2000;

            Integer month = monthFirst ? first : second;
            Integer day = monthFirst ? second : first;

            if (isValidDate(year, month, day)) {
                return Date.newInstance(year, month, day);
            }
        } catch (Exception e) {
            return null;
        }
        return null;
    }

    private static Boolean isValidDate(Integer year, Integer month, Integer day) {
        return year > 0 && year < 9999 &&
               month >= 1 && month <= 12 &&
               day >= 1 && day <= 31;
    }

    public static Decimal parseNumber(String v) {
        String cleaned = v.replaceAll('[^0-9.\\-]', '');
        if (String.isBlank(cleaned)) return null;
        try {
            return Decimal.valueOf(cleaned);
        } catch (Exception e) {
            return null;
        }
    }
}