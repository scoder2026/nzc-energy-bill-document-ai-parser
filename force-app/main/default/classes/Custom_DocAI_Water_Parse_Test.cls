@IsTest
private class Custom_DocAI_Water_Parse_Test {
    @IsTest
    static void testExtractDataMapFromListAndMapWrappers() {
        Map<String, Object> waterDocMap = buildWaterDocMap();
        String embeddedJson = JSON.serialize(waterDocMap);

        List<Object> wrappedListPayload = new List<Object>{
            new Map<String, Object>{ 'data' => embeddedJson }
        };
        Map<String, Object> wrappedMapPayload = new Map<String, Object>{ 'data' => waterDocMap };

        Map<String, Object> extractedFromList = Custom_DocAI_Water_Parse.extractDataMap(JSON.serialize(wrappedListPayload));
        Map<String, Object> extractedFromMap = Custom_DocAI_Water_Parse.extractDataMap(JSON.serialize(wrappedMapPayload));

        System.assertEquals(
            'Ground Water - Renewable',
            Custom_DocAI_Water_Parse.getStringValue(extractedFromList, 'Activity Source Type')
        );
        System.assertEquals(
            'MELBOURNE WATER',
            Custom_DocAI_Water_Parse.getStringValue(extractedFromMap, 'Water Supplier')
        );
    }

    @IsTest
    static void testTypeParsersAndNullNormalization() {
        Map<String, Object> waterDocMap = buildWaterDocMap();

        System.assertEquals(
            Decimal.valueOf('3100'),
            Custom_DocAI_Water_Parse.getNumberValue(waterDocMap, 'Water Quantity')
        );
        System.assertEquals(
            Date.newInstance(2026, 5, 1),
            Custom_DocAI_Water_Parse.getDateValue(waterDocMap, 'Water Record Start Date')
        );
        System.assertEquals(
            Date.newInstance(2026, 5, 31),
            Custom_DocAI_Water_Parse.getDateValue(waterDocMap, 'Water Record End Date')
        );
        System.assertEquals(
            null,
            Custom_DocAI_Water_Parse.getStringValue(waterDocMap, 'Treatment Type'),
            'literal \"null\" should normalize to null'
        );
    }

    @IsTest
    static void testExecuteReturnsResultSafelyWhenObjectMissing() {
        List<Object> wrappedListPayload = new List<Object>{
            new Map<String, Object>{ 'data' => JSON.serialize(buildWaterDocMap()) }
        };

        Custom_DocAI_Water_Parse.Requests req = new Custom_DocAI_Water_Parse.Requests();
        req.inputJsonString = JSON.serialize(wrappedListPayload);

        Test.startTest();
        List<Custom_DocAI_Water_Parse.Results> results = Custom_DocAI_Water_Parse.execute(
            new List<Custom_DocAI_Water_Parse.Requests>{ req }
        );
        Test.stopTest();

        System.assertEquals(1, results.size());

        Schema.SObjectType waterType = Schema.getGlobalDescribe().get('StnryAssetWaterActvty');
        if (waterType == null) {
            System.assertEquals(null, results[0].parentRecord);
        } else {
            System.assertNotEquals(null, results[0].parentRecord);
            Object quantityValue = results[0].parentRecord.get('Quantity');
            System.assertEquals(Decimal.valueOf('3100'), (Decimal) quantityValue);
        }
    }

    @IsTest
    static void testSupplierNormalizationAndLikeEscapingHelpers() {
        System.assertEquals(
            'melbourne water',
            Custom_DocAI_Water_Parse.normalizeSupplierName('  MELBOURNE   WATER  ')
        );
        System.assertEquals(
            'm and water co',
            Custom_DocAI_Water_Parse.normalizeSupplierName('M & Water Co.')
        );
        System.assertEquals(
            'ACME\\%\\_Water',
            Custom_DocAI_Water_Parse.escapeSoqlLikeValue('ACME%_Water')
        );
    }

    @IsTest
    static void testSupplierCandidateScoringAndSelection() {
        SObject neutral = Schema.getGlobalDescribe().get('Supplier').newSObject();
        neutral.put('Name', 'Melbourne Water Neutral');
        neutral.put('Focus__c', 'standard');

        SObject preferredActive = Schema.getGlobalDescribe().get('Supplier').newSObject();
        preferredActive.put('Name', 'Melbourne Water Preferred');
        preferredActive.put('Stage_Status__c', 'Active');
        preferredActive.put('CompanyRelationshipType', 'Preferred');

        Integer neutralScore = Custom_DocAI_Water_Parse.scoreSupplierCandidate(neutral);
        Integer preferredScore = Custom_DocAI_Water_Parse.scoreSupplierCandidate(preferredActive);
        System.assert(preferredScore > neutralScore, 'preferred+active candidate should score higher');

        SObject selected = Custom_DocAI_Water_Parse.selectBestSupplierCandidate(
            new List<SObject>{ neutral, preferredActive }
        );
        System.assertEquals('Melbourne Water Preferred', (String) selected.get('Name'));
    }

    @IsTest
    static void testUnmatchedWaterPicklistValuesDoNotPopulateInvalidValues() {
        Map<String, Object> waterDocMap = buildWaterDocMap();
        waterDocMap.put('Water Activity Type', new Map<String, Object>{ 'type' => 'string', 'value' => 'UnknownActivityTypeX' });
        waterDocMap.put('Water Unit', new Map<String, Object>{ 'type' => 'string', 'value' => 'UnknownUnitY' });
        waterDocMap.put('Activity Source Type', new Map<String, Object>{ 'type' => 'string', 'value' => 'UnknownSourceZ' });

        List<Object> wrappedListPayload = new List<Object>{
            new Map<String, Object>{ 'data' => JSON.serialize(waterDocMap) }
        };

        Custom_DocAI_Water_Parse.Requests req = new Custom_DocAI_Water_Parse.Requests();
        req.inputJsonString = JSON.serialize(wrappedListPayload);

        List<Custom_DocAI_Water_Parse.Results> results = Custom_DocAI_Water_Parse.execute(
            new List<Custom_DocAI_Water_Parse.Requests>{ req }
        );

        System.assertEquals(1, results.size());
        if (results[0].parentRecord != null) {
            System.assertEquals(null, results[0].parentRecord.get('ActivitySourceType'));
            System.assertEquals(null, results[0].parentRecord.get('ActivityType'));
            System.assertEquals(null, results[0].parentRecord.get('QuantityUnit'));
        }
    }

    @IsTest
    static void testParsesMultipleWaterLineItemsFromWrappedArray() {
        Map<String, Object> line1 = new Map<String, Object>{
            'Water Record Start Date' => new Map<String, Object>{ 'value' => 'May 01, 2026' },
            'Water Record End Date' => new Map<String, Object>{ 'value' => 'May 31, 2026' },
            'Water Quantity' => new Map<String, Object>{ 'value' => 100 },
            'Water Unit' => new Map<String, Object>{ 'value' => 'Kilolitres' },
            'Water Activity Type' => new Map<String, Object>{ 'value' => 'Withdrawal' }
        };
        Map<String, Object> line2 = new Map<String, Object>{
            'StartDate' => new Map<String, Object>{ 'value' => 'Jun 01, 2026' },
            'EndDate' => new Map<String, Object>{ 'value' => 'Jun 30, 2026' },
            'Water Quantity' => new Map<String, Object>{ 'value' => 220 },
            'Water Unit' => new Map<String, Object>{ 'value' => 'Kilolitres' },
            'Water Activity Type' => new Map<String, Object>{ 'value' => 'Consumption' }
        };
        Map<String, Object> rootDocMap = new Map<String, Object>{
            'Line Items' => new Map<String, Object>{
                'type' => 'array',
                'value' => new List<Object>{
                    new Map<String, Object>{ 'type' => 'object', 'value' => line1 },
                    new Map<String, Object>{ 'type' => 'object', 'value' => line2 }
                }
            }
        };

        List<SObject> records = Custom_DocAI_Water_Parse.parseWaterRecords(
            JSON.serialize(new List<Object>{ new Map<String, Object>{ 'data' => JSON.serialize(rootDocMap) } })
        );

        System.assertEquals(2, records.size());
        System.assertEquals(Date.newInstance(2026, 5, 31), (Date) records[0].get('EndDate'));
        System.assertEquals(Date.newInstance(2026, 6, 30), (Date) records[1].get('EndDate'));
    }

    @IsTest
    static void testLineItemsInheritRootLevelSharedFields() {
        Map<String, Object> line1 = new Map<String, Object>{
            'Water Record Start Date' => new Map<String, Object>{ 'value' => 'May 01, 2026' },
            'Water Record End Date' => new Map<String, Object>{ 'value' => 'May 31, 2026' },
            'Water Quantity' => new Map<String, Object>{ 'value' => 100 }
        };
        Map<String, Object> line2 = new Map<String, Object>{
            'Water Record Start Date' => new Map<String, Object>{ 'value' => 'Jun 01, 2026' },
            'Water Record End Date' => new Map<String, Object>{ 'value' => 'Jun 30, 2026' },
            'Water Quantity' => new Map<String, Object>{ 'value' => 220 }
        };
        Map<String, Object> rootDocMap = new Map<String, Object>{
            'Water Unit' => new Map<String, Object>{ 'value' => 'Kilolitres' },
            'Activity Source Type' => new Map<String, Object>{ 'value' => 'Ground Water - Renewable' },
            'Line Items' => new Map<String, Object>{
                'type' => 'array',
                'value' => new List<Object>{
                    new Map<String, Object>{ 'type' => 'object', 'value' => line1 },
                    new Map<String, Object>{ 'type' => 'object', 'value' => line2 }
                }
            }
        };

        List<SObject> records = Custom_DocAI_Water_Parse.parseWaterRecords(
            JSON.serialize(new List<Object>{ new Map<String, Object>{ 'data' => JSON.serialize(rootDocMap) } })
        );

        System.assertEquals(2, records.size());
        System.assertEquals('Kilolitres', (String) records[0].get('QuantityUnit'));
        System.assertEquals('Kilolitres', (String) records[1].get('QuantityUnit'));
        System.assertEquals('Ground Water - Renewable', (String) records[0].get('ActivitySourceType'));
        System.assertEquals('Ground Water - Renewable', (String) records[1].get('ActivitySourceType'));
    }

    @IsTest
    static void testActivityTypeFallbackKeyParsesRequiredField() {
        Map<String, Object> rootDocMap = new Map<String, Object>{
            'Activity Type' => new Map<String, Object>{ 'value' => 'Consumption' },
            'Water Record Start Date' => new Map<String, Object>{ 'value' => 'May 01, 2026' },
            'Water Record End Date' => new Map<String, Object>{ 'value' => 'May 31, 2026' },
            'Water Quantity' => new Map<String, Object>{ 'value' => 100 },
            'Water Unit' => new Map<String, Object>{ 'value' => 'Kilolitres' }
        };

        List<SObject> records = Custom_DocAI_Water_Parse.parseWaterRecords(
            JSON.serialize(new List<Object>{ new Map<String, Object>{ 'data' => JSON.serialize(rootDocMap) } })
        );

        System.assertEquals(1, records.size());
        System.assertEquals('Consumption', (String) records[0].get('ActivityType'));
    }

    @IsTest
    static void testActivityTypeInferenceFromFreeformText() {
        Map<String, Object> docMap = new Map<String, Object>{
            'Activity' => new Map<String, Object>{ 'value' => 'water discharge from process' }
        };
        String inferred = Custom_DocAI_Water_Parse.inferActivityTypeFromText(docMap);
        System.assertEquals('Discharge', inferred);

        Map<String, Object> blankMap = new Map<String, Object>();
        List<SObject> records = Custom_DocAI_Water_Parse.parseWaterRecords(
            JSON.serialize(new List<Object>{ new Map<String, Object>{ 'data' => JSON.serialize(blankMap) } })
        );
        System.assertEquals(1, records.size());
        System.assertEquals('Consumption', (String) records[0].get('ActivityType'));
    }

    private static Map<String, Object> buildWaterDocMap() {
        return new Map<String, Object>{
            'Activity Source Type' => new Map<String, Object>{ 'type' => 'string', 'value' => 'Ground Water - Renewable' },
            'Water Quantity' => new Map<String, Object>{ 'type' => 'number', 'value' => 3100 },
            'Water Record Start Date' => new Map<String, Object>{ 'type' => 'string', 'value' => 'May 01, 2026' },
            'Water Supplier' => new Map<String, Object>{ 'type' => 'string', 'value' => 'MELBOURNE WATER' },
            'Water Activity Type' => new Map<String, Object>{ 'type' => 'string', 'value' => 'Withdrawal' },
            'Treatment Type' => new Map<String, Object>{ 'type' => 'string', 'value' => 'null' },
            'Water Record End Date' => new Map<String, Object>{ 'type' => 'string', 'value' => 'May 31, 2026' },
            'Water Unit' => new Map<String, Object>{ 'type' => 'string', 'value' => 'Kilolitres' }
        };
    }
}
