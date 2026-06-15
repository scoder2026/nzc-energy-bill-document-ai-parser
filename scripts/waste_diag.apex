String payload = '[{"metadata":{"fileType":"image/png","fileSize":8505713,"filePages":0},"error":null,"data":"{\\"Hazardous\\": {\\"type\\": \\"boolean\\", \\"value\\": true}, \\"Start Date\\": {\\"type\\": \\"string\\", \\"value\\": \\"Jan 03, 2026\\"}, \\"Waste Type\\": {\\"type\\": \\"string\\", \\"value\\": \\"Chemical Etching Shidge Profile: CES-4421-Silicon Haz Class: 9, PG III\\"}, \\"Wast Quantity Unit\\": {\\"type\\": \\"string\\", \\"value\\": \\"MT\\"}, \\"Disposal Waste Quantity\\": {\\"type\\": \\"number\\", \\"value\\": 4.25}, \\"Disposal Type\\": {\\"type\\": \\"string\\", \\"value\\": \\"Incineration with Energy Recovery\\"}, \\"End Date\\": {\\"type\\": \\"string\\", \\"value\\": \\"Feb 02, 2026\\"}}"}]';
Custom_DocAI_Waste_Parse.Requests req = new Custom_DocAI_Waste_Parse.Requests();
req.inputJsonString = payload;
GeneratedWaste gw = Custom_DocAI_Waste_Parse.execute(new List<Custom_DocAI_Waste_Parse.Requests>{req})[0].parentRecord;
gw.Name = 'Diag Waste';
gw.StnryAssetEnvrSrcId = '0phRb00000000JfIAI';
System.debug('GW VALUES: ' + JSON.serialize(gw));
try {
    insert gw;
    System.debug('INSERT OK: ' + gw.Id);
} catch (DmlException e) {
    System.debug('DML ERROR: ' + e.getMessage());
    System.debug('DML FIELDS: ' + JSON.serialize(e.getDmlFields(0)));
    throw e;
}
