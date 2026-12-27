// 来源: D:\apkwork\fanziche_v160\jadx\sources\com\risingkey\app\core\network\TspApiService.java
// 说明: 方法名用可读英文，注释保留 Java 原始方法名；返回类型按 Java 泛型还原
//       BaseResponse<I000>          → JSONValue（任意 JSON）
//       BaseResponse<XxxResponse>   → 对应 struct
import Foundation

struct TspAPI: Sendable {
    let client: APIClient

    init(client: APIClient) {
        self.client = client
    }

    // MARK: - 智能出行场景

    /// Java: closeSmartTravelScene(@Header("vin") String, @Body SceneActionRequest)
    func closeSmartTravelScene(vin: String, body: SceneActionRequest) async throws -> JSONValue {
        try await client.requestEnvelope(Endpoints.TSP.closeSmartTravelScene,
                                         body: body,
                                         headers: ["vin": vin])
    }

    /// Java: executeSmartTravelScene(@Header("vin") String, @Body SceneActionRequest)
    func executeSmartTravelScene(vin: String, body: SceneActionRequest) async throws -> JSONValue {
        try await client.requestEnvelope(Endpoints.TSP.executeSmartTravelScene,
                                         body: body,
                                         headers: ["vin": vin])
    }

    /// Java: getSmartTravelSceneDetail(@Query("sceneId") long)
    func getSmartTravelSceneDetail(sceneId: Int64) async throws -> SceneNew {
        try await client.requestEnvelope(Endpoints.TSP.getSmartTravelSceneDetail,
                                         query: [("sceneId", String(sceneId))])
    }

    /// Java: getSmartTravelSceneList(@Query("vin") String)
    func getSmartTravelSceneList(vin: String) async throws -> JSONValue {
        try await client.requestEnvelope(Endpoints.TSP.getSmartTravelSceneList,
                                         query: [("vin", vin)])
    }

    /// Java: updateSmartTravelScene(@Body SceneUpdateRequest)
    func updateSmartTravelScene(_ body: SceneUpdateRequest) async throws -> JSONValue {
        try await client.requestEnvelope(Endpoints.TSP.updateSmartTravelScene, body: body)
    }

    // MARK: - 车辆信息 / 账号

    /// Java: configCurrentVehicle(@Body VinRequest)
    func configCurrentVehicle(_ request: VinRequest) async throws -> JSONValue {
        try await client.requestEnvelope(Endpoints.TSP.configCurrentVehicle, body: request)
    }

    /// Java: getCarStatus(@Query("vin") String)
    func getCarStatus(vin: String) async throws -> VehicleDriverState {
        try await client.requestEnvelope(Endpoints.TSP.getCarStatus, query: [("vin", vin)])
    }

    /// Java: getCurrentVehicles()
    func getCurrentVehicles() async throws -> [VehicleInfo] {
        try await client.requestEnvelope(Endpoints.TSP.getCurrentVehicles)
    }

    /// Java: getEncryptKey()
    func getEncryptKey() async throws -> LoginInfo {
        try await client.requestEnvelope(Endpoints.TSP.getEncryptKey)
    }

    /// Java: getEntireCarInfo(@Query("vin") String)
    func getEntireCarInfo(vin: String) async throws -> VehicleStatus {
        try await client.requestEnvelope(Endpoints.TSP.getEntireCarInfo, query: [("vin", vin)])
    }

    /// Java: getSimpleVehicleInfo(@Body VinRequest)
    func getSimpleVehicleInfo(_ request: VinRequest) async throws -> VehicleInfo {
        try await client.requestEnvelope(Endpoints.TSP.getSimpleVehicleInfo, body: request)
    }

    /// Java: getVehicleDetail(@Body VinRequest)
    func getVehicleDetail(_ request: VinRequest) async throws -> VehicleInfo {
        try await client.requestEnvelope(Endpoints.TSP.getVehicleDetail, body: request)
    }

    /// Java: getVehicleFullPrivilege(@Body JsonObject)
    func getVehicleFullPrivilege(_ body: JSONValue) async throws -> JSONValue {
        try await client.requestEnvelope(Endpoints.TSP.getVehicleFullPrivilege, body: body)
    }

    /// Java: getVehiclePictureCollection(@Query modelId, @Query colorCode, @Query version)
    func getVehiclePictureCollection(modelId: String,
                                     colorCode: String,
                                     version: String) async throws -> JSONValue {
        try await client.requestEnvelope(Endpoints.TSP.getVehiclePictureCollection,
                                         query: [("modelId", modelId),
                                                 ("colorCode", colorCode),
                                                 ("version", version)])
    }

    /// Java: getVehiclePictureDownUrl(@Body Map<String, String>)
    func getVehiclePictureDownUrl(_ parameters: [String: String]) async throws -> JSONValue {
        try await client.requestEnvelope(Endpoints.TSP.getVehiclePictureDownUrl, body: parameters)
    }

    /// Java: loginByPassword(@Body PasswordLoginRequest)
    func loginByPassword(_ request: PasswordLoginRequest) async throws -> LoginInfo {
        try await client.requestEnvelope(Endpoints.TSP.loginByPassword, body: request)
    }

    /// Java: loginBySms(@Body SecurityVerifyReq)
    func loginBySms(_ request: SecurityVerifyReq) async throws -> LoginInfo {
        try await client.requestEnvelope(Endpoints.TSP.loginBySms, body: request)
    }

    /// Java: refreshToken(@Body RefreshTokenRequest)
    func refreshToken(_ request: RefreshTokenRequest) async throws -> LoginInfo {
        try await client.requestEnvelope(Endpoints.TSP.refreshToken, body: request)
    }

    /// Java: requestSmsCode(@Body AuthCodeReq)
    func requestSmsCode(_ request: AuthCodeReq) async throws -> JSONValue {
        try await client.requestEnvelope(Endpoints.TSP.requestSmsCode, body: request)
    }

    // MARK: - 远控

    /// Java: postVehicleCommand(@Path("command_type") String, @Body CommandRequest)
    func postVehicleCommand(commandType: String, body: CommandRequest) async throws -> CommandSubmitResponse {
        try await client.requestEnvelope(Endpoints.TSP.postVehicleCommand,
                                         body: body,
                                         pathParameters: ["command_type": commandType])
    }

    /// Java: getVehicleCommandResult(@Query("clientId"), @Query("eventId"))
    func getVehicleCommandResult(clientId: String, eventId: String) async throws -> CommandResultResponse {
        try await client.requestEnvelope(Endpoints.TSP.getVehicleCommandResult,
                                         query: [("clientId", clientId),
                                                 ("eventId", eventId)])
    }

    // MARK: - 充电

    /// Java: postChargeCommandResult(@Body ChargeResultRequest)
    func postChargeCommandResult(_ request: ChargeResultRequest) async throws -> CommandResultResponse {
        try await client.requestEnvelope(Endpoints.TSP.postChargeCommandResult, body: request)
    }

    /// Java: postChargeCutoffPowerSetting(@Body ChargeCommandRequest)
    func postChargeCutoffPowerSetting(_ request: ChargeCommandRequest) async throws -> CommandSubmitResponse {
        try await client.requestEnvelope(Endpoints.TSP.postChargeCutoffPowerSetting, body: request)
    }

    /// Java: postChargeStartStopControl(@Body ChargeCommandRequest)
    func postChargeStartStopControl(_ request: ChargeCommandRequest) async throws -> CommandSubmitResponse {
        try await client.requestEnvelope(Endpoints.TSP.postChargeStartStopControl, body: request)
    }

    // MARK: - 数字钥匙

    /// Java: downloadDigitalKey(@Body DownloadKeyRequest)
    func downloadDigitalKey(_ request: DownloadKeyRequest) async throws -> JSONValue {
        try await client.requestEnvelope(Endpoints.TSP.downloadDigitalKey, body: request)
    }

    /// Java: generateBleCalibration(@Header("vin") String, @Body QueryCalibrationBody)
    func generateBleCalibration(vin: String, body: QueryCalibrationBody) async throws -> CalibrationGenerateResponse {
        try await client.requestEnvelope(Endpoints.TSP.generateBleCalibration,
                                         body: body,
                                         headers: ["vin": vin])
    }

    /// Java: generateTsk(@Body GenerateTskRequest)
    func generateTsk(_ request: GenerateTskRequest) async throws -> JSONValue {
        try await client.requestEnvelope(Endpoints.TSP.generateTsk, body: request)
    }

    /// Java: getCarActivationStatus(@Body VinRequest)
    func getCarActivationStatus(_ request: VinRequest) async throws -> JSONValue {
        try await client.requestEnvelope(Endpoints.TSP.getCarActivationStatus, body: request)
    }

    /// Java: initWhiteBox(@Body WhiteBoxInitRequest)
    func initWhiteBox(_ request: WhiteBoxInitRequest) async throws -> JSONValue {
        try await client.requestEnvelope(Endpoints.TSP.initWhiteBox, body: request)
    }

    /// Java: publicKeyExchange(@Header("vin") String, @Body VinRequest)
    func publicKeyExchange(vin: String, body: VinRequest) async throws -> PublicKeyExchangeResponse {
        try await client.requestEnvelope(Endpoints.TSP.publicKeyExchange,
                                         body: body,
                                         headers: ["vin": vin])
    }

    /// Java: queryDigitalKey(@Body QueryKeyRequest)
    func queryDigitalKey(_ request: QueryKeyRequest) async throws -> JSONValue {
        try await client.requestEnvelope(Endpoints.TSP.queryDigitalKey, body: request)
    }

    /// Java: syncDigitalKeyRtc(@Body TimeSyncRequest)
    func syncDigitalKeyRtc(_ request: TimeSyncRequest) async throws -> TimeSyncResponse {
        try await client.requestEnvelope(Endpoints.TSP.syncDigitalKeyRtc, body: request)
    }

    /// Java: uploadActivationCondition(@Body UploadActivationConditionRequest)
    func uploadActivationCondition(_ request: UploadActivationConditionRequest) async throws -> UploadActivationConditionResponse {
        try await client.requestEnvelope(Endpoints.TSP.uploadActivationCondition, body: request)
    }

    /// Java: uploadK1WriteResult(@Body VinRequest)
    func uploadK1WriteResult(_ request: VinRequest) async throws -> JSONValue {
        try await client.requestEnvelope(Endpoints.TSP.uploadK1WriteResult, body: request)
    }

    // MARK: - 其它

    /// Java: wakeupVehicle(@Body VinRequest)
    func wakeupVehicle(_ request: VinRequest) async throws -> JSONValue {
        try await client.requestEnvelope(Endpoints.TSP.wakeupVehicle, body: request)
    }
}
