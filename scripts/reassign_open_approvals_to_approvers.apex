List<User> approvers = [
    SELECT Id, Name
    FROM User
    WHERE IsActive = true
      AND Profile.Name = 'NZC Data Approvers'
    ORDER BY Name
];

if (approvers.isEmpty()) {
    System.debug('No active users found for profile "NZC Data Approvers".');
    return;
}

List<ProcessInstanceWorkitem> workItems = [
    SELECT Id, ActorId
    FROM ProcessInstanceWorkitem
    WHERE ProcessInstance.Status IN ('Started', 'Pending')
    ORDER BY CreatedDate DESC
    LIMIT 70
];

if (workItems.isEmpty()) {
    System.debug('No open approval work items available for reassignment.');
    return;
}

Integer idx = 0;
for (ProcessInstanceWorkitem wi : workItems) {
    wi.ActorId = approvers[Math.mod(idx, approvers.size())].Id;
    idx++;
}

update workItems;
System.debug('Reassigned approval work items: ' + workItems.size());
