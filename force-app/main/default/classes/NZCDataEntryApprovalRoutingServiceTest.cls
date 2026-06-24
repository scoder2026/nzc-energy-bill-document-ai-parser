@IsTest
private class NZCDataEntryApprovalRoutingServiceTest {
    @IsTest
    static void treatsAllRecordsAsApprovalCandidates() {
        StnryAssetEnrgyUse rec = new StnryAssetEnrgyUse(Name = 'Regular Data Entry');
        System.assertEquals(true, NZCDataEntryApprovalRoutingService.isApprovalCandidate(rec));
    }

    @IsTest
    static void choosesApproverWithLowestOpenWorkload() {
        User u1 = createUser('approver1');
        User u2 = createUser('approver2');
        User u3 = createUser('approver3');

        List<User> approvers = new List<User>{ u1, u2, u3 };
        Map<Id, Integer> workloadByApprover = new Map<Id, Integer>{
            u1.Id => 2,
            u2.Id => 0,
            u3.Id => 5
        };

        Id selected = NZCDataEntryApprovalRoutingService.chooseNextApprover(approvers, workloadByApprover);
        System.assertEquals(u2.Id, selected, 'Expected approver with least open workload.');
    }

    @IsTest
    static void returnsCandidatesForStandardUpdatePath() {
        String keyPrefix = StnryAssetEnrgyUse.SObjectType.getDescribe().getKeyPrefix();
        Id syntheticId = (Id) (keyPrefix + '000000000000AAA');
        StnryAssetEnrgyUse oldRec = new StnryAssetEnrgyUse(
            Id = syntheticId,
            Name = 'Regular Entry'
        );

        StnryAssetEnrgyUse newRec = new StnryAssetEnrgyUse(
            Id = syntheticId,
            Name = 'Regular Entry Updated'
        );

        List<Id> eligible = NZCDataEntryApprovalRoutingService.getEligibleRecordIds(
            new List<StnryAssetEnrgyUse>{ newRec },
            new Map<Id, StnryAssetEnrgyUse>{ oldRec.Id => oldRec }
        );

        System.assertEquals(1, eligible.size());
        System.assertEquals(syntheticId, eligible[0]);
    }

    @IsTest
    static void sendsApprovalEmailOnlyAboveThreshold() {
        StnryAssetEnrgyUse low = new StnryAssetEnrgyUse(FuelConsumption = 50000);
        StnryAssetEnrgyUse high = new StnryAssetEnrgyUse(FuelConsumption = 500001);

        System.assertEquals(false, NZCDataEntryApprovalRoutingService.shouldSendApprovalEmail(low));
        System.assertEquals(true, NZCDataEntryApprovalRoutingService.shouldSendApprovalEmail(high));
    }

    @IsTest
    static void mapsProcessStatusToApprovalStatus() {
        System.assertEquals('Pending', NZCDataEntryApprovalRoutingService.mapProcessStatusToApprovalStatus('Pending'));
        System.assertEquals('Pending', NZCDataEntryApprovalRoutingService.mapProcessStatusToApprovalStatus('Started'));
        System.assertEquals('Approved', NZCDataEntryApprovalRoutingService.mapProcessStatusToApprovalStatus('Approved'));
        System.assertEquals('Rejected', NZCDataEntryApprovalRoutingService.mapProcessStatusToApprovalStatus('Rejected'));
        System.assertEquals('Not Submitted', NZCDataEntryApprovalRoutingService.mapProcessStatusToApprovalStatus('Removed'));
        System.assertEquals(null, NZCDataEntryApprovalRoutingService.mapProcessStatusToApprovalStatus('NoOp'));
    }

    @IsTest
    static void blocksManualStatusEditForNonPrivilegedUsers() {
        User standardUser = createUser('stdnzc1');
        String keyPrefix = StnryAssetEnrgyUse.SObjectType.getDescribe().getKeyPrefix();
        Id syntheticId = (Id) (keyPrefix + '000000000000AAB');

        Test.startTest();
        System.runAs(standardUser) {
            StnryAssetEnrgyUse oldRec = new StnryAssetEnrgyUse(
                Id = syntheticId,
                Approval_Status__c = 'Pending'
            );
            StnryAssetEnrgyUse newRec = new StnryAssetEnrgyUse(
                Id = syntheticId,
                Approval_Status__c = 'Approved'
            );
            NZCDataEntryApprovalRoutingService.validateApprovalStatusEditPermission(
                new List<StnryAssetEnrgyUse>{ newRec },
                new Map<Id, StnryAssetEnrgyUse>{ syntheticId => oldRec }
            );
            System.assertEquals(1, newRec.getErrors().size(), 'Expected manual edit restriction error.');
            System.assert(
                newRec.getErrors()[0].getMessage().contains('Only NZC Data Approvers or System Administrators'),
                'Expected permission error message.'
            );
        }
        Test.stopTest();
    }

    private static Id ensureSource() {
        List<StnryAssetEnvrSrc> existing = [SELECT Id FROM StnryAssetEnvrSrc LIMIT 1];
        if (!existing.isEmpty()) {
            return existing[0].Id;
        }
        StnryAssetEnvrSrc src = new StnryAssetEnvrSrc(Name = 'Test NZC Source Routing');
        insert src;
        return src.Id;
    }

    private static User createUser(String aliasSeed) {
        Profile p = [SELECT Id FROM Profile WHERE Name = 'Standard User' LIMIT 1];
        User u = new User(
            Username = aliasSeed + '.' + System.now().getTime() + '@example.test',
            LastName = 'Approver',
            Alias = aliasSeed.left(8),
            Email = aliasSeed + '@sandisk.com',
            TimeZoneSidKey = 'America/Chicago',
            LocaleSidKey = 'en_US',
            EmailEncodingKey = 'UTF-8',
            LanguageLocaleKey = 'en_US',
            ProfileId = p.Id
        );
        insert u;
        return u;
    }
}
