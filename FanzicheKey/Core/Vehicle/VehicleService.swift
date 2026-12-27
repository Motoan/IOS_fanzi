// 远控执行层：把 VehicleCommand 翻译成 TSP 的 application 载荷，
// 下发 cvcc/controlDetail/{command_type}，再轮询 cvcc/controlDetail/vcResult。
//
// 载荷键名与取值来自 APK smali（VehicleCommand$*.smali 的 buildApplication）：
//   Lock              → {"vehLockSwitchState": 1}
//   Unlock            → {"vehLockSwitchState": 2}
//   AcSwitch          → {"rmtACSwitchState": on ? 2 : 0}
//   AcTargetTemp      → {"rmtACTargetTemp": clamp(temp, 18, 32)}
//   Window            → {"vehWindowSwitchState": 1 关 / 2 开 / 3 通风}
//   ChargeStartStop   → {"chargeStatus": start ? 1 : 2}
//   ChargeTargetSoc   → {"chargeEndElectric": clamp(level, 5, 7) * 10 + 30}
//   Seek              → {"flashLightAndWhistle": start ? 1 : 0, "duration": 秒}
//   SilentUnlockTrunk → {"ldspcSilentUnlckReq": 1}
//   RearWindowHeat    → {"htdRrWndState": on ? 1 : 0}
//   SunShade          → {"rmtSsdCtrlReq": open ? 100 : 0}
//   SeatHeating       → {"seatHeatingLevel": 档位, "seatHeatingTypes": 位掩码}
//   SeatVent          → {"seatVentLevel": 档位, "seatVentTypes": 位掩码}
//   SteeringWheelHeat → {"steeringWheelHeatingStatus": on ? 3 : 4}
import Foundation

struct VehicleService: Sendable {
    let client: APIClient

    init(client: APIClient = .shared) {
        self.client = client
    }

    // MARK: 车况

    func status(vin: String) async throws -> VehicleStatus {
        try await TspAPI(client: client).getEntireCarInfo(vin: vin)
    }

    // MARK: 指令

    /// 下发一条远控指令并等待最终结果；返回给 UI 的提示文案
    @discardableResult
    func run(_ command: VehicleCommand, vin: String) async throws -> String {
        // 安卓实测：clientId 就是 VIN（服务端按 clientId 关联车辆/版本中心会话）
        let clientId = vin
        let application = try Self.payload(for: command)
        // 源端 CommandRequest.needSendMsg 默认 0（Kotlin 缺省值），带 1 会额外触发短信/push 通道
        let body = CommandRequest(clientId: clientId,
                                  timestamp: Int64(Date().timeIntervalSince1970 * 1000),
                                  application: application,
                                  needSendMsg: 0)

        var credentials = client.credentials
        credentials.vin = vin
        client.credentials = credentials

        let api = TspAPI(client: client)
        var submitted: CommandSubmitResponse
        do {
            submitted = try await submitWithLogging(api: api, command: command, body: body)
        } catch let APIError.business(code, message) where code == 700618 || code == 700617 {
            // 车机在浅睡/版本中心数据未就绪：先唤醒，等 5 秒再下发一次
            RLog("下发命中 \(code) \(message ?? "")，先唤醒车辆再重试")
            do {
                _ = try await api.wakeupVehicle(VinRequest(vin: vin))
                RLog("唤醒成功，5 秒后重发")
            } catch {
                RLog("唤醒也失败: \(error.localizedDescription)")
            }
            try await Task.sleep(nanoseconds: 5_000_000_000)
            let retryBody = CommandRequest(clientId: clientId,
                                           timestamp: Int64(Date().timeIntervalSince1970 * 1000),
                                           application: application,
                                           needSendMsg: body.needSendMsg)
            submitted = try await submitWithLogging(api: api, command: command, body: retryBody)
        }
        guard let eventId = submitted.eventId, !eventId.isEmpty else {
            throw VehicleError.submitFailed("下发未返回 eventId")
        }
        RLog("指令已下发 \(command.displayName) cmd=\(command.commandType) clientId=\(clientId.prefix(8)) eventId=\(eventId.prefix(8))")

        return try await poll(clientId: clientId, eventId: eventId, name: command.displayName)
    }

    // MARK: 下发（带原始请求 / 回执日志，便于对照安卓抓包定位 700618）

    private func submitWithLogging(api: TspAPI,
                                   command: VehicleCommand,
                                   body: CommandRequest) async throws -> CommandSubmitResponse {
        RLog("远控下发 \(command.commandType) req=\(Self.describe(body))")
        let json = try await client.requestJSONValue(Endpoints.TSP.postVehicleCommand,
                                                     body: body,
                                                     pathParameters: ["command_type": command.commandType])
        let raw = Self.describe(json)
        RLog("远控回执 \(command.commandType) raw=\(String(raw.prefix(400)))")

        let code = Int(json["code"]?.intValue ?? -1)
        let message = json["message"]?.lenientString
        guard code == 200 else {
            throw APIError.business(code: code, message: message)
        }
        let eventId = json["data"]?["eventId"]?.lenientString
        if eventId == nil || eventId?.isEmpty == true {
            RLog("远控回执缺少 eventId，data keys=\(json["data"]?.objectKeys.joined(separator: ",") ?? "nil")")
        }
        return CommandSubmitResponse(eventId: eventId)
    }

    private static func describe<T: Encodable>(_ value: T) -> String {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys]
        guard let data = try? encoder.encode(value),
              let text = String(data: data, encoding: .utf8) else { return "<encode failed>" }
        return text
    }

    private func poll(clientId: String, eventId: String, name: String) async throws -> String {
        var lastMessage = ""
        for attempt in 1...20 {
            try await Task.sleep(nanoseconds: 1_500_000_000)
            let json = try await client.requestJSONValue(Endpoints.TSP.getVehicleCommandResult,
                                                         query: [("clientId", clientId),
                                                                 ("eventId", eventId)])
            if attempt <= 3 {
                RLog("指令结果 #\(attempt) \(name) raw=\(String(Self.describe(json).prefix(400)))")
            }
            let envelopeCode = Int(json["code"]?.intValue ?? -1)
            guard envelopeCode == 200 else {
                throw APIError.business(code: envelopeCode,
                                        message: json["message"]?.lenientString)
            }
            let result: CommandResultResponse
            do {
                let data = try JSONEncoder().encode(json["data"] ?? .null)
                result = try JSONDecoder().decode(CommandResultResponse.self, from: data)
            } catch {
                throw APIError.decoding(error)
            }

            let content = result.status.controlResult
            let state = content?.state
            let message = content?.message ?? content?.extendMessage ?? ""
            if !message.isEmpty { lastMessage = message }

            if attempt <= 3 || state == 0 {
                RLog("指令结果 #\(attempt) \(name) state=\(state.map(String.init) ?? "nil") msg=\(message)")
            }
            // 0 = 执行成功；非 0 且有文案 = 失败；nil 视为还在下发中
            if let state, state == 0 {
                return message.isEmpty ? "\(name)成功" : message
            }
            if let state, state != 0, !message.isEmpty {
                let offline = (result.status.isOnline?.state ?? 1) == 0
                throw VehicleError.failed(message, vehicleOffline: offline)
            }
        }
        throw VehicleError.timeout(lastMessage.isEmpty ? "车辆未在 30 秒内响应" : lastMessage)
    }

    // MARK: 载荷

    static func payload(for command: VehicleCommand) throws -> JSONValue {
        switch command {
        case .lock:
            return .object(["vehLockSwitchState": .int(1)])
        case .unlock:
            return .object(["vehLockSwitchState": .int(2)])
        case .acSwitch(let on):
            return .object(["rmtACSwitchState": .int(on ? 2 : 0)])
        case .acTargetTemp(let temperature):
            let value = min(max(temperature, 18), 32)
            return .object(["rmtACTargetTemp": .int(Int64(value))])
        case .window(let action):
            return .object(["vehWindowSwitchState": .int(Int64(action.rawValue))])
        case .chargeStartStop(let start):
            return .object(["chargeStatus": .int(start ? 1 : 2)])
        case .chargeTargetSoc(let level):
            let value = min(max(level, 5), 7) * 10 + 30
            return .object(["chargeEndElectric": .int(Int64(value))])
        case .seek(let start, let duration):
            return .object(["flashLightAndWhistle": .int(start ? 1 : 0),
                            "duration": .int(Int64(duration))])
        case .silentUnlockTrunk(let value):
            return .object(["ldspcSilentUnlckReq": .int(Int64(value))])
        case .rearWindowHeat(let on):
            return .object(["htdRrWndState": .int(on ? 1 : 0)])
        case .sunShade(let open):
            return .object(["rmtSsdCtrlReq": .int(open ? 100 : 0)])
        case .seatHeating(let level, let seats):
            return .object(["seatHeatingLevel": .int(Int64(level)),
                            "seatHeatingTypes": .int(Int64(Self.mask(seats)))])
        case .seatVent(let level, let seats):
            return .object(["seatVentLevel": .int(Int64(level)),
                            "seatVentTypes": .int(Int64(Self.mask(seats)))])
        case .steeringWheelHeat(let on):
            return .object(["steeringWheelHeatingStatus": .int(on ? 3 : 4)])
        }
    }

    private static func mask(_ seats: [SeatPosition]) -> Int {
        seats.reduce(0) { $0 | $1.rawValue }
    }
}

enum VehicleError: LocalizedError {
    case submitFailed(String)
    case failed(String, vehicleOffline: Bool)
    case timeout(String)

    var errorDescription: String? {
        switch self {
        case .submitFailed(let message):
            return "指令下发失败：\(message)"
        case .failed(let message, let offline):
            return offline ? "车辆离线：\(message)" : message
        case .timeout(let message):
            return message
        }
    }
}

