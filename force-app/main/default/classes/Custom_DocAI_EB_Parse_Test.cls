@IsTest
private class Custom_DocAI_EB_Parse_Test {
    @IsTest
    static void testParsesStationaryAssetEnergyUsePayload() {
        Map<String, Object> docMap = new Map<String, Object>{
            'Supplier Name' => new Map<String, Object>{ 'type' => 'string', 'value' => 'WESTERN HORIZONS GAS CO.' },
            'Is Green Tariff' => new Map<String, Object>{ 'type' => 'boolean', 'value' => false },
            'Invoice Date' => new Map<String, Object>{ 'type' => 'string', 'value' => 'Apr 02, 2026' },
            'Fuel Consumption (kWh)' => new Map<String, Object>{ 'type' => 'number', 'value' => 69658.0 },
            'Account Number' => new Map<String, Object>{ 'type' => 'string', 'value' => '11-223344-5' },
            'Power Factor' => new Map<String, Object>{ 'type' => 'number', 'value' => 0.0 },
            'Unit of Measure' => new Map<String, Object>{ 'type' => 'string', 'value' => 'Therms' },
            'Electricity Consumption kwh' => new Map<String, Object>{ 'type' => 'number', 'value' => 0.0 },
            'Fuel Consumption' => new Map<String, Object>{ 'type' => 'number', 'value' => 2378.2 },
            'Billing End Date' => new Map<String, Object>{ 'type' => 'string', 'value' => 'Mar 31, 2026' },
            'Total Energy Charges' => new Map<String, Object>{ 'type' => 'number', 'value' => 1540.69 },
            'Fuel Consumption (GJ)' => new Map<String, Object>{ 'type' => 'number', 'value' => 0.0 },
            'Billing Start Date' => new Map<String, Object>{ 'type' => 'string', 'value' => 'Mar 01, 2026' },
            'Peak Demand kw' => new Map<String, Object>{ 'type' => 'number', 'value' => 0.0 },
            'Fuel Type' => new Map<String, Object>{ 'type' => 'string', 'value' => 'Natural Gas' }
        };

        List<Object> payload = new List<Object>{
            new Map<String, Object>{ 'data' => JSON.serialize(docMap) }
        };

        Custom_DocAI_EB_Parse.Requests request = new Custom_DocAI_EB_Parse.Requests();
        request.inputJsonString = JSON.serialize(payload);

        Test.startTest();
        List<Custom_DocAI_EB_Parse.Results> results = Custom_DocAI_EB_Parse.execute(
            new List<Custom_DocAI_EB_Parse.Requests>{ request }
        );
        Test.stopTest();

        System.assertEquals(1, results.size());
        System.assertNotEquals(null, results[0].parentRecord);
        System.assertEquals(Date.newInstance(2026, 3, 1), results[0].parentRecord.StartDate);
        System.assertEquals(Date.newInstance(2026, 3, 31), results[0].parentRecord.EndDate);
        System.assertEquals(Date.newInstance(2026, 4, 2), results[0].parentRecord.CarbonFootprintReportDate);
        System.assertEquals(Decimal.valueOf('2378.2'), results[0].parentRecord.FuelConsumption);
        String fuelUnit = results[0].parentRecord.FuelConsumptionUnit;
        String fuelType = results[0].parentRecord.FuelType;
        if (fuelUnit != null) {
            System.assertEquals('Therms', fuelUnit);
        }
        System.assertNotEquals(null, fuelType);
    }

    @IsTest
    static void testSupplierMatchingHelpers() {
        System.assertEquals(
            'western horizons gas co',
            Custom_DocAI_EB_Parse.normalizeSupplierName('  WESTERN   HORIZONS GAS CO. ')
        );
        System.assertEquals(
            'acme and fuel',
            Custom_DocAI_EB_Parse.normalizeSupplierName('ACME & Fuel')
        );
        System.assertEquals(
            'ACME\\%\\_Fuel',
            Custom_DocAI_EB_Parse.escapeSoqlLikeValue('ACME%_Fuel')
        );
    }

    @IsTest
    static void testSupplierCandidateScoringSelection() {
        SObject neutral = Schema.getGlobalDescribe().get('Supplier').newSObject();
        neutral.put('Name', 'Neutral Supplier');
        neutral.put('Focus__c', 'standard');

        SObject preferredActive = Schema.getGlobalDescribe().get('Supplier').newSObject();
        preferredActive.put('Name', 'Preferred Supplier');
        preferredActive.put('Stage_Status__c', 'Active');
        preferredActive.put('CompanyRelationshipType', 'Preferred');

        Integer neutralScore = Custom_DocAI_EB_Parse.scoreSupplierCandidate(neutral);
        Integer preferredScore = Custom_DocAI_EB_Parse.scoreSupplierCandidate(preferredActive);
        System.assert(preferredScore > neutralScore);

        SObject selected = Custom_DocAI_EB_Parse.selectBestSupplierCandidate(
            new List<SObject>{ neutral, preferredActive }
        );
        System.assertEquals('Preferred Supplier', (String) selected.get('Name'));
    }

    @IsTest
    static void testUnmatchedPicklistValuesDoNotFailParsing() {
        Map<String, Object> docMap = new Map<String, Object>{
            'Invoice Date' => new Map<String, Object>{ 'type' => 'string', 'value' => 'Apr 02, 2026' },
            'Billing End Date' => new Map<String, Object>{ 'type' => 'string', 'value' => 'Mar 31, 2026' },
            'Billing Start Date' => new Map<String, Object>{ 'type' => 'string', 'value' => 'Mar 01, 2026' },
            'Fuel Consumption' => new Map<String, Object>{ 'type' => 'number', 'value' => 2378.2 },
            'Unit of Measure' => new Map<String, Object>{ 'type' => 'string', 'value' => 'CompletelyUnknownUnit' },
            'Fuel Type' => new Map<String, Object>{ 'type' => 'string', 'value' => 'TotallyUnknownFuel' }
        };

        List<Object> payload = new List<Object>{
            new Map<String, Object>{ 'data' => JSON.serialize(docMap) }
        };

        Custom_DocAI_EB_Parse.Requests request = new Custom_DocAI_EB_Parse.Requests();
        request.inputJsonString = JSON.serialize(payload);

        List<Custom_DocAI_EB_Parse.Results> results = Custom_DocAI_EB_Parse.execute(
            new List<Custom_DocAI_EB_Parse.Requests>{ request }
        );

        System.assertEquals(1, results.size());
        System.assertNotEquals(null, results[0].parentRecord);
        System.assertEquals(Decimal.valueOf('2378.2'), results[0].parentRecord.FuelConsumption);
        System.assertEquals(null, results[0].parentRecord.FuelConsumptionUnit);
        System.assertNotEquals(null, results[0].parentRecord.FuelType);
    }

    @IsTest
    static void testParsesMultipleEnergyLineItemsFromWrappedArray() {
        Map<String, Object> line1 = new Map<String, Object>{
            'Billing Start Date' => new Map<String, Object>{ 'type' => 'string', 'value' => 'Mar 01, 2026' },
            'Billing End Date' => new Map<String, Object>{ 'type' => 'string', 'value' => 'Mar 31, 2026' },
            'Invoice Date' => new Map<String, Object>{ 'type' => 'string', 'value' => 'Apr 02, 2026' },
            'Fuel Consumption' => new Map<String, Object>{ 'type' => 'number', 'value' => 100.0 },
            'Unit of Measure' => new Map<String, Object>{ 'type' => 'string', 'value' => 'Therms' },
            'Fuel Type' => new Map<String, Object>{ 'type' => 'string', 'value' => 'Natural Gas' }
        };
        Map<String, Object> line2 = new Map<String, Object>{
            'Billing Start Date' => new Map<String, Object>{ 'type' => 'string', 'value' => 'Apr 01, 2026' },
            'Billing End Date' => new Map<String, Object>{ 'type' => 'string', 'value' => 'Apr 30, 2026' },
            'Invoice Date' => new Map<String, Object>{ 'type' => 'string', 'value' => 'May 03, 2026' },
            'Fuel Consumption' => new Map<String, Object>{ 'type' => 'number', 'value' => 200.0 },
            'Unit of Measure' => new Map<String, Object>{ 'type' => 'string', 'value' => 'Therms' },
            'Fuel Type' => new Map<String, Object>{ 'type' => 'string', 'value' => 'Natural Gas' }
        };
        Map<String, Object> docMap = new Map<String, Object>{
            'Line Items' => new Map<String, Object>{
                'type' => 'array',
                'value' => new List<Object>{
                    new Map<String, Object>{ 'type' => 'object', 'value' => line1 },
                    new Map<String, Object>{ 'type' => 'object', 'value' => line2 }
                }
            }
        };
        List<Object> payload = new List<Object>{
            new Map<String, Object>{ 'data' => JSON.serialize(docMap) }
        };

        List<StnryAssetEnrgyUse> parsed = Custom_DocAI_EB_Parse.parseEnergyRecords(JSON.serialize(payload));
        System.assertEquals(2, parsed.size());
        System.assertEquals(Decimal.valueOf('100'), parsed[0].FuelConsumption);
        System.assertEquals(Decimal.valueOf('200'), parsed[1].FuelConsumption);
        System.assertEquals(Date.newInstance(2026, 4, 30), parsed[1].EndDate);
        System.assertNotEquals(null, parsed[0].Name);
        System.assertNotEquals(null, parsed[1].Name);
    }

    @IsTest
    static void testEnergyDateFallbackParsesEndDate() {
        Map<String, Object> docMap = new Map<String, Object>{
            'Start Date' => new Map<String, Object>{ 'type' => 'string', 'value' => 'Mar 01, 2026' },
            'End Date' => new Map<String, Object>{ 'type' => 'string', 'value' => 'Mar 31, 2026' },
            'Fuel Consumption' => new Map<String, Object>{ 'type' => 'number', 'value' => 2378.2 }
        };
        List<Object> payload = new List<Object>{
            new Map<String, Object>{ 'data' => JSON.serialize(docMap) }
        };
        List<StnryAssetEnrgyUse> parsed = Custom_DocAI_EB_Parse.parseEnergyRecords(JSON.serialize(payload));
        System.assertEquals(1, parsed.size());
        System.assertEquals(Date.newInstance(2026, 3, 31), parsed[0].EndDate);
    }
}
