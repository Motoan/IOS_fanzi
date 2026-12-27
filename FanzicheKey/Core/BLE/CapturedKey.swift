import Foundation

/// 数字钥匙素材快照。
///
/// 来源：Android 真机 `getVkData()` 日志（Observed，2026-12-27 18:32:44，
/// 即最后一次成功配对后的有效值）。这三个量由云端按账号下发，
/// 与 TSP `car/btk/downloadKey` 同源；iOS 侧在云端登录打通前先以快照形式内置，
/// 打通后改由 `DigitalKeyAPI.downloadKey` 拉取，结构不变。
enum CapturedKey {

    // MARK: - 明文元数据

    /// 车辆 VIN（蓝牙广播名 SMP4093PS066382 = "SMP" + VIN 后 12 位）
    static let vin = "LSJWM4093PS066382"
    /// 本机在钥匙体系中的设备 ID
    static let deviceId = "7bc5ad71342b45e08f386672001b2da3"
    /// 账号用户 ID
    static let userId = "425967"
    /// 钥匙记录里的 irr（8 字节随机数）
    static let irrHex = "4afd86870d574c74a38150dafd5b00a4"
    /// 默认 PIN 前缀
    static let kpre = "1111"
    /// 车端 BLE MAC
    static let bleMac = "6CB2FD148A06"

    // MARK: - 密钥三元组

    /// 长期密钥 ks（16 字节）。配对码、k2、s1 全由它派生
    static let ksHex = "98132040d058b2d6d3694e1cf9f17d97"
    /// 钥匙 ID（16 字节）
    static let keyIdHex = "5053303636333832497B627D54F14280"
    /// 钥匙记录原始字节（137 字节），认证响应里作为 9F05 下发给车端
    static let krHex = "490000003B004AFD86870D574C74A38150DAFD5B00A43230323631323237" +
        "543138313732355A3230353130313031543030303030305A4C534A574D34" +
        "30393350533036363338327BC5AD71342B45E08F386672001B2DA3000000" +
        "00067FEF0000000000000001FFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFF0100" +
        "145053303636333832497B627D54F14280"

    /// 装配成认证会话所需的素材
    static var material: DigitalKeyAuthSession.KeyMaterial {
        DigitalKeyAuthSession.KeyMaterial(
            ks: AuthPayloads.hexBytes(ksHex),
            keyId: AuthPayloads.hexBytes(keyIdHex),
            krHex: AuthPayloads.hexBytes(krHex)
        )
    }

    /// krHex 的字节数，用于自检（应为 137）
    static var krByteCount: Int { AuthPayloads.hexBytes(krHex).count }
}
