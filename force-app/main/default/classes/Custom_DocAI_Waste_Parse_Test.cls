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
        System.assertEquals(true, results[0].parentRecord.IsHazardous);
        System.assertEquals(1, results[0].lineItemRecords.size());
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

    @IsTest
    static void testParsesMultipleLineItemsFromArray() {
        Map<String, Object> line1 = new Map<String, Object>{
            'Start Date' => 'Jan 01, 2026',
            'End Date' => 'Jan 31, 2026',
            'Waste Type' => 'Office Paper',
            'Disposal Type' => 'Recycling',
            'Hazardous' => false,
            'Disposal Waste Quantity' => 10.5,
            'Wast Quantity Unit' => 'KG',
            'Net Weight' => '10.1',
            'Gross Weight' => '10.9',
            'Unit of Measure (UOM)' => 'KG',
            'Hazardous Waste Codes' => 'D001',
            'Facility/Vendor Name' => 'Clean Earth',
            'Originating Site/Cost Center' => 'Plant A'
        };
        Map<String, Object> line2 = new Map<String, Object>{
            'Start Date' => new Map<String, Object>{ 'type' => 'string', 'value' => 'Feb 01, 2026' },
            'End Date' => new Map<String, Object>{ 'type' => 'string', 'value' => 'Feb 28, 2026' },
            'Waste Type' => new Map<String, Object>{ 'type' => 'string', 'value' => 'Mixed Recyclables' },
            'Disposal Type' => new Map<String, Object>{ 'type' => 'string', 'value' => 'Landfill' },
            'Hazardous' => new Map<String, Object>{ 'type' => 'boolean', 'value' => true },
            'Disposal Waste Quantity' => new Map<String, Object>{ 'type' => 'number', 'value' => 3.3 },
            'Wast Quantity Unit' => new Map<String, Object>{ 'type' => 'string', 'value' => 'LB' }
        };

        Map<String, Object> rootDocMap = new Map<String, Object>{
            'Line Items' => new List<Object>{ line1, line2 }
        };
        List<Object> payload = new List<Object>{
            new Map<String, Object>{ 'data' => JSON.serialize(rootDocMap) }
        };
        Custom_DocAI_Waste_Parse.Requests request = new Custom_DocAI_Waste_Parse.Requests();
        request.inputJsonString = JSON.serialize(payload);

        List<Custom_DocAI_Waste_Parse.Results> results = Custom_DocAI_Waste_Parse.execute(
            new List<Custom_DocAI_Waste_Parse.Requests>{ request }
        );

        System.assertEquals(1, results.size());
        System.assertEquals(2, results[0].lineItemRecords.size());
        System.assertEquals(Date.newInstance(2026, 1, 1), results[0].lineItemRecords[0].StartDate);
        System.assertEquals(Decimal.valueOf('10.5'), results[0].lineItemRecords[0].DisposedWasteQuantity);
        System.assertEquals(false, results[0].lineItemRecords[0].IsHazardous);
        System.assertEquals(Date.newInstance(2026, 2, 1), results[0].lineItemRecords[1].StartDate);
        System.assertEquals(Decimal.valueOf('3.3'), results[0].lineItemRecords[1].DisposedWasteQuantity);
        System.assertEquals(true, results[0].lineItemRecords[1].IsHazardous);
    }

    @IsTest
    static void testParsesMultipleLineItemsFromWrappedValueArray() {
        Map<String, Object> line1 = new Map<String, Object>{
            'Start Date' => new Map<String, Object>{ 'value' => 'Mar 01, 2026' },
            'End Date' => new Map<String, Object>{ 'value' => 'Mar 31, 2026' },
            'Waste Type' => new Map<String, Object>{ 'value' => 'Office Paper' },
            'Disposal Type' => new Map<String, Object>{ 'value' => 'Recycling' },
            'Hazardous' => new Map<String, Object>{ 'value' => false },
            'Disposal Waste Quantity' => new Map<String, Object>{ 'value' => 5.5 },
            'Wast Quantity Unit' => new Map<String, Object>{ 'value' => 'KG' }
        };
        Map<String, Object> line2 = new Map<String, Object>{
            'Start Date' => new Map<String, Object>{ 'value' => 'Apr 01, 2026' },
            'End Date' => new Map<String, Object>{ 'value' => 'Apr 30, 2026' },
            'Waste Type' => new Map<String, Object>{ 'value' => 'Mixed Recyclables' },
            'Disposal Type' => new Map<String, Object>{ 'value' => 'Landfill' },
            'Hazardous' => new Map<String, Object>{ 'value' => true },
            'Disposal Waste Quantity' => new Map<String, Object>{ 'value' => 2.75 },
            'Wast Quantity Unit' => new Map<String, Object>{ 'value' => 'LB' }
        };

        Map<String, Object> rootDocMap = new Map<String, Object>{
            'Line Items' => new Map<String, Object>{
                'type' => 'array',
                'value' => new List<Object>{ line1, line2 }
            }
        };
        List<Object> payload = new List<Object>{
            new Map<String, Object>{ 'data' => JSON.serialize(rootDocMap) }
        };

        Custom_DocAI_Waste_Parse.Requests request = new Custom_DocAI_Waste_Parse.Requests();
        request.inputJsonString = JSON.serialize(payload);
        List<Custom_DocAI_Waste_Parse.Results> results = Custom_DocAI_Waste_Parse.execute(
            new List<Custom_DocAI_Waste_Parse.Requests>{ request }
        );

        System.assertEquals(1, results.size());
        System.assertEquals(2, results[0].lineItemRecords.size());
        System.assertEquals(false, results[0].lineItemRecords[0].IsHazardous);
        System.assertEquals(true, results[0].lineItemRecords[1].IsHazardous);
        System.assertEquals(Decimal.valueOf('5.5'), results[0].lineItemRecords[0].DisposedWasteQuantity);
        System.assertEquals(Decimal.valueOf('2.75'), results[0].lineItemRecords[1].DisposedWasteQuantity);
    }

    @IsTest
    static void testEndDateFallbackKeyParsesCorrectly() {
        Map<String, Object> line1 = new Map<String, Object>{
            'StartDate' => new Map<String, Object>{ 'value' => 'May 01, 2026' },
            'EndDate' => new Map<String, Object>{ 'value' => 'May 31, 2026' },
            'Waste Type' => new Map<String, Object>{ 'value' => 'Office Paper' },
            'Disposal Type' => new Map<String, Object>{ 'value' => 'Recycling' },
            'Hazardous' => new Map<String, Object>{ 'value' => false },
            'Disposal Waste Quantity' => new Map<String, Object>{ 'value' => 9.5 },
            'Wast Quantity Unit' => new Map<String, Object>{ 'value' => 'KG' }
        };
        Map<String, Object> rootDocMap = new Map<String, Object>{
            'Line Items' => new Map<String, Object>{
                'type' => 'array',
                'value' => new List<Object>{ line1 }
            }
        };
        List<Object> payload = new List<Object>{
            new Map<String, Object>{ 'data' => JSON.serialize(rootDocMap) }
        };

        Custom_DocAI_Waste_Parse.Requests request = new Custom_DocAI_Waste_Parse.Requests();
        request.inputJsonString = JSON.serialize(payload);
        List<Custom_DocAI_Waste_Parse.Results> results = Custom_DocAI_Waste_Parse.execute(
            new List<Custom_DocAI_Waste_Parse.Requests>{ request }
        );

        System.assertEquals(1, results.size());
        System.assertEquals(1, results[0].lineItemRecords.size());
        System.assertEquals(Date.newInstance(2026, 5, 31), results[0].lineItemRecords[0].EndDate);
    }
}
