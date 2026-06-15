# Custom Document AI File Plan

Generate Salesforce metadata (sObjects, Apex, Flow, Permission Set) for a new Document AI document type, then deploy to a connected org.

---

## Phase 1: Readiness Check

### Step 1.1 — Validate SFDX Project

- Confirm the current working directory contains `sfdx-project.json`.
- If missing: stop and ask the user to run from an SFDX project root.

### Step 1.2 — Validate Connected Org

- Run `sf config get target-org` to check for a default org.
- If none is set: stop and ask the user to connect one (`sf org login web` or `sf config set target-org <alias>`).

### Step 1.3 — Retrieve Reference Metadata

Retrieve reference metadata from the org to understand the existing patterns. Create a manifest file and retrieve in a single command:

**Create `manifest/reference-package.xml`:**

```xml
<?xml version="1.0" encoding="UTF-8"?>
<Package xmlns="http://soap.sforce.com/2006/04/metadata">
    <types>
        <members>SDO_DataCloud_DocAI_Parse_Values</members>
        <members>SDO_DataCloud_DocAI_DocParser</members>
        <members>SDO_DataCloud_DocAI_ID_Document</members>
        <members>SDO_DataCloud_DocAI_ID_Document_Field</members>
        <name>ApexClass</name>
    </types>
    <types>
        <members>SDO_DataCloud_DocAI_Contact_Enrichment_with_ID</members>
        <name>Flow</name>
    </types>
    <version>65.0</version>
</Package>
```

**Retrieve:**

```bash
sf project retrieve start --manifest manifest/reference-package.xml --target-org <default-org>
```

> **Note:** Do NOT use `-d` / `--source-dir` together with `--manifest` — they are mutually exclusive flags. Run from the SFDX project root directory instead.

> **If any of the reference metadata cannot be found on the org** (e.g., the retrieve fails or returns missing components): stop and ask the user to install the latest Document AI brix through Demo Store before continuing.

---

## Phase 2: Generate Salesforce Metadata

### Step 2.1 — Collect Document Type

Ask the user:

> What is the document type?

Store the answer as `{DocumentType}`. This value drives all API names via the prefix pattern:

```
Custom_DocAI_{DocumentType}
```

**Constraint:** All Salesforce API names must be ≤ 40 characters (platform limit). Validate this for every generated name; if any exceeds 40 chars, abbreviate the key name portion and note the abbreviation.

### Step 2.2 — Collect Doc Config Name

Ask the user:

> What is the Document AI Configuration name? (paste the API name of the DocumentAiConfig)

Store the answer as `{DocConfigName}`. This value is passed as the input parameter to the flow's Document AI action call.

### Step 2.3 — Collect JSON Data

Ask the user:

> Provide the JSON data from the Document AI API result.

Store the full JSON. The relevant payload is the `data` field at the root of this JSON.

### Step 2.4 — Generate Custom Objects

Generate Custom Object metadata for persisting the extracted data:

| Level        | API Name Pattern                            | Description                                  |
| ------------ | ------------------------------------------- | -------------------------------------------- |
| Root object  | `Custom_DocAI_{DocumentType}__c`            | Top-level document object                    |
| Child object | `Custom_DocAI_{Abbrev}_{CollectionName}__c` | For array/collection data (e.g., line items) |

#### Root Object Fields

Map each leaf node in the JSON to a field on the root custom object:

- String values → `Text(255)`
- Date values → `Date`
- Number/currency values → `Number(18,4)`

#### Child Object Fields

- Include a **Master-Detail** relationship to the parent object
- Map each field in the array item's value object to a custom field

#### Important Constraints

- Child objects using Master-Detail must set `<sharingModel>ControlledByParent</sharingModel>`
- Use `AutoNumber` for the Name field on objects that don't have a natural name

### Step 2.5 — Generate Apex Invocable Class

Create a single Apex class that parses JSON directly into SObjects (no intermediate wrapper classes needed).

**API name pattern:** `Custom_DocAI_{Abbrev}_Parse.cls` (≤ 40 characters)

**Architecture:**

The class uses `JSON.deserializeUntyped()` to traverse the Document AI JSON and populate SObject fields directly. It outputs:

- A single parent SObject record (e.g., `Custom_DocAI_PurchaseOrder__c`)
- A `List<SObject>` of child records (e.g., `List<Custom_DocAI_PO_Products__c>`)

**Template:**

```apex
public class Custom_DocAI_{Abbrev}_Parse {

    @InvocableMethod(label='Parse Document AI {DocumentType} Values')
    public static List<Results> execute(List<Requests> requestList) {
        List<Results> results = new List<Results>();
        for (Requests request : requestList) {
            Results result = new Results();
            List<Object> extractedDataArray = (List<Object>) JSON.deserializeUntyped(request.inputJsonString);
            Map<String, Object> firstItem = (Map<String, Object>) extractedDataArray[0];
            String htmlEncodedJson = (String) firstItem.get('data');
            String jsonString = htmlEncodedJson.unescapeHtml4();
            Map<String, Object> docMap = (Map<String, Object>) JSON.deserializeUntyped(jsonString);

            result.parentRecord = buildParentRecord(docMap);
            result.childRecords = buildChildRecords(docMap);
            results.add(result);
        }
        return results;
    }

    // Helper methods: getStringValue, getDateValue, getNumberValue
    // Use SDO_DataCloud_DocAI_DocParser.parseDate() and .parseNumber() for type conversion

    public class Requests {
        @InvocableVariable(label='JSON String' required=true)
        public String inputJsonString;
    }

    public class Results {
        @InvocableVariable(label='Parent Record')
        public {ParentSObject} parentRecord;

        @InvocableVariable(label='Child Records')
        public List<{ChildSObject}> childRecords;
    }
}
```

**Key implementation details:**

1. Use `JSON.deserializeUntyped()` — NOT `JSON.deserialize()` with wrapper types
2. Call `SDO_DataCloud_DocAI_DocParser.parseDate()` and `.parseNumber()` directly (both are `public static`) for type conversion
3. For the helper methods, do NOT use `map` as a parameter name — it is a reserved word in Apex. Use `fieldMap` or `docMap` instead.
4. Leave Master-Detail relationship fields null on child records — they are assigned in the Flow after parent record creation
5. Handle the nested array structure explicitly: `products.value[].value.{fieldName}.value`

### Step 2.6 — Generate Flow

Create a new Screen Flow (standalone, no record input required).

**Naming:**

- **API Name:** `Custom_DocAI_{DocumentType}` (must be ≤ 40 characters, no `__c` suffix — Flows are not custom objects)
- **Label:** `[Document AI] Custom {DocumentType}`

**Requirements:**

1. **File Upload Screen** — First screen uses `forceContent:fileUpload` component for direct file upload. Do NOT use `acceptedFormats` input (it's not a valid attribute). Set `multiple` to `false` and `isRequired` to `true`. Use `storeOutputAutomatically` to capture outputs.

2. **Get Content Version** — After the upload screen, add a `recordLookups` element that queries `ContentVersion` where `Id IN {!FileUpload.contentVersionIds}` with `getFirstRecordOnly=true`. This retrieves the `ContentDocumentId` needed for Document AI.

    > **Critical:** You cannot reference `FileUpload.documentIds` or `FileUpload.contentVersionIds` directly in assignments, loops, or other elements outside of `recordLookups` filters. The only valid usage pattern is a Get Records element with an `In` filter.

3. **Preview File Screen** — Display the uploaded file using `mulesoft_idp:configEditorPreviewPlayer` with `fileId` set to `{!Get_Content_Version.ContentDocumentId}`.

4. **Document AI Action** — Call `SDO_DataCloud_DocAI_API_Extract_Data` with `contentDocumentId` set to `{!Get_Content_Version.ContentDocumentId}` and `docAIConfigIdOrName` set to `{DocConfigName}`.

5. **Check Result Decision** — Branch on `isSuccess`. On error, show error screen. On success, continue to parse.

6. **Parse Action** — Call the Apex class from Step 2.5, passing the `extractedDataJson` output.

7. **Assign Collection Variable** — Copy the invocable's child records output (e.g., `Parse_Action.productRecords`) into a local SObject collection variable. This is required because Flow datatables and Create Records elements need a local collection variable — they cannot directly reference an invocable output collection.

    > **Critical:** Do NOT assign a variable to itself (e.g., `productRecords = productRecords`). You must reference the invocable action's output explicitly (e.g., `Parse_values_extracted_from_Document_AI.productRecords`).

8. **Preview Screen (Editable)** — Display the parsed results using:
    - Sections (`RegionContainer` with `SectionWithHeader`) to group related fields. **Each section MUST include `<fieldText>` with a section title** — omitting it causes a deployment error.
    - Do NOT add `visibilityRule` to sections — standalone screen flows have no `$Flow.CurrentRecord`.
    - Input elements bound to the parent SObject fields (e.g., `parseAction.purchaseOrder.CustomerName__c`)
    - Data tables (`flowruntime:datatable`) for the child collection variable — **must use SObject type** in `dataTypeMappings`

9. **Create Parent Record** — Using `inputAssignments` bound to the **screen input field names** (so user edits are captured).

10. **Loop & Assign Parent Id** — Loop through the child collection variable. Inside the loop, use a **separate single-record variable** (e.g., `currentProduct`) of the same SObject type as the child object. Do NOT modify the loop iteration variable directly — assign all fields individually to the new variable.

    > **Critical:** The loop iteration variable is named **exactly the same** as the loop element's `<name>`. If the loop element is `<name>Loop_Products</name>`, then all references must use `Loop_Products.FieldName__c`. Do NOT use a singular form like `Loop_Product.FieldName__c` — this will cause a `field integrity exception: unknown` deployment error.
    - Set `currentProduct.{MasterDetailField}` to the parent record Id variable (e.g., `parentRecordId`)
        > **Critical:** Reference the **variable** that receives the Id via `assignRecordIdToReference` (e.g., `parentRecordId`), NOT the Create Record element name (e.g., `Create_Parent_Record`). Using the element name will silently pass null.
    - Copy each field individually from the loop variable to the new variable (e.g., `currentProduct.Product__c = Loop_Product.Product__c`, `currentProduct.Quantity__c = Loop_Product.Quantity__c`, etc.)
    - **Add** `currentProduct` to a **second** SObject collection variable (e.g., `productsToCreate`)
        > **Critical:** Do NOT modify the loop iteration variable and add it to the collection — field changes on the loop variable do not reliably persist. Instead, create a fresh variable, assign ALL fields (including the parent Id) individually, and add that to the new collection.

    The flow must declare the following variables for this pattern:
    - `Loop_Product` — the loop iteration variable (assigned automatically by the loop)
    - `currentProduct` — a single-record SObject variable for building each child record
    - `productsToCreate` — an SObject collection variable for the final records to insert

11. **Create Child Records** — Use `inputReference` pointing to the **new** collection (e.g., `productsToCreate`), NOT the original collection.

12. **Create ContentDocumentLink** — Link the uploaded file to the parent record:
    - `ContentDocumentId` = `{!Get_Content_Version.ContentDocumentId}`
    - `LinkedEntityId` = `{!Create_Parent_Record}` (the record Id output)
    - `ShareType` = `V` (Viewer)

13. **Success Screen** — Show success message with a link to open the created parent record: `'/' & {!Create_Parent_Record}`

**Flow path:** Upload Screen → Get Content Version → Preview File → Document AI Extract → Check Result → Parse → Assign Collection → Preview Data Screen → Create Parent → Loop (assign parent Id + add to new collection) → Create Children → Create ContentDocumentLink → Success Screen

#### Flow XML Element Ordering

Flow metadata XML requires elements to be **grouped by type** in a specific order. Elements of the same type must be contiguous. The correct order is:

```
actionCalls → assignments → customProperties → decisions → environments →
formulas → interviewLabel → label → loops → processMetadataValues → processType →
recordCreates → recordLookups → screens → start → status → formulas → variables
```

> **Note:** `formulas` can appear after `status` (before `variables`) in practice. The key rule is: all elements of the same type must be contiguous.

> **Critical:** If an `<assignments>` block appears after `<loops>` or `<recordCreates>`, deployment will fail with: `"Element assignments is duplicated at this location in type Flow"`. Always group all assignments together.

#### Datatable Constraints

- The `dataTypeMappings > typeValue` for a `flowruntime:datatable` must be an **SObject API name**, not an Apex class name.
- The `tableData` input must reference an SObject collection variable.
- The `minRowSelection` input parameter is **required** even when `selectionMode` is `NO_SELECTION` — set it to `0.0`.
- Include `columnReferences` with `ComplexObjectFieldDetails` when using SObject datatables.

### Step 2.7 — Generate Permission Set

Create a Permission Set granting access to all new metadata:

| Access Type | Targets                                                                              |
| ----------- | ------------------------------------------------------------------------------------ |
| Object CRUD | All custom objects from Step 2.4 (Read, Create, Edit)                                |
| Field FLS   | All custom fields on those objects (Read, Edit) — **excluding Master-Detail fields** |
| Apex Class  | The Parse class from Step 2.5                                                        |

**API Name pattern:** `Custom_DocAI_{Abbrev}_Access`

> **Critical:** Do NOT include Master-Detail relationship fields in `fieldPermissions`. Salesforce will reject the deployment with: `"You cannot deploy to a required field"`. Master-Detail fields are implicitly accessible through object-level permissions.

> **Label uniqueness:** The Permission Set `<label>` must be unique across the org. If a generic label like "Custom DocAi Purchase Order Access" conflicts, use a shorter/distinct label.

### Step 2.8 — Generate Page Layout

Create a page layout for the parent object that includes all custom fields and related lists.

**API Name pattern:** `Custom_DocAI_{DocumentType}__c-Custom DocAi {DocumentType} Layout`

**Requirements:**

1. **Information section** — Two-column layout with all custom fields (Name as Readonly, custom fields as Edit)
2. **System Information section** — CreatedById and LastModifiedById (Readonly)
3. **Related Lists:**
    - Child object related list via the Master-Detail relationship (e.g., `Custom_DocAI_PO_Products__c.PurchaseOrder__c`). Include key fields as columns (NAME + the custom fields).
    - Files related list: `<relatedList>RelatedFileList</relatedList>`

**Template:**

```xml
<relatedLists>
    <relatedList>{ChildObject__c}.{MasterDetailField__c}</relatedList>
    <fields>NAME</fields>
    <fields>{Field1__c}</fields>
    <fields>{Field2__c}</fields>
</relatedLists>
<relatedLists>
    <relatedList>RelatedFileList</relatedList>
</relatedLists>
```

> **Note:** The related list API name format for Master-Detail children is `{ChildObjectApiName}.{MasterDetailFieldApiName}`. For files, always use `RelatedFileList`.

---

## Phase 3: Deploy

### Step 3.1 — Generate Manifest

Create a `manifest/package.xml` file listing all metadata generated in Phase 2 (CustomObject, CustomField, ApexClass, Flow, PermissionSet, Layout). Use the same `<version>` as the one in `manifest/reference-package.xml` from Step 1.3 (e.g., `65.0`).

### Step 3.2 — Confirm Deployment

Ask the user:

> Ready to deploy to the default connected org (`{org alias}`)? [Yes/No]

Do not proceed without explicit confirmation.

### Step 3.3 — Deploy

Run:

```bash
sf project deploy start --manifest manifest/package.xml --target-org <default-org> --wait 5
```

> **Note:** Always include `--wait 5` (or higher) to avoid the CLI returning before the deployment completes. Without it, the command may exit while the deployment is still in progress, requiring a separate `sf project deploy report` call.

Report success or failure. On failure, surface the error and suggest fixes.

### Step 3.4 — Assign Permission Set

On successful deploy, assign the permission set to the current user:

```bash
sf org assign permset --name Custom_DocAI_{Abbrev}_Access --target-org <default-org>
```

---

## Appendix: Lessons Learned

### Common Deployment Errors and Fixes

| Error                                                                                             | Cause                                                                                                                        | Fix                                                                                                                                                                                                                                        |
| ------------------------------------------------------------------------------------------------- | ---------------------------------------------------------------------------------------------------------------------------- | ------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------ |
| `--metadata cannot also be provided when using --source-dir`                                      | Using `-d` flag with `--metadata`                                                                                            | Remove `-d` flag; run from project root                                                                                                                                                                                                    |
| `Element X is duplicated at this location in type Flow`                                           | Flow XML elements not grouped by type                                                                                        | Reorder elements to match required grouping                                                                                                                                                                                                |
| `A required input parameter is missing: "minRowSelection"`                                        | Datatable missing minRowSelection                                                                                            | Add `minRowSelection` with value `0.0`                                                                                                                                                                                                     |
| `The type for the input parameter "Data" doesn't match`                                           | Datatable `dataTypeMappings` uses Apex class instead of SObject                                                              | Change `typeValue` to an SObject API name; use SObject collection for `tableData`                                                                                                                                                          |
| `You cannot deploy to a required field`                                                           | Permission Set includes Master-Detail field in `fieldPermissions`                                                            | Remove Master-Detail fields from `fieldPermissions`                                                                                                                                                                                        |
| `The label you entered is in use`                                                                 | Permission Set label conflicts with existing one                                                                             | Use a unique, shorter label                                                                                                                                                                                                                |
| `Identifier name is reserved: map`                                                                | Used `map` as Apex parameter name                                                                                            | Rename to `fieldMap`, `docMap`, etc.                                                                                                                                                                                                       |
| `The input parameter "Data" can accept multiple values...`                                        | Datatable/Create Records references invocable output collection directly                                                     | Copy invocable output to a local SObject collection variable via assignment first                                                                                                                                                          |
| `We can't find this input attribute: "acceptedFormats"`                                           | `forceContent:fileUpload` doesn't support `acceptedFormats` in flows                                                         | Remove the `acceptedFormats` input parameter entirely                                                                                                                                                                                      |
| `"X" isn't a valid reference for the value when the "Y" variable is set with the Equals operator` | Trying to assign a loop iteration variable for a primitive text collection (from screen component output) to a text variable | Don't loop over screen component output collections. Use a Get Records element with an `In` filter instead                                                                                                                                 |
| `The element has an invalid reference to "FileUpload.documentIds"`                                | Referencing file upload output collections outside a Get Records filter                                                      | File upload outputs (`contentVersionIds`, `documentIds`) can only be used in `recordLookups` filter values with the `In` operator                                                                                                          |
| `REQUIRED_FIELD_MISSING: [MasterDetailField__c]`                                                  | Loop modifies the field on the loop variable but changes don't persist to the original collection                            | Use a separate single-record variable (e.g., `currentProduct`), assign ALL fields individually from the loop variable plus the parent Id, then `Add` that variable to a new collection. Do NOT modify the loop iteration variable directly |
| `you must specify a value for the fieldText field`                                                | `RegionContainer` with `regionContainerType` of `SectionWithHeader` is missing `fieldText`                                   | Add a `<fieldText>Section Title</fieldText>` element to the RegionContainer field (before `<fieldType>RegionContainer</fieldType>`)                                                                                                        |
| `REQUIRED_FIELD_MISSING: [PurchaseOrder__c]` (Master-Detail on child records)                     | Loop assignment references the Create Record element name instead of the variable holding the record Id                      | Use the variable from `assignRecordIdToReference` (e.g., `parentRecordId`), NOT the element name (e.g., `Create_Parent_Record`)                                                                                                            |
| `field integrity exception: unknown (The element has an invalid reference to "Loop_Item.Field__c".)` | Loop iteration variable references use a different name than the loop element's `<name>` | In Flow metadata, the loop iteration variable is automatically named **identically** to the loop element's `<name>`. If the loop is `<name>Loop_Items</name>`, then references must use `Loop_Items.FieldName__c` (NOT `Loop_Item.FieldName__c`). The iteration variable name always matches the loop name exactly — there is no singular/plural transformation. |

### Flow Architecture Pattern

The correct flow order with file upload and direct SObject parsing:

```
Upload Screen → Get Content Version → Preview File → Doc AI Extract → Check Result → Parse → Assign Collection → Preview Data Screen → Create Parent → Loop (assign parent Id + Add to new collection) → Create Children → Create ContentDocumentLink → Success Screen
```

Key points:

1. The flow is standalone (no `recordId` input) — uses direct file upload instead of querying ContentDocumentLinks from a parent record
2. `forceContent:fileUpload` outputs `contentVersionIds` as a text collection. You CANNOT reference this collection in assignments or loops — only in a Get Records filter (`Id In {!FileUpload.contentVersionIds}`)
3. Query `ContentVersion` to get the `ContentDocumentId`, which is what Document AI and the preview component need
4. The Parse class outputs SObjects directly — no wrapper-to-SObject mapping loops needed
5. Invocable output collections must be copied into a local Flow variable (via assignment) before they can be used in datatables or Create Records elements. The assignment must reference the action output explicitly (e.g., `Parse_Action.productRecords`) — never assign a variable to itself
6. Parent record Id is only available after the Create Record element executes
7. Master-Detail fields must be populated before child record creation
8. When building records in a loop, do NOT modify the loop iteration variable — instead use a separate single-record variable, assign ALL fields individually (including the parent Id from the loop variable's fields), and `Add` that variable to a NEW collection. Field changes on the loop iteration variable do NOT reliably persist
9. For editable previews, bind Create Record `inputAssignments` to screen input field names (not the parse output) so user corrections are captured
10. Create a ContentDocumentLink after creating the parent record to attach the uploaded file to it
11. End with a Success screen showing a link to the record (`'/' & {!Create_Parent_Record}`)
12. Loop iteration variable naming: the iteration variable is automatically named **exactly the same** as the loop element's `<name>`. If the loop is named `Loop_Items`, references inside assignments must use `Loop_Items.FieldName__c` — NOT a singular variant like `Loop_Item.FieldName__c`. There is no automatic singular/plural transformation.

### File Upload Component (`forceContent:fileUpload`) Constraints

- **Valid input parameters:** `label`, `multiple` only. Do NOT use `acceptedFormats`, `accept`, or other undocumented attributes — they will fail IDE validation and/or deployment.
- **Outputs (with `storeOutputAutomatically`):** `contentVersionIds` (text collection) and `documentIds` (text collection).
- **Critical limitation:** These output collections CANNOT be used in assignments, loops, or direct references outside of `recordLookups` filters. The only valid pattern is:
    ```xml
    <recordLookups>
        <filters>
            <field>Id</field>
            <operator>In</operator>
            <value>
                <elementReference>FileUpload.contentVersionIds</elementReference>
            </value>
        </filters>
        <getFirstRecordOnly>true</getFirstRecordOnly>
        <object>ContentVersion</object>
    </recordLookups>
    ```
- Query `ContentVersion` (not `ContentDocument`) because the upload component outputs Content Version IDs. Get the `ContentDocumentId` field from the resulting record.
- No extra flow variables needed for the uploaded file ID — just reference `Get_Content_Version.ContentDocumentId` wherever the document ID is needed.

### Apex Reserved Words

Do NOT use these as parameter names in Apex methods: `map`, `set`, `list`, `object`, `string`, `date`, `integer`, `decimal`, `boolean`. Use descriptive alternatives like `fieldMap`, `docMap`, `dataSet`.
