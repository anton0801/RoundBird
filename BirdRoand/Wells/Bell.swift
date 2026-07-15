import Foundation
import UserNotifications
import UIKit

protocol Bell {
    func ask() async -> Bool
}

final class SysBell: Bell {

    func ask() async -> Bool {
        let center = UNUserNotificationCenter.current()
        let granted = (try? await center.requestAuthorization(options: [.alert, .badge, .sound])) ?? false
        if granted {
            await MainActor.run { UIApplication.shared.registerForRemoteNotifications() }
        }
        return granted
    }
}
