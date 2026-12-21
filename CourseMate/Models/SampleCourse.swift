import Foundation

enum SampleCourse {
    static let courseID = UUID(uuidString: "6F0C3E5A-2B7D-4C1A-9E58-2F4B6A8C0D1E")!
    static let title = "计算机网络"
    static let summary = "围绕 TCP 拥塞控制、流量控制与可靠传输的期末复习课程资料。"

    static let materialID = UUID(uuidString: "B7E4C2A1-7D3F-4E5B-9A10-3C6F8D2E4B77")!
    static let materialTitle = "计算机网络示例讲义"
    static let materialResourceName = "ComputerNetworksSample"
    static let materialResourceExtension = "pdf"
    static let materialStoredFileName = "\(materialID.uuidString).pdf"
}
