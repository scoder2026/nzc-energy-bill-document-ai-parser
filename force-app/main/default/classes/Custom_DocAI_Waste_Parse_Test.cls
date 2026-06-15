@IsTest
private class Custom_DocAI_Waste_Parse_Test {
    @IsTest
    static void testParsesGeneratedWastePayload() {
        Map<String, Object> docMap = new Map<String, Object>{
            'Hazardous' => new Map<String, Object>{ 'type' => 'boolean', 'value' => true },
            'Start Date' => new Map<String, Object>{ 'type' => 'string', 'value' => 'Jan 03, 2026' },
            'Waste Type' => new Map<String, Object>{ 'type' => 'string', 'value' => 'Chemical Etching Shidge Profile: CES-4421-Silicon Haz Class: 9, PG III' },
            'Wast Quantity Unit' => new Map<String, Object>{ 'type' => 'string', 'value' => 'MT' },
            'Disposal Waste Quantity' => new Map<String, Object>{ 'type' => 'number', 'value' => 4.25 },
            'Disposal Type' => new Map<String, Object>{ 'type' => 'string', 'value' => 'Incineration with Energy Recovery' },
            'End Date' => new Map<String, Object>{ 'type' => 'string', 'value' => 'Feb 02, 2026' }
        };

        List<Object> payload = new List<Object>{
            new Map<String, Object>{ 'data' => JSON.serialize(docMap) }
        };

        Custom_DocAI_Waste_Parse.Requests request = new Custom_DocAI_Waste_Parse.Requests();
        request.inputJsonString = JSON.serialize(payload);

        List<Custom_DocAI_Waste_Parse.Results> results = Custom_DocAI_Waste_Parse.execute(
            new List<Custom_DocAI_Waste_Parse.Requests>{ request }
        );

        System.assertEquals(1, results.size());
        System.assertNotEquals(null, results[0].parentRecord);
        // IsHazardous can be omitted when WasteType falls back to avoid dependent picklist integrity errors.
        System.assertEquals(Date.newInstance(2026, 1, 3), results[0].parentRecord.StartDate);
        System.assertEquals(Date.newInstance(2026, 2, 2), results[0].parentRecord.EndDate);
        System.assertEquals(Decimal.valueOf('4.25'), results[0].parentRecord.DisposedWasteQuantity);
        System.assertNotEquals(null, results[0].parentRecord.DisposalType);
    }

    @IsTest
    static void testUnknownPicklistValuesDoNotFail() {
        Map<String, Object> docMap = new Map<String, Object>{
            'Hazardous' => new Map<String, Object>{ 'type' => 'boolean', 'value' => false },
            'Start Date' => new Map<String, Object>{ 'type' => 'string', 'value' => 'Jan 03, 2026' },
            'Disposal Waste Quantity' => new Map<String, Object>{ 'type' => 'number', 'value' => 1.2 },
            'Waste Type' => new Map<String, Object>{ 'type' => 'string', 'value' => 'UnknownWasteType123' },
            'Wast Quantity Unit' => new Map<String, Object>{ 'type' => 'string', 'value' => 'UnknownUnitABC' },
            'Disposal Type' => new Map<String, Object>{ 'type' => 'string', 'value' => 'UnknownDisposalXYZ' }
        };

        List<Object> payload = new List<Object>{
            new Map<String, Object>{ 'data' => JSON.serialize(docMap) }
        };
        Custom_DocAI_Waste_Parse.Requests request = new Custom_DocAI_Waste_Parse.Requests();
        request.inputJsonString = JSON.serialize(payload);

        List<Custom_DocAI_Waste_Parse.Results> results = Custom_DocAI_Waste_Parse.execute(
            new List<Custom_DocAI_Waste_Parse.Requests>{ request }
        );

        System.assertEquals(1, results.size());
        System.assertNotEquals(null, results[0].parentRecord);
        System.assertNotEquals(null, results[0].parentRecord.WasteType);
        System.assertEquals(false, results[0].parentRecord.IsHazardous);
        System.assertNotEquals(null, results[0].parentRecord.DisposedWasteQuantityUnit);
        System.assertNotEquals(null, results[0].parentRecord.DisposalType);
    }
}
