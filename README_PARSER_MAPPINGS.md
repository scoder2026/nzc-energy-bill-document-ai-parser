# Document AI Parser Mappings

This file documents the current parser behavior for:

- `Custom_DocAI_EB_Parse` -> `StnryAssetEnrgyUse`
- `Custom_DocAI_Water_Parse` -> `StnryAssetWaterActvty`
- `Custom_DocAI_Waste_Parse` -> `GeneratedWaste`

All parsers use:

- untyped JSON extraction from the `data` payload
- month-name date fallback parsing (for values like `Jan 03, 2026`)
- picklist-safe resolution (where configured) to avoid invalid enum insert failures
- supplier fuzzy lookup logic via `Custom_DocAI_Parser_Utils.findSupplierIdByName()`

---

## 1) Energy Bill Parser

Class: `Custom_DocAI_EB_Parse`

Target object: `StnryAssetEnrgyUse`

### Source key -> target field

- `Billing Start Date` -> `StartDate`
- `Billing End Date` -> `EndDate`
- `Invoice Date` -> `CarbonFootprintReportDate`
- `Fuel Consumption (kWh)` -> `FuelConsumptionInKwh` (writeable-only)
- `Electricity Consumption kwh` -> `FinalEnergyConsumption`
- `Fuel Consumption` -> `FuelConsumption`
- `Fuel Consumption (GJ)` -> `FuelConsumptionInGigajoule` (writeable-only)
- `Unit of Measure` -> `FuelConsumptionUnit` (picklist-safe)
- `Fuel Type` -> `FuelType` (picklist-safe)
- `Supplier Name` -> `SupplierId` (fuzzy supplier lookup)

### Picklist fallback behavior

- If no valid active value is resolved, value is left null for optional fields.

---

## 2) Water Bill Parser

Class: `Custom_DocAI_Water_Parse`

Target object: `StnryAssetWaterActvty`

### Source key -> target field

- `Activity Source Type` -> `ActivitySourceType` (picklist-safe)
- `Water Quantity` -> `Quantity`
- `Water Record Start Date` -> `StartDate`
- `Water Supplier` -> `ServiceProviderId` (fuzzy supplier lookup)
- `Water Activity Type` -> `ActivityType` (picklist-safe)
- `Treatment Type` -> `TreatmentType` (picklist-safe)
- `Water Record End Date` -> `EndDate`
- `Water Unit` -> `QuantityUnit` (picklist-safe)

### Picklist fallback behavior

- If no valid active value is resolved, field is left null (to avoid invalid enum failures).

---

## 3) Waste Bill Parser

Class: `Custom_DocAI_Waste_Parse`

Target object: `GeneratedWaste`

### Source key -> target field

- `Hazardous` -> `IsHazardous` (forced to `false` by parser hardening)
- `Start Date` -> `StartDate`
- `End Date` -> `EndDate`
- `Disposal Waste Quantity` -> `DisposedWasteQuantity`
- `Waste Type` -> `WasteType` (required picklist-safe with safe fallback)
- `Wast Quantity Unit` (or `Waste Quantity Unit`) -> `DisposedWasteQuantityUnit` (picklist-safe with safe fallback)
- `Disposal Type` -> `DisposalType` (picklist-safe with safe fallback)

### Picklist fallback behavior

- `WasteType`: resolves via synonyms; if unresolved, falls back to safe active defaults
  (`Mixed MSW (municipal solid waste)` -> `Mixed Recyclables` -> `Office Paper` -> first active value).
- `DisposedWasteQuantityUnit`: resolves via synonyms; if unresolved, falls back to
  (`KG` -> `MT` -> `LB` -> first active value).
- `DisposalType`: resolves via synonyms; if unresolved, falls back to
  (`Landfill` -> `Recycling` -> `Composting` -> first active value).

### Language handling

Waste parser includes normalization/synonym handling for non-English variants (for example Spanish/French terms) and maps to canonical English API values where possible.

---

## Shared Utility

Class: `Custom_DocAI_Parser_Utils`

Shared methods include:

- `normalizeNullableString`
- `normalizeToken`
- `escapeSoqlLikeValue`
- `parseMonthNameDate`
- `resolvePicklistValue`
- `findSupplierIdByName`
- `selectBestSupplierCandidate`
- `scoreSupplierCandidate`

