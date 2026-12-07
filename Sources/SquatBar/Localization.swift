import Foundation
import SquatBarCore

enum AppLanguage: String, CaseIterable, Identifiable {
    case en = "en"
    case cn = "cn"
    case jp = "jp"

    var id: String { rawValue }

    var shortLabel: String {
        switch self {
        case .en: return "EN"
        case .cn: return "中文"
        case .jp: return "日本語"
        }
    }
}

struct L10n {
    let lang: AppLanguage

    func health(_ vitality: Double) -> String {
        let formatted = VitalityFormatter.percentageString(for: vitality)
        switch lang {
        case .en: return "Health \(formatted)"
        case .cn: return "健康值 \(formatted)"
        case .jp: return "体力 \(formatted)"
        }
    }

    func statusLabel(_ state: ActivityState, sittingMinutes: Int) -> String {
        switch state {
        case .counting:
            switch lang {
            case .en: return "\(sittingMinutes)m"
            case .cn: return "\(sittingMinutes)分"
            case .jp: return "\(sittingMinutes)分"
            }
        case .countingVideo:
            switch lang {
            case .en: return "Video · \(sittingMinutes)m"
            case .cn: return "视频 · \(sittingMinutes)分"
            case .jp: return "動画 · \(sittingMinutes)分"
            }
        case .paused:
            switch lang {
            case .en: return "Paused"
            case .cn: return "已暂停"
            case .jp: return "一時停止"
            }
        case .recovering:
            switch lang {
            case .en: return "Recovering"
            case .cn: return "恢复中"
            case .jp: return "回復中"
            }
        case .away:
            switch lang {
            case .en: return "Away"
            case .cn: return "离开"
            case .jp: return "離席"
            }
        }
    }

    func didSquats(_ count: Int) -> String {
        switch lang {
        case .en:
            let word = count == 1 ? "squat" : "squats"
            return "Did \(count) \(word)!"
        case .cn:
            return "完成\(count)个深蹲!"
        case .jp:
            return "\(count)回スクワット！"
        }
    }

    func logged(_ count: Int) -> String {
        switch lang {
        case .en: return "+\(count) logged"
        case .cn: return "已记录 +\(count)"
        case .jp: return "+\(count) 記録済"
        }
    }

    var undo: String {
        switch lang {
        case .en: return "Undo"
        case .cn: return "撤销"
        case .jp: return "戻す"
        }
    }

    func days(_ count: Int) -> String {
        switch lang {
        case .en: return "\(count)d"
        case .cn: return "\(count)天"
        case .jp: return "\(count)日"
        }
    }

    var alive: String {
        switch lang {
        case .en: return "Alive"
        case .cn: return "连续坚持"
        case .jp: return "生存"
        }
    }

    var squats: String {
        switch lang {
        case .en: return "Squats"
        case .cn: return "今日深蹲"
        case .jp: return "回数"
        }
    }

    var screen: String {
        switch lang {
        case .en: return "Screen"
        case .cn: return "今日屏幕用时"
        case .jp: return "画面"
        }
    }

    var chartSquats: String {
        switch lang {
        case .en: return "Squats"
        case .cn: return "深蹲"
        case .jp: return "スクワット"
        }
    }

    var chartScreen: String {
        switch lang {
        case .en: return "Screen"
        case .cn: return "屏幕"
        case .jp: return "画面"
        }
    }

    var stats: String {
        switch lang {
        case .en: return "Stats"
        case .cn: return "统计数据"
        case .jp: return "統計"
        }
    }

    var settings: String {
        switch lang {
        case .en: return "Settings"
        case .cn: return "设置"
        case .jp: return "設定"
        }
    }

    var about: String {
        switch lang {
        case .en: return "About"
        case .cn: return "关于SquatBar"
        case .jp: return "概要"
        }
    }

    var back: String {
        switch lang {
        case .en: return "Back"
        case .cn: return "返回"
        case .jp: return "戻る"
        }
    }

    var range7D: String {
        switch lang {
        case .en: return "7D"
        case .cn: return "7天"
        case .jp: return "7日"
        }
    }

    var range14D: String {
        switch lang {
        case .en: return "14D"
        case .cn: return "14天"
        case .jp: return "14日"
        }
    }

    var range30D: String {
        switch lang {
        case .en: return "30D"
        case .cn: return "30天"
        case .jp: return "30日"
        }
    }

    func rangeLabel(_ days: Int) -> String {
        switch days {
        case 7: return range7D
        case 14: return range14D
        case 30: return range30D
        default: return self.days(days)
        }
    }

    var last7Days: String {
        switch lang {
        case .en: return "Last 7 days"
        case .cn: return "近 7 天"
        case .jp: return "過去7日間"
        }
    }

    var last30Days: String {
        switch lang {
        case .en: return "Last 30 days"
        case .cn: return "近 30 天"
        case .jp: return "過去30日間"
        }
    }

    var chartDays: String {
        switch lang {
        case .en: return "Chart"
        case .cn: return "图表周期"
        case .jp: return "グラフ"
        }
    }

    var lifetime: String {
        switch lang {
        case .en: return "Lifetime"
        case .cn: return "累计数据"
        case .jp: return "累計"
        }
    }

    var bestStreak: String {
        switch lang {
        case .en: return "Best streak"
        case .cn: return "最长打卡"
        case .jp: return "最長連続"
        }
    }

    var bestAlive: String {
        switch lang {
        case .en: return "Best alive"
        case .cn: return "最长存活"
        case .jp: return "最長生存"
        }
    }

    var totalSquats: String {
        switch lang {
        case .en: return "Total squats"
        case .cn: return "累计深蹲"
        case .jp: return "合計回数"
        }
    }

    var totalScreen: String {
        switch lang {
        case .en: return "Total screen"
        case .cn: return "累计屏幕"
        case .jp: return "合計画面"
        }
    }

    var defaultSquats: String {
        switch lang {
        case .en: return "Default squats"
        case .cn: return "默认深蹲"
        case .jp: return "既定回数"
        }
    }

    var squatRateNote: String {
        switch lang {
        case .en: return "(1 sq=5%)"
        case .cn: return "(1个=5%)"
        case .jp: return "(1回=5%)"
        }
    }

    var language: String {
        switch lang {
        case .en: return "Language"
        case .cn: return "语言"
        case .jp: return "言語"
        }
    }

    var sound: String {
        switch lang {
        case .en: return "Sound"
        case .cn: return "声音提醒"
        case .jp: return "通知音"
        }
    }

    var launchAtLogin: String {
        switch lang {
        case .en: return "Launch at login"
        case .cn: return "开机启动"
        case .jp: return "ログイン時起動"
        }
    }

    var quitApp: String {
        switch lang {
        case .en: return "Quit SquatBar"
        case .cn: return "退出 SquatBar"
        case .jp: return "SquatBar を終了"
        }
    }

    var quitConfirm: String {
        switch lang {
        case .en: return "Quit SquatBar?"
        case .cn: return "确认退出？"
        case .jp: return "終了しますか？"
        }
    }

    var cancel: String {
        switch lang {
        case .en: return "Cancel"
        case .cn: return "取消"
        case .jp: return "キャンセル"
        }
    }

    var quit: String {
        switch lang {
        case .en: return "Quit"
        case .cn: return "退出"
        case .jp: return "終了"
        }
    }

    func lowHealthBannerTitle(_ pct: Int) -> String {
        switch lang {
        case .en: return "Health at \(pct)%"
        case .cn: return "健康值仅剩 \(pct)%"
        case .jp: return "残り体力 \(pct)%"
        }
    }

    var lowHealthBannerBody: String {
        switch lang {
        case .en: return "Stand up and do some squats before hitting 0%!"
        case .cn: return "快起身做几个深蹲，别让健康值归零！"
        case .jp: return "0%になる前に立ち上がってスクワットしましょう！"
        }
    }

    var dailyBannerTitle: String {
        switch lang {
        case .en: return "No squats logged today"
        case .cn: return "今天还没有深蹲打卡"
        case .jp: return "今日はまだスクワット未記録です"
        }
    }

    var dailyBannerBody: String {
        switch lang {
        case .en: return "Take a quick break before the day ends!"
        case .cn: return "趁今天结束前起来活动一下吧！"
        case .jp: return "1日が終わる前に少し体を動かしましょう！"
        }
    }

    var aboutSummary: String {
        switch lang {
        case .en:
            return "A lightweight menu bar companion that tracks sitting time as health and nudges you to take squat breaks."
        case .cn:
            return "一款轻量级菜单栏久坐提醒工具，将连续使用转化为健康值，提醒你不要久坐和起来运动!"
        case .jp:
            return "座り時間を体力として可視化し、スクワット休憩をやさしく促す軽量メニューバーアプリです。"
        }
    }

    var aboutMetrics: [(title: String, detail: String)] {
        switch lang {
        case .en:
            return [
                ("Health", "Drains 1%/min while active. Pauses after 3m idle (+3% refund); recovers 2%/min after 5m away (up to 100%)."),
                ("Squats", "1 squat = +5% health (diminishing returns above 100%)."),
                ("Streak", "Consecutive active days with at least 1 squat."),
                ("Alive", "Consecutive active days without hitting 0% health."),
                ("Screen", "Active computer & video time per UTC day. Offline days don't break streaks.")
            ]
        case .cn:
            return [
                ("健康值", "屏幕使用每分钟 -1% 健康值。无操作 3 分钟暂停（返还 3%）；离开满 5 分钟后每分钟 +2%（最高恢复至 100%）。"),
                ("深蹲", "每做 1 个深蹲 +5% 健康（超过 100% 后分段递减）。"),
                ("打卡连胜", "连续完成至少 1 个深蹲的活跃天数。"),
                ("存活连胜", "连续健康未归零的活跃天数。"),
                ("屏幕时间", "按 UTC 日统计的活跃与视频观看时长，未用电脑的日子不中断连胜。")
            ]
        case .jp:
            return [
                ("体力", "使用中は毎分 -1%。3分操作なしで一時停止（+3%回復）、5分以上の離席で毎分 +2% 回復（上限100%）。"),
                ("スクワット", "1回につき体力 +5%（100%超は段階的に逓減）。"),
                ("連続記録", "1回以上スクワットした連続稼働日数。"),
                ("生存記録", "体力が0%にならなかった連続稼働日数。"),
                ("画面時間", "UTC日ごとの使用・動画視聴時間。未使用日は記録を途切れさせません。")
            ]
        }
    }
}
