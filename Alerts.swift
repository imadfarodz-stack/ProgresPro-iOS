import Foundation
import BackgroundTasks
import UserNotifications
import Security
import CryptoKit
import WidgetKit

enum Snapshot {
    static let group = "group.studio.maded.ProgresPro"
    static let widgetInstalled:Bool = {
        guard let plugins = Bundle.main.builtInPlugInsURL else { return false }
        return FileManager.default.fileExists(atPath:plugins.appendingPathComponent("MarksWidget.appex").path)
    }()
    static func publish(_ data:Semester?) {
        guard widgetInstalled else { return }
        guard let dir = FileManager.default.containerURL(forSecurityApplicationGroupIdentifier:group) else { return }
        let url = dir.appendingPathComponent("counts.json")
        if let data {
            let counts = [data.exams,data.assessments].map { $0.filter { !$0.value.isEmpty }.count }
            try? JSONEncoder().encode(counts + [UserDefaults.standard.bool(forKey:"arabic") ? 1 : 0]).write(to:url,options:[.atomic,.completeFileProtection])
        } else { try? FileManager.default.removeItem(at:url) }
        WidgetCenter.shared.reloadAllTimelines()
    }
}
private struct Watch: Codable {
    let session: Session
    let baseline: [String]
    var query:[String:Any] { Self.match }
    static var match:[String:Any] {
        [kSecClass as String:kSecClassGenericPassword,kSecAttrService as String:"studio.maded.progres.alerts",kSecAttrAccount as String:"current"]
    }
    static func read() -> Watch? {
        var q = match
        q[kSecReturnData as String] = true
        var result:CFTypeRef?
        guard SecItemCopyMatching(q as CFDictionary,&result) == errSecSuccess,let bytes = result as? Data else { return nil }
        return try? JSONDecoder().decode(Self.self,from:bytes)
    }
    static func clear() { SecItemDelete(match as CFDictionary) }
    func store() -> Bool {
        guard let bytes = try? JSONEncoder().encode(self) else { return false }
        var fields:[String:Any] = [kSecValueData as String:bytes,kSecAttrAccessible as String:kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly]
        let status = SecItemUpdate(query as CFDictionary,fields as CFDictionary)
        if status != errSecItemNotFound { return status == errSecSuccess }
        fields.merge(query) { a,_ in a }
        return SecItemAdd(fields as CFDictionary,nil) == errSecSuccess
    }
}
@MainActor enum Alerts {
    static let taskID = "studio.maded.ProgresPro.check"
    static let center = UNUserNotificationCenter.current()
    static var enabled:Bool { Watch.read() != nil }
    static var arabic:Bool { UserDefaults.standard.bool(forKey:"arabic") }
    static var minutes:Int { max(15,UserDefaults.standard.object(forKey:"interval") as? Int ?? 60) }
    static func permission() async -> Bool {
        (try? await center.requestAuthorization(options:[.alert,.sound])) == true
    }
    static func hashes(_ exams:[Entry],_ cc:[Entry]) -> [String] {
        var result:[String] = []
        for (i,rows) in [exams,cc].enumerated() {
            for row in rows where !row.value.isEmpty {
                let text = [String(i),row.title,row.detail,row.value].joined(separator:"|")
                result.append(Data(SHA256.hash(data:Data(text.utf8))).base64EncodedString())
            }
        }
        return result
    }
    static func enable(_ session:Session, _ d:Semester) -> Bool {
        guard Watch(session:session,baseline:hashes(d.exams,d.assessments)).store() else { return false }
        schedule()
        return true
    }
    static func schedule() {
        guard enabled else { return }
        let request = BGAppRefreshTaskRequest(identifier:taskID)
        request.earliestBeginDate = Date(timeIntervalSinceNow:TimeInterval(minutes*60))
        BGTaskScheduler.shared.cancel(taskRequestWithIdentifier:taskID)
        try? BGTaskScheduler.shared.submit(request)
    }
    static func stop() {
        Watch.clear()
        BGTaskScheduler.shared.cancel(taskRequestWithIdentifier:taskID)
        center.removePendingNotificationRequests(withIdentifiers:["new-marks"])
        center.removeDeliveredNotifications(withIdentifiers:["new-marks"])
    }
    static func update(_ session:Session,_ exams:[Entry],_ cc:[Entry]) {
        guard let watch = Watch.read(),watch.session.uuid == session.uuid,watch.session.enrollment == session.enrollment else { return }
        let current = hashes(exams,cc)
        let released = Set(current).subtracting(watch.baseline)
        guard !released.isEmpty else { return }
        guard Watch(session:session,baseline:Array(Set(current).union(watch.baseline))).store() else { return }
        let c = UNMutableNotificationContent()
        c.title = "Progres Pro"
        c.body = arabic ? "علامات جديدة أو معدلة متاحة الآن" : "New or updated marks are available."
        c.sound = .default
        center.add(UNNotificationRequest(identifier:"new-marks",content:c,trigger:nil),withCompletionHandler:nil)
    }
    static func background() async {
        guard let watch = Watch.read() else { return }
        schedule()
        do {
            let session = watch.session
            async let exams = Portal.records(session,0)
            async let cc = Portal.records(session,1)
            let rows = try await (exams,cc)
            guard !Task.isCancelled,Watch.read()?.session.token == session.token else { return }
            update(session,rows.0,rows.1)
        } catch Portal.Problem.expired {
            if Watch.read()?.session.token == watch.session.token { stop() }
        } catch { return }
    }
    static func reminders(_ dates:[Entry], _ lead:Int) {
        let ids = (0..<48).map { "exam-\($0)" }
        center.removePendingNotificationRequests(withIdentifiers:ids)
        guard lead > 0 else { return }
        let upcoming = dates.compactMap { $0.date?.addingTimeInterval(-Double(lead*60)) }.filter { $0 > Date() }.sorted()
        for (id,when) in zip(ids,upcoming) {
            let c = UNMutableNotificationContent()
            c.title = arabic ? "تذكير بالامتحان" : "Exam reminder"
            c.body = arabic ? "راجع موعد الامتحان في التطبيق" : "Check your upcoming exam in Progres Pro."
            c.sound = .default
            let trigger = UNTimeIntervalNotificationTrigger(timeInterval:max(1,when.timeIntervalSinceNow),repeats:false)
            center.add(UNNotificationRequest(identifier:id,content:c,trigger:trigger),withCompletionHandler:nil)
        }
    }
    static func reset() {
        stop()
        center.removeAllPendingNotificationRequests()
        center.removeAllDeliveredNotifications()
        UserDefaults.standard.set(0,forKey:"lead")
        Snapshot.publish(nil)
    }
}
