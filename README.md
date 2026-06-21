# NZC Energy Bill Document AI Parser

This project contains Salesforce metadata and Apex invocable parsers used to process utility and waste bills from Document AI extraction output and create sustainability records.

**Environment note:** This solution was built for **NZC SDO Demo environments**.

## What This Project Includes

- Apex invocable parsers for:
  - Energy bills -> `StnryAssetEnrgyUse`
  - Water bills -> `StnryAssetWaterActvty`
  - Waste bills -> `GeneratedWaste`
- Waste flow support actions:
  - `Custom_DocAI_Waste_Review_Summary` (preview + warning summary)
  - `Custom_DocAI_Waste_Create_Records` (bulk create + file linking)
- Energy flow support actions:
  - `Custom_DocAI_Energy_Review_Summary` (preview + warning summary)
  - `Custom_DocAI_Energy_Create_Records` (bulk create + file linking)
- Shared parser utility logic:
  - picklist-safe mapping and fallback behavior
  - multilingual token normalization
  - supplier fuzzy matching
  - month-name date parsing fallback
- Flow metadata:
  - `Custom_DocAI_EnergyBill`
  - `Document_AI_Parse_Water_Bills` (now supports Energy, Water, and Waste branches)
- Packaging manifest for deployment via `manifest/package.xml`

## Core Files

- `force-app/main/default/classes/Custom_DocAI_EB_Parse.cls`
- `force-app/main/default/classes/Custom_DocAI_Water_Parse.cls`
- `force-app/main/default/classes/Custom_DocAI_Waste_Parse.cls`
- `force-app/main/default/classes/Custom_DocAI_Waste_Review_Summary.cls`
- `force-app/main/default/classes/Custom_DocAI_Waste_Create_Records.cls`
- `force-app/main/default/classes/Custom_DocAI_Energy_Review_Summary.cls`
- `force-app/main/default/classes/Custom_DocAI_Energy_Create_Records.cls`
- `force-app/main/default/classes/Custom_DocAI_Parser_Utils.cls`
- `force-app/main/default/flows/Document_AI_Parse_Water_Bills.flow-meta.xml`
- `manifest/package.xml`
- `README_PARSER_MAPPINGS.md` (detailed source-key -> field mapping reference)

## Flow Overview

`Document_AI_Parse_Water_Bills` supports bill-type selection and routes to separate processing branches:

- Energy selected -> Energy Document AI extract -> `Custom_DocAI_Energy_Review_Summary` -> user approval screen -> `Custom_DocAI_Energy_Create_Records` -> `StnryAssetEnrgyUse`
- Water selected -> Water Document AI extract -> `Custom_DocAI_Water_Parse` -> `StnryAssetWaterActvty`
- Waste selected -> Waste Document AI extract -> `Custom_DocAI_Waste_Review_Summary` -> user approval screen -> `Custom_DocAI_Waste_Create_Records` -> `GeneratedWaste`

Current configured Document AI schema names in flow:

- Water: `Document_AI_Water_Record_Schema`
- Energy: `Energy_Bill`
- Waste: `Waste_Multiple_Line_Items_2`

## Parser Behavior Highlights

- Parsers accept Document AI output payloads with root `data` JSON and deserialize with `JSON.deserializeUntyped`.
- Date parsing supports standard formats plus month-name strings like `Jan 03, 2026`.
- Picklist-safe logic prevents invalid enum failures:
  - resolves canonical active picklist values
  - uses synonym maps
  - applies safe fallback values where required (notably for `GeneratedWaste` required fields)
- Waste parser hardening:
  - `IsHazardous` uses parsed value and defaults to `false` if missing
  - fallbacks enforce valid `WasteType`, `DisposedWasteQuantityUnit`, and `DisposalType`
  - supports multi-line payload extraction via line item arrays
- Waste create action:
  - inserts all parsed line items in one invocable call
  - links uploaded file to each created `GeneratedWaste` via `ContentDocumentLink`
  - applies generated naming convention `<Year> <Site Name> - <line-item name>`
- Supplier lookup uses fuzzy matching and tie-break scoring via shared utility.

## Setup and Deployment

### 1) Confirm target org

```bash
sf config get target-org
```

### 2) Deploy from manifest

```bash
sf project deploy start --manifest manifest/package.xml --target-org <alias> --wait 20
```

### 3) Validate package without committing changes

```bash
sf project deploy start --manifest manifest/package.xml --target-org <alias> --dry-run --test-level RunLocalTests --wait 20
```

### 4) Run parser tests

```bash
sf apex run test --tests Custom_DocAI_EB_Parse_Test --target-org <alias> --wait 20
sf apex run test --tests Custom_DocAI_Water_Parse_Test --target-org <alias> --wait 20
sf apex run test --tests Custom_DocAI_Waste_Parse_Test --target-org <alias> --wait 20
```

## Troubleshooting Notes

- `REQUIRED_FIELD_MISSING` on required picklists:
  - ensure parser fallback logic is deployed
  - verify flow is using latest parser version
- `FIELD_INTEGRITY_EXCEPTION` enum errors:
  - usually means invalid picklist/dependency combo at insert time
  - confirm flow and parser both deploy successfully and active version is current
- Document AI extraction failures:
  - verify `docAIConfigIdOrName` values in flow actions match org config names exactly
- Flow behavior differences:
  - remember flow deployments create new versions; ensure the latest version is active for testing.

## Detailed Mapping Reference

For full field-level mapping and fallback rules, see:

- `README_PARSER_MAPPINGS.md`

## Implementation Change Log

This section summarizes major functionality added and refined during this implementation cycle.

### Parser and Data Mapping Delivery

- Added and hardened Energy parser for `StnryAssetEnrgyUse`:
  - `Custom_DocAI_EB_Parse`
- Added and hardened Water parser for `StnryAssetWaterActvty`:
  - `Custom_DocAI_Water_Parse`
- Added and hardened Waste parser for `GeneratedWaste`:
  - `Custom_DocAI_Waste_Parse`

### Shared Utility Refactor

- Introduced shared parser utility class:
  - `Custom_DocAI_Parser_Utils`
- Centralized:
  - supplier fuzzy lookup and scoring
  - picklist resolution helpers
  - normalization and date parsing fallbacks

### Flow Evolution

- Retrieved and packaged manually-created flow:
  - `Document_AI_Parse_Water_Bills`
- Extended flow decision path to support Waste branch in addition to Energy and Water.
- Added Waste extract + review + bulk-create + error handling path.
- Updated Waste Document AI config reference to:
  - `Waste_Multiple_Line_Items_2`

### Stability Hardening

- Added safe picklist handling to prevent invalid enum write failures.
- Added required-field fallback strategy for `GeneratedWaste.WasteType`.
- Added date-key fallback handling for waste line item date variants.
- Added parser writeability hardening for create paths.
- Added multilingual synonym normalization for waste-related picklist inputs, mapping to canonical English API values.

### Packaging and Access

- Updated `manifest/package.xml` to include all required parser/runtime dependencies.
- Updated permission set class access:
  - `Custom_DocAI_EB_Access` includes Energy, Water, and Waste parser/action classes.

### Validation

- Repeated deploy and test validation in `nzcagentsdemo9`.
- Added/updated Apex test coverage for all parser classes and key fallback paths.
