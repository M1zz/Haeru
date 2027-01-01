import Foundation
import LeeoKit

/// LeeoKit 계약. 의견 · 리뷰 요청 · 사용 통계 · 크래시 진단 · 백업이 여기서 켜진다.
/// 기준항과 위치는 보내지 않는다.
enum HaeruSpec: LeeoAppSpec {
    static let appName = "해루"
    static let developerEmail = "leeo@kakao.com"

    static let feedback = LeeoFeedbackConfig(
        containerIdentifier: "iCloud.com.Ysoup.FeedbackHub",
        appIdentifier: "com.leeo.haeru"
    )

    private static let isKorean = Bundle.main.preferredLocalizations.first == "ko"
    static let legal = LeeoLegalConfig(
        privacyURL: URL(string: "https://m1zz.github.io/Haeru/\(isKorean ? "ko/" : "")privacy.html")!,
        supportURL: URL(string: "https://m1zz.github.io/Haeru/\(isKorean ? "ko/" : "")support.html")!,
        createsAccounts: false
    )

    static let monetization = LeeoMonetization.free
    static let analytics: any LeeoAnalytics = LeeoUsageAnalytics(spec: HaeruSpec.self)

    static let capabilities = LeeoCapabilities(
        implemented: [.crashReporting, .analytics, .feedbackChannel, .policyLinks, .supportPage, .automatedTests],
        notApplicable: [.accountDeletion: "계정이 없다."]
    )

    /// 설정 ▸ 앞으로 만들 기능. id 는 바꾸지 않는다.
    static var roadmap: [LeeoRoadmapItem] {[
        .init(id: "station.favorites", status: .planned,
              title: String(localized: "자주 가는 바다"),
              detail: String(localized: "기준항 여러 곳을 담아 두고 바로 바꿔 봅니다.")),
    ]}
}
