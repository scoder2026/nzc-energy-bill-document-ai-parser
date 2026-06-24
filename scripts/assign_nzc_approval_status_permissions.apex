Set<Id> targetUserIds = new Set<Id>();
for (User u : [
    SELECT Id
    FROM User
    WHERE IsActive = true
]) {
    targetUserIds.add(u.Id);
}

Map<String, Id> permSetIdByName = new Map<String, Id>();
for (PermissionSet ps : [
    SELECT Id, Name
    FROM PermissionSet
    WHERE Name IN ('NZC_Approval_Status_Read', 'NZC_Approval_Status_Edit')
]) {
    permSetIdByName.put(ps.Name, ps.Id);
}

Id readPermSetId = permSetIdByName.get('NZC_Approval_Status_Read');
Id editPermSetId = permSetIdByName.get('NZC_Approval_Status_Edit');

if (readPermSetId == null || editPermSetId == null) {
    System.debug('Required permission sets not found.');
    return;
}

Set<Id> editUserIds = new Set<Id>();
for (User u : [
    SELECT Id, Profile.Name
    FROM User
    WHERE IsActive = true
      AND (Profile.Name = 'NZC Data Approvers' OR Profile.Name = 'System Administrator')
]) {
    editUserIds.add(u.Id);
}

Set<String> existingAssignments = new Set<String>();
for (PermissionSetAssignment psa : [
    SELECT AssigneeId, PermissionSetId
    FROM PermissionSetAssignment
    WHERE AssigneeId IN :targetUserIds
      AND PermissionSetId IN :new Set<Id>{ readPermSetId, editPermSetId }
]) {
    existingAssignments.add(String.valueOf(psa.AssigneeId) + ':' + String.valueOf(psa.PermissionSetId));
}

List<PermissionSetAssignment> assignmentsToInsert = new List<PermissionSetAssignment>();

for (Id userId : targetUserIds) {
    String key = String.valueOf(userId) + ':' + String.valueOf(readPermSetId);
    if (!existingAssignments.contains(key)) {
        assignmentsToInsert.add(new PermissionSetAssignment(
            AssigneeId = userId,
            PermissionSetId = readPermSetId
        ));
    }
}

for (Id userId : editUserIds) {
    String key = String.valueOf(userId) + ':' + String.valueOf(editPermSetId);
    if (!existingAssignments.contains(key)) {
        assignmentsToInsert.add(new PermissionSetAssignment(
            AssigneeId = userId,
            PermissionSetId = editPermSetId
        ));
    }
}

Integer successCount = 0;
Integer failureCount = 0;
if (!assignmentsToInsert.isEmpty()) {
    Database.SaveResult[] results = Database.insert(assignmentsToInsert, false);
    for (Database.SaveResult sr : results) {
        if (sr.isSuccess()) {
            successCount++;
        } else {
            failureCount++;
        }
    }
}

System.debug('Permission assignments attempted: ' + assignmentsToInsert.size()
    + ', success: ' + successCount
    + ', failed: ' + failureCount);
