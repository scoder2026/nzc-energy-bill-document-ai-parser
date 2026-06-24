public with sharing class NZCDataEntryApprovalRoutingService {
    private static final String APPROVAL_PROCESS_DEVELOPER_NAME = 'NZC_Sustainability_Approvals';
    private static final String APPROVER_PROFILE_NAME = 'NZC Data Approvers';
    private static final String SUPERUSER_PROFILE_NAME = 'System Administrator';
    private static final String APPROVER_QUEUE_DEVELOPER_NAME = 'NZC_Data_Entry_Approvers';
    private static final String EMAIL_SUBJECT = 'NZC Data Entry Approval Request';
    private static final Decimal APPROVAL_EMAIL_THRESHOLD = 400000;
    private static Boolean isRunning = false;
    private static Boolean isSyncingStatus = false;
    @TestVisible private static Boolean bypassApprovalStatusEditPermission = false;

    public static void handleAfter(List<StnryAssetEnrgyUse> newRecords, Map<Id, StnryAssetEnrgyUse> oldMap) {
        if (isRunning || isSyncingStatus) {
            return;
        }
        syncApprovalStatusFromProcess(newRecords);

        List<Id> eligibleRecordIds = getEligibleRecordIds(newRecords, oldMap);
        if (eligibleRecordIds.isEmpty()) {
            return;
        }

        submitRecordsForApproval(eligibleRecordIds, 'Submitted by automated NZC data-entry approval routing.');
    }

    public static void submitRecordsForApproval(List<Id> recordIds, String comments) {
        if (isRunning) {
            return;
        }
        if (recordIds == null || recordIds.isEmpty()) {
            return;
        }
        isRunning = true;
        try {

        List<Id> candidates = new List<Id>();
        for (Id recordId : recordIds) {
            if (recordId != null) {
                candidates.add(recordId);
            }
        }
        if (candidates.isEmpty()) {
            return;
        }

        Map<Id, StnryAssetEnrgyUse> recordsById = new Map<Id, StnryAssetEnrgyUse>([
            SELECT Id, FuelConsumption, FuelConsumptionInKwh
            FROM StnryAssetEnrgyUse
            WHERE Id IN :candidates
        ]);

        Map<Id, Integer> openWorkloadByApprover = getOpenWorkloadByApprover();
        List<User> approvers = getActiveApprovers();
        if (approvers.isEmpty()) {
            return;
        }

        List<StnryAssetEnrgyUse> statusUpdates = new List<StnryAssetEnrgyUse>();
        for (Id recordId : candidates) {
            Id nextApproverId = chooseNextApprover(approvers, openWorkloadByApprover);
            if (nextApproverId == null) {
                continue;
            }

            Approval.ProcessSubmitRequest req = new Approval.ProcessSubmitRequest();
            req.setObjectId(recordId);
            req.setProcessDefinitionNameOrId(APPROVAL_PROCESS_DEVELOPER_NAME);
            req.setComments(String.isBlank(comments) ? 'Submitted for NZC sustainability data approval.' : comments);
            req.setNextApproverIds(new Id[] { nextApproverId });

            try {
                Approval.ProcessResult result = Approval.process(req);
                if (result != null && result.isSuccess()) {
                    openWorkloadByApprover.put(
                        nextApproverId,
                        (openWorkloadByApprover.containsKey(nextApproverId) ? openWorkloadByApprover.get(nextApproverId) : 0) + 1
                    );
                    statusUpdates.add(new StnryAssetEnrgyUse(
                        Id = recordId,
                        Approval_Status__c = 'Pending'
                    ));
                    if (shouldSendApprovalEmail(recordsById.get(recordId))) {
                        sendApprovalEmail(recordId, nextApproverId);
                    }
                }
            } catch (Exception ex) {
                // Non-blocking by design so data entry still succeeds if approval submit fails.
            }
        }
        if (!statusUpdates.isEmpty()) {
            Database.update(statusUpdates, false);
        }
        } finally {
            isRunning = false;
        }
    }

    public static void validateApprovalStatusEditPermission(
        List<StnryAssetEnrgyUse> newRecords,
        Map<Id, StnryAssetEnrgyUse> oldMap
    ) {
        if (bypassApprovalStatusEditPermission || isSyncingStatus) {
            return;
        }
        if (newRecords == null || oldMap == null || oldMap.isEmpty()) {
            return;
        }
        if (isPrivilegedApprovalStatusEditor()) {
            return;
        }

        for (StnryAssetEnrgyUse rec : newRecords) {
            if (rec == null || rec.Id == null || !oldMap.containsKey(rec.Id)) {
                continue;
            }
            StnryAssetEnrgyUse oldRec = oldMap.get(rec.Id);
            if (rec.Approval_Status__c != oldRec.Approval_Status__c) {
                rec.Approval_Status__c.addError(
                    'Only NZC Data Approvers or System Administrators can edit Approval Status.'
                );
            }
        }
    }

    public static void syncApproverQueueMembers() {
        Group queueGroup;
        List<Group> groups = [
            SELECT Id
            FROM Group
            WHERE DeveloperName = :APPROVER_QUEUE_DEVELOPER_NAME
            LIMIT 1
        ];
        if (groups.isEmpty()) {
            return;
        }
        queueGroup = groups[0];

        Set<Id> approverUserIds = new Set<Id>();
        for (User u : getActiveApprovers()) {
            approverUserIds.add(u.Id);
        }
        if (approverUserIds.isEmpty()) {
            return;
        }

        Map<Id, GroupMember> existingByUserId = new Map<Id, GroupMember>();
        for (GroupMember gm : [
            SELECT Id, UserOrGroupId
            FROM GroupMember
            WHERE GroupId = :queueGroup.Id
        ]) {
            existingByUserId.put(gm.UserOrGroupId, gm);
        }

        List<GroupMember> toInsert = new List<GroupMember>();
        for (Id userId : approverUserIds) {
            if (!existingByUserId.containsKey(userId)) {
                toInsert.add(new GroupMember(GroupId = queueGroup.Id, UserOrGroupId = userId));
            }
        }
        if (!toInsert.isEmpty()) {
            insert toInsert;
        }
    }

    @TestVisible
    private static List<Id> getEligibleRecordIds(List<StnryAssetEnrgyUse> newRecords, Map<Id, StnryAssetEnrgyUse> oldMap) {
        if (newRecords == null || newRecords.isEmpty()) {
            return new List<Id>();
        }

        Set<Id> candidateIds = new Set<Id>();
        for (StnryAssetEnrgyUse rec : newRecords) {
            if (rec == null || rec.Id == null) {
                continue;
            }
            if (!isApprovalCandidate(rec)) {
                continue;
            }
            candidateIds.add(rec.Id);
        }

        if (candidateIds.isEmpty()) {
            return new List<Id>();
        }

        Set<Id> alreadySubmittedIds = new Set<Id>();
        for (ProcessInstance pi : [
            SELECT Id, TargetObjectId
            FROM ProcessInstance
            WHERE TargetObjectId IN :candidateIds
              AND Status IN ('Pending', 'Started', 'Approved', 'Rejected', 'Removed')
        ]) {
            alreadySubmittedIds.add(pi.TargetObjectId);
        }

        List<Id> eligible = new List<Id>();
        for (Id candidateId : candidateIds) {
            if (!alreadySubmittedIds.contains(candidateId)) {
                eligible.add(candidateId);
            }
        }
        return eligible;
    }

    @TestVisible
    private static Boolean isApprovalCandidate(StnryAssetEnrgyUse rec) {
        return rec != null;
    }

    @TestVisible
    private static Boolean shouldSendApprovalEmail(StnryAssetEnrgyUse rec) {
        if (rec == null) {
            return false;
        }
        return (rec.FuelConsumption != null && rec.FuelConsumption > APPROVAL_EMAIL_THRESHOLD)
            || (rec.FuelConsumptionInKwh != null && rec.FuelConsumptionInKwh > APPROVAL_EMAIL_THRESHOLD);
    }

    private static Boolean isPrivilegedApprovalStatusEditor() {
        User runningUser = [
            SELECT Id, Profile.Name
            FROM User
            WHERE Id = :UserInfo.getUserId()
            LIMIT 1
        ];
        return runningUser.Profile != null
            && (runningUser.Profile.Name == APPROVER_PROFILE_NAME
                || runningUser.Profile.Name == SUPERUSER_PROFILE_NAME);
    }

    private static void syncApprovalStatusFromProcess(List<StnryAssetEnrgyUse> newRecords) {
        if (newRecords == null || newRecords.isEmpty()) {
            return;
        }

        Set<Id> recordIds = new Set<Id>();
        Map<Id, String> currentById = new Map<Id, String>();
        for (StnryAssetEnrgyUse rec : newRecords) {
            if (rec != null && rec.Id != null) {
                recordIds.add(rec.Id);
                currentById.put(rec.Id, rec.Approval_Status__c);
            }
        }
        if (recordIds.isEmpty()) {
            return;
        }

        Map<Id, String> latestProcessStatusByRecordId = new Map<Id, String>();
        for (ProcessInstance pi : [
            SELECT TargetObjectId, Status
            FROM ProcessInstance
            WHERE TargetObjectId IN :recordIds
              AND Status IN ('Pending', 'Started', 'Approved', 'Rejected', 'Removed')
            ORDER BY CreatedDate DESC
        ]) {
            if (!latestProcessStatusByRecordId.containsKey(pi.TargetObjectId)) {
                latestProcessStatusByRecordId.put(pi.TargetObjectId, pi.Status);
            }
        }

        List<StnryAssetEnrgyUse> updates = new List<StnryAssetEnrgyUse>();
        for (Id recordId : latestProcessStatusByRecordId.keySet()) {
            String mappedStatus = mapProcessStatusToApprovalStatus(latestProcessStatusByRecordId.get(recordId));
            if (String.isBlank(mappedStatus)) {
                continue;
            }
            if (mappedStatus != currentById.get(recordId)) {
                updates.add(new StnryAssetEnrgyUse(
                    Id = recordId,
                    Approval_Status__c = mappedStatus
                ));
            }
        }

        if (!updates.isEmpty()) {
            isSyncingStatus = true;
            try {
                Database.update(updates, false);
            } finally {
                isSyncingStatus = false;
            }
        }
    }

    @TestVisible
    private static String mapProcessStatusToApprovalStatus(String processStatus) {
        if (processStatus == 'Pending' || processStatus == 'Started') {
            return 'Pending';
        }
        if (processStatus == 'Approved') {
            return 'Approved';
        }
        if (processStatus == 'Rejected') {
            return 'Rejected';
        }
        if (processStatus == 'Removed') {
            return 'Not Submitted';
        }
        return null;
    }

    @TestVisible
    private static Id chooseNextApprover(List<User> approvers, Map<Id, Integer> openWorkloadByApprover) {
        Id selectedUserId;
        Integer selectedCount;
        for (User approver : approvers) {
            Integer count = openWorkloadByApprover.containsKey(approver.Id) ? openWorkloadByApprover.get(approver.Id) : 0;
            if (selectedUserId == null || count < selectedCount) {
                selectedUserId = approver.Id;
                selectedCount = count;
            }
        }
        return selectedUserId;
    }

    private static Map<Id, Integer> getOpenWorkloadByApprover() {
        Map<Id, Integer> counts = new Map<Id, Integer>();
        for (AggregateResult row : [
            SELECT ActorId actorId, COUNT(Id) qty
            FROM ProcessInstanceWorkitem
            WHERE ProcessInstance.Status IN ('Pending', 'Started')
            GROUP BY ActorId
        ]) {
            Id actorId = (Id) row.get('actorId');
            Integer qty = (Integer) row.get('qty');
            if (actorId != null) {
                counts.put(actorId, qty);
            }
        }
        return counts;
    }

    private static List<User> getActiveApprovers() {
        List<User> profileApprovers = [
            SELECT Id, Name, Email
            FROM User
            WHERE IsActive = true
              AND Profile.Name = :APPROVER_PROFILE_NAME
            ORDER BY Name
            LIMIT 200
        ];
        if (!profileApprovers.isEmpty()) {
            return profileApprovers;
        }

        return [
            SELECT Id, Name, Email
            FROM User
            WHERE IsActive = true
            ORDER BY Name
            LIMIT 200
        ];
    }

    private static void sendApprovalEmail(Id recordId, Id approverId) {
        List<User> recipients = [
            SELECT Id, Email
            FROM User
            WHERE Id = :approverId
            LIMIT 1
        ];
        if (recipients.isEmpty() || String.isBlank(recipients[0].Email)) {
            return;
        }

        Messaging.SingleEmailMessage mail = new Messaging.SingleEmailMessage();
        mail.setToAddresses(new List<String>{ recipients[0].Email });
        mail.setSubject(EMAIL_SUBJECT);
        mail.setPlainTextBody(
            'A Stationary Asset Energy Use entry needs your approval.\n\nRecord Id: ' + String.valueOf(recordId) +
            '\nPlease review it from your Salesforce Items to Approve list.'
        );
        Messaging.sendEmail(new List<Messaging.SingleEmailMessage>{ mail });
    }
}
