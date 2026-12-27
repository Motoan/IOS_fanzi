// 来源: D:\apkwork\fanziche_v160\jadx\sources\com\risingkey\app\core\network\CapiApiService.java
// 说明: CAPI 接口不走 BaseResponse 包装（Retrofit 返回 JsonObject），统一返回 JSONValue，
//       需要业务数据时取 "data" 字段；token 相关链路见 swapToken / quickLoginByVcodeV3。
import Foundation

struct CapiAPI: Sendable {
    let client: APIClient

    init(client: APIClient) {
        self.client = client
    }

    /// @Headers("watch-man-id: watchManLoginApi") 的固定值
    private static let watchManId = "watchManLoginApi"

    /// Java: getUserVehiclesV2(@Query("data") String, @Query("brandCode") String)
    func getUserVehiclesV2(data: String, brandCode: String) async throws -> JSONValue {
        try await client.requestJSONValue(Endpoints.CAPI.getUserVehiclesV2,
                                          query: [("data", data),
                                                  ("brandCode", brandCode)])
    }

    /// Java: getVehicleStatus(@Body CapiVehicleStatusRequest)
    func getVehicleStatus(_ request: CapiVehicleStatusRequest) async throws -> JSONValue {
        try await client.requestJSONValue(Endpoints.CAPI.getVehicleStatus, body: request)
    }

    /// Java: graphicVerificationV2(@Header("watch-man-mobile") String,
    ///                             @Query("brandCode") String,
    ///                             @Field("data") String, @Field("brandCode") String, @Field("timestamp") String)
    func graphicVerificationV2(mobile: String,
                               brandCode: String,
                               data: String,
                               timestamp: String) async throws -> JSONValue {
        try await client.requestJSONValue(Endpoints.CAPI.graphicVerificationV2,
                                          form: [("data", data),
                                                 ("brandCode", brandCode),
                                                 ("timestamp", timestamp)],
                                          query: [("brandCode", brandCode)],
                                          headers: ["watch-man-mobile": mobile,
                                                    "watch-man-id": Self.watchManId])
    }

    /// Java: quickLoginByVcodeV3(@Header("watch-man-mobile") String, ...)
    func quickLoginByVcodeV3(mobile: String,
                             brandCode: String,
                             data: String,
                             timestamp: String) async throws -> JSONValue {
        try await client.requestJSONValue(Endpoints.CAPI.quickLoginByVcodeV3,
                                          form: [("data", data),
                                                 ("brandCode", brandCode),
                                                 ("timestamp", timestamp)],
                                          query: [("brandCode", brandCode)],
                                          headers: ["watch-man-mobile": mobile,
                                                    "watch-man-id": Self.watchManId])
    }

    /// 官方 iOS 3.4.1 的短信登录：uais/1.0/quickLoginByVcodeV2
    func quickLoginByVcodeV2(mobile: String,
                             brandCode: String,
                             data: String,
                             timestamp: String) async throws -> JSONValue {
        try await client.requestJSONValue(Endpoints.CAPI.quickLoginByVcodeV2,
                                          form: [("data", data),
                                                 ("brandCode", brandCode),
                                                 ("timestamp", timestamp)],
                                          query: [("brandCode", brandCode)],
                                          headers: ["watch-man-mobile": mobile,
                                                    "watch-man-id": Self.watchManId])
    }

    /// Java: swapToken(@Query("types") String, @Query("deviceId") String)
    func swapToken(types: String, deviceId: String) async throws -> JSONValue {
        try await client.requestJSONValue(Endpoints.CAPI.swapToken,
                                          query: [("types", types),
                                                  ("deviceId", deviceId)])
    }

    // MARK: - 便捷解析

    /// 从 CAPI 原始响应里取 data 节点（swapToken 链路：{"code":..,"data":{...}}）
    static func dataNode(of value: JSONValue) -> JSONValue? {
        value["data"]
    }

    /// code 字段（CAPI 部分接口自带 code）
    static func code(of value: JSONValue) -> Int64? {
        value["code"]?.intValue
    }
}
