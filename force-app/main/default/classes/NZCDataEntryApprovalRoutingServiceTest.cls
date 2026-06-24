@IsTest
private class NZCDataEntryApprovalRoutingServiceTest {
    @IsTest
    static void identifiesApprovalCandidatesByNamePrefix() {
        StnryAssetEnrgyUse eligible = new StnryAssetEnrgyUse(Name = 'NZC Approval - Facility A');
        StnryAssetEnrgyUse ineligible = new StnryAssetEnrgyUse(Name = 'Regular Data Entry');

        System.assertEquals(true, NZCDataEntryApprovalRoutingService.isApprovalCandidate(eligible));
        System.assertEquals(false, NZCDataEntryApprovalRoutingService.isApprovalCandidate(ineligible));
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
    static void returnsOnlyNewCandidatesOnUpdateCrossing() {
        Id sourceId = ensureSource();
        StnryAssetEnrgyUse seeded = new StnryAssetEnrgyUse(
            Name = 'Regular Entry',
            StnryAssetEnvrSrcId = sourceId
        );
        insert seeded;

        StnryAssetEnrgyUse oldRec = [
            SELECT Id, Name, StnryAssetEnvrSrcId
            FROM StnryAssetEnrgyUse
            WHERE Id = :seeded.Id
            LIMIT 1
        ];

        StnryAssetEnrgyUse newRec = new StnryAssetEnrgyUse(
            Id = seeded.Id,
            Name = 'NZC Approval - Converted',
            StnryAssetEnvrSrcId = sourceId
        );

        List<Id> eligible = NZCDataEntryApprovalRoutingService.getEligibleRecordIds(
            new List<StnryAssetEnrgyUse>{ newRec },
            new Map<Id, StnryAssetEnrgyUse>{ oldRec.Id => oldRec }
        );

        System.assertEquals(1, eligible.size());
        System.assertEquals(oldRec.Id, eligible[0]);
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
            Email = aliasSeed + '@example.test',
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
