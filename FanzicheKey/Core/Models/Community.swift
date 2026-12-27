// 来源: D:\apkwork\fanziche_v160\jadx\sources\com\risingkey\app\data\model\ChatListRequest.java
//       ...\ChatListResponse.java  ...\ChatMessageItem.java
//       ...\RoadmapCreateRequest.java  ...\RoadmapItem.java  ...\RoadmapListRequest.java
//       ...\RoadmapListResponse.java  ...\RoadmapVoteRequest.java  ...\RoadmapVoteResponse.java
import Foundation

// MARK: - 消息

struct ChatListRequest: Codable {
    var phone: String?
    var vin: String
    var markRead: Bool
}

struct ChatListResponse: Codable {
    var ok: Bool?
    var serverTime: Int64
    var messages: [ChatMessageItem]
}

struct ChatMessageItem: Codable {
    var id: Int64?
    var sender: String?
    var message: String?
    var createdAt: Int64?
}

// MARK: - 需求路线图

struct RoadmapCreateRequest: Codable {
    var phone: String?
    var vin: String?
    var description: String?
    /// 源端 @Transient，不参与 JSON
    var title: String?

    enum CodingKeys: String, CodingKey {
        case phone
        case vin
        case description
    }
}

struct RoadmapItem: Codable {
    var id: Int64?
    var description: String?
    var isOfficial: Bool?
    var upVotes: Int?
    var downVotes: Int?
    var myVote: Int?
    var createdAt: Int64?
    /// 以下两个字段源端为 @Transient，不参与 JSON
    var title: String?
    var status: String?

    enum CodingKeys: String, CodingKey {
        case id
        case description
        case isOfficial
        case upVotes
        case downVotes
        case myVote
        case createdAt
    }
}

struct RoadmapListRequest: Codable {
    var phone: String?
    var vin: String?
}

struct RoadmapListResponse: Codable {
    var ok: Bool?
    var serverTime: Int64?
    var items: [RoadmapItem]?
}

struct RoadmapVoteRequest: Codable {
    var phone: String?
    var vin: String?
    var featureId: Int64
    var vote: Int
}

struct RoadmapVoteResponse: Codable {
    var ok: Bool?
    var featureId: Int64?
    var upVotes: Int?
    var downVotes: Int?
    var myVote: Int?
    var serverTime: Int64?
}
