# NZC Energy Use Approval Runbook

## Audience
- Data entry users
- NZC reviewers/approvers
- Admins supporting approval operations

## Purpose
This runbook explains what was implemented for Stationary Asset Energy Use approvals, how it behaves, and what users should expect day-to-day.

## What Is Implemented

### Approval routing
- Every `StnryAssetEnrgyUse` record is routed into the `NZC_Sustainability_Approvals` process.
- Approvals are assigned across approvers with balanced distribution (lowest open workload first).
- Approver pool is based on users in the `NZC Data Approvers` profile.

### Approval notifications
- Approvers receive approval email notifications only when quantity is above threshold:
  - `FuelConsumption > 400000` OR
  - `FuelConsumptionInKwh > 400000`
- Standard approval work items still appear in Salesforce **Items to Approve**.

### Approval status tracking
- New field on energy-use records: `Approval_Status__c`
- Values:
  - `Not Submitted`
  - `Pending`
  - `Approved`
  - `Rejected`
- Status sync behavior:
  - Active approval (`Started`/`Pending`) -> `Pending`
  - Final approved -> `Approved`
  - Final rejected -> `Rejected`
  - Removed -> `Not Submitted`

### Status edit permissions
- Field is visible to all users.
- Manual edits allowed only for:
  - `NZC Data Approvers`
  - `System Administrator`
- Other users are blocked from manually changing `Approval_Status__c`.

### Reviewer-focused UX updates
- On Net Zero home page for `NZC Reviewer`, these components are hidden:
  - `NZC Collect Energy Use Data`
  - CSV Template download component
  - Climate Action dashboard
- On energy-use record page:
  - Tab names improved for clarity (`Record Details`, `Approval & Evidence`)
  - Reviewers are focused on evidence and approval actions.

## What Users Should Expect

### Data entry users
- New/updated energy use records are automatically submitted for approval.
- They can track progress in list views using `Approval_Status__c`.
- They might not receive/trigger approval emails unless threshold criteria are met.

### Approvers
- Assigned items appear in **Items to Approve**.
- Selecting an item opens the target record.
- In **Approval & Evidence**, approvers can:
  - Review approval history and action controls
  - Access attached utility bill files for compare-and-verify
  - Approve or reject using standard approval actions

### Admins
- Can monitor overall approval progression in list views with `Approval_Status__c`.
- Can manually correct status only if needed (admins/approvers only).

## Daily Operating Flow
1. Data record is created/updated.
2. System submits record to approval process.
3. System assigns approver by balanced workload.
4. Status changes to `Pending`.
5. Approver reviews record and bill evidence.
6. Approver chooses Approve or Reject.
7. Status sync updates to `Approved` or `Rejected`.

## Troubleshooting

### "I cannot edit Approval Status"
- Expected for non-approver/non-admin users.
- Use standard Approve/Reject actions rather than direct field edits.

### "I do not see my approval in email"
- Email is threshold-based (> 400000 quantity).
- Check **Items to Approve**; assignment may still be present there.

### "Status seems stale"
- Refresh the record and list view.
- Confirm latest `ProcessInstance` status in approval history.

### "I cannot find utility bill files"
- Open the record from Items to Approve.
- Go to **Approval & Evidence** tab and review attached files list.

## Quick Reference
- Object: `StnryAssetEnrgyUse`
- Process: `NZC_Sustainability_Approvals`
- Status field: `Approval_Status__c`
- Primary queue/profile model: `NZC Data Approvers`
