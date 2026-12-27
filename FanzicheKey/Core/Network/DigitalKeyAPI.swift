import Foundation

/// 数字钥匙云端接口（TSP `car/btk/*`），对齐
/// com.risingkey.app.core.network.TspApiService + SDK 的 K1 下发回调链
///
/// 真机抓到的调用顺序（2026-12-27 配对）：
/// 1. `queryKey`      → 查本机在该 VIN 上是否已有钥匙（决定能否直接连接）
/// 2. `downloadKey`   → 按 keyId 取回 ks / kr / krHex（SDK 的 getVkData 数据源）
/// 3. `getCarActivationStatus` → K1 下发 Step2，车端激活状态
/// 4. `publicKeyExchange` → Step1/Step3，pk1 ↔ sp01 交换（header 带 vin）
/// 5. `uploadActivationCondition` → Step4，把车端 sp12/pk2/bleNum 报给云端
/// 6. `uploadK1WriteResult` → Step9，车端灌装成功后回执（body 仅 vin）
/// 7. `syncDigitalKeyRtc` → RTC 时间同步，拿签名
/// 8. `generateBleCalibration` → 拿 bleMac / cardAtc / 校准表
/// 9. `generateTSK` → 会话临时密钥
///
/// 说明：`downloadDigitalKey` 在 Android 端返回 `BaseResponse<Unit>`，
/// 真正的钥匙体（ks/krHex）由 SDK 从本地 keyInfo 集合读取；
/// iOS 侧没有历史缓存，所以这里额外提供 `queryDigitalKey` 做前置判定，
/// 并在 downloadKey 之后重新 query 以确认钥匙已落到账号下。
struct DigitalKeyAPI {
    private let client: APIClient

    init(client: APIClient = .shared) {
        self.client = client
    }

    /// 查询当前设备在该 VIN 下的钥匙
    func queryKey(vin: String, deviceId: String,
                  phoneBrand: String = "Apple",
                  phoneModel: String) async throws -> QueryKeyResponse {
        let body = QueryKeyRequest(vin: vin, deviceId: deviceId,
                                   phoneBrand: phoneBrand, phoneModel: phoneModel)
        return try await client.requestEnvelope(Endpoints.TSP.queryDigitalKey, body: body)
    }

    /// 按 keyId 请求云端下发钥匙
    func downloadKey(keyId: String) async throws {
        _ = try await client.requestJSONValue(Endpoints.TSP.downloadDigitalKey,
                                              body: DownloadKeyRequest(keyId: keyId))
    }

    func activationStatus(vin: String) async throws -> JSONValue {
        try await client.requestJSONValue(Endpoints.TSP.getCarActivationStatus,
                                          body: VinRequest(vin: vin))
    }

    func publicKeyExchange(vin: String, body: VinRequest) async throws -> PublicKeyExchangeResponse {
        try await client.requestEnvelope(Endpoints.TSP.publicKeyExchange, body: body)
    }

    func uploadActivationCondition(_ body: UploadActivationConditionRequest)
        async throws -> UploadActivationConditionResponse {
        try await client.requestEnvelope(Endpoints.TSP.uploadActivationCondition, body: body)
    }

    func uploadK1WriteResult(vin: String) async throws {
        _ = try await client.requestJSONValue(Endpoints.TSP.uploadK1WriteResult,
                                              body: VinRequest(vin: vin))
    }

    func syncRTC(keyId: String, rnd: String) async throws -> TimeSyncResponse {
        try await client.requestEnvelope(Endpoints.TSP.syncDigitalKeyRtc,
                                         body: TimeSyncRequest(keyId: keyId, rnd: rnd))
    }

    func generateCalibration(vin: String, body: QueryCalibrationBody)
        async throws -> CalibrationGenerateResponse {
        try await client.requestEnvelope(Endpoints.TSP.generateBleCalibration, body: body)
    }

    func generateTSK(pk2: String, sp12: String, checkNum: String,
                     requestId: String) async throws {
        _ = try await client.requestJSONValue(
            Endpoints.TSP.generateTsk,
            body: GenerateTskRequest(pk2: pk2, sp12: sp12,
                                     checkNum: checkNum, requestId: requestId))
    }

    func initWhiteBox(_ body: WhiteBoxInitRequest) async throws {
        _ = try await client.requestJSONValue(Endpoints.TSP.initWhiteBox, body: body)
    }
}
