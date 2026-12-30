import SwiftUI
import LocalAuthentication
import BackgroundTasks

let emerald = Color.pair(0x09694f,0xa4e9cc)
let pine = Color(hex:0x11261f)
let mint = Color.pair(0xa5e3c8,0x95d7bb)
func tr(_ en:String,_ ar:String) -> String { UserDefaults.standard.bool(forKey:"arabic") ? ar : en }
var previewPage:String { ProcessInfo.processInfo.environment["SCREEN"] ?? "" }

@main struct Progres: App {
    var body: some Scene {
        WindowGroup { Root().tint(emerald) }
            .backgroundTask(.appRefresh("studio.maded.ProgresPro.check")) { await Alerts.background() }
    }
}

extension Semester {
    static var sample:Semester {
        var d = Semester(name:"Imad Benali",school:"University of Médéa",program:"Electrical engineering",year:"2026/2027",number:"DEMO")
        let term = "Semester 3"
        d.nameAr = "عماد بن علي"
        d.first = "Imad"; d.last = "Benali"
        d.firstAr = "عماد"; d.lastAr = "بن علي"
        d.schoolAr = "جامعة المدية"
        d.programAr = "الهندسة الكهربائية"
        d.exams = [Entry("Physics",term,"17.50"),Entry("Algebra",term,"15.00"),Entry("Analysis",term,"")]
        d.assessments = [Entry("Physics",term,"16.50"),Entry("Analysis",term,"14.50"),Entry("Algebra",term,"13.00")]
        d.schedule = [Entry("Physics","Sunday · Lab 3","09:00"),Entry("Algebra","Monday · A","11:00")]
        d.archive = [Entry("2025/2026 · S2","Semester average","15.50"),Entry("Physics","2025/2026 · S2","17"),Entry("Analysis","2025/2026 · S2","14")]
        d.services?["groups"] = [Entry("02",term,"A")]
        var test = Entry("Physics",term,"09:00")
        test.date = Date(timeIntervalSinceNow:313240)
        d.services?["dates"] = [test]
        d.services?["courses"] = d.exams
        return d
    }
}

@MainActor final class Store: ObservableObject {
    @Published var data:Semester?
    @Published var photo:UIImage?
    @Published var busy = false
    @Published var saved = false
    @Published var alerts = Alerts.enabled
    @Published var message = ""
    private var session:Session?
    private let file = URL.applicationSupportDirectory.appending(path:"semester.json")
    var offline:Bool { session == nil }
    var preview = false
    private var generation = 0

    init() {
        saved = FileManager.default.fileExists(atPath:file.path)
        if !saved && alerts { Alerts.reset(); alerts = false }
        #if DEBUG && targetEnvironment(simulator)
        if ProcessInfo.processInfo.arguments.contains("--preview-dashboard") {
            preview = true
            data = .sample
            if previewPage == "home" { Self.checkFixtures() }
        }
        #endif
    }
    #if DEBUG && targetEnvironment(simulator)
    private static func checkFixtures() {
        var d = Semester.sample
        precondition(d.count == 5)
        d.exams.append(Entry("Zero","S3","0"))
        d.services?["courses"] = [Entry("Pending","S3","")]
        precondition(d.count == 6 && d.listed(true).contains { $0.title == "Zero" && $0.value.isEmpty })
        precondition(d.listed(false).contains { $0.title == "Pending" && $0.value.isEmpty })
        precondition(Portal.examDate("2027-01-02","08:30:00") != nil)
        precondition(Portal.examDate("2027-01-02","") == nil)
        let digest = Alerts.hashes(d.exams,d.assessments)
        precondition(digest.count == 6)
        do {
            let saved = try JSONEncoder().encode(d)
            let restored = try JSONDecoder().decode(Semester.self,from:saved)
            precondition(restored.archive.count == d.archive.count && restored.count == d.count)
        } catch { fatalError("Sample data could not be restored.") }
    }
    #endif
    func toggleAlerts(_ on:Bool) async {
        if !on { Alerts.stop(); alerts = false; return }
        guard let s = session,let d = data,await Alerts.permission(),session?.token == s.token else {
            message = tr("Sign in online and allow notifications.","سجّل الدخول واسمح بالإشعارات.")
            return
        }
        alerts = Alerts.enable(s,d)
        if !alerts { message = tr("Couldn’t activate alerts.","تعذر تفعيل الإشعارات.") }
    }
    func setLead(_ minutes:Int) async {
        let rev = generation
        if minutes > 0 {
            guard await Alerts.permission() else { message = tr("Allow notifications in Settings.","اسمح بالإشعارات في الإعدادات."); return }
        }
        guard rev == generation else { return }
        UserDefaults.standard.set(minutes,forKey:"lead")
        Alerts.reminders(data?.rows("dates") ?? [],minutes)
    }
    func unlock() async {
        guard !busy else { return }
        busy = true
        defer { busy = false }
        do {
            if UserDefaults.standard.object(forKey:"lock") as? Bool != false {
                guard try await LAContext().evaluatePolicy(.deviceOwnerAuthentication,localizedReason:tr("Open saved records","فتح السجلات المحفوظة")) else { return }
            }
            data = try JSONDecoder().decode(Semester.self,from:Data(contentsOf:file))
            if let bytes = data?.portrait { photo = UIImage(data:bytes) }
            message = ""
        } catch { message = tr("Couldn’t unlock saved records.","تعذر فتح السجلات.") }
    }
    private func commit(_ d:Semester) {
        data = d
        do {
            var dir = file.deletingLastPathComponent()
            try FileManager.default.createDirectory(at:dir,withIntermediateDirectories:true)
            var flags = URLResourceValues()
            flags.isExcludedFromBackup = true
            try dir.setResourceValues(flags)
            try JSONEncoder().encode(d).write(to:file,options:[.atomic,.completeFileProtection])
            saved = true
            Snapshot.publish(d)
        } catch { message = tr("Offline storage unavailable.","تعذر الحفظ.") }
    }
    func login(_ user:String,_ password:String) async {
        guard !busy else { return }
        message = ""
        busy = true
        do {
            let (s,profile) = try await Portal.signIn(user,password)
            var d = profile
            d.enrollment = s.enrollment
            if saved {
                if let old = try? JSONDecoder().decode(Semester.self,from:Data(contentsOf:file)), old.enrollment == s.enrollment {
                    d.exams = old.exams
                    d.assessments = old.assessments
                    d.schedule = old.schedule
                    d.archive = old.archive
                    d.lastArchive = old.lastArchive
                    d.services = (old.services ?? [:]).merging(d.services ?? [:]) { _,new in new }
                    d.portrait = d.portrait ?? old.portrait
                } else {
                    try FileManager.default.removeItem(at:file)
                    saved = false
                    Alerts.reset()
                    alerts = false
                }
            }
            if let bytes = d.portrait { photo = UIImage(data:bytes) }
            session = s
            commit(d)
            busy = false
            await refresh()
        } catch {
            busy = false
            message = tr(error.localizedDescription,"تعذر الدخول. تحقق من الاتصال وبيانات الحساب.")
        }
    }
    func refresh() async {
        guard let s = session,var d = data,!busy else { return }
        let rev = generation
        busy = true
        message = ""
        defer { if generation == rev { busy = false } }
        await withTaskGroup(of:(String,[Entry]?).self) { group in
            for key in ["exams","assessment","schedule","groups","dates","courses","archive"] {
                if key == "archive", let last = d.lastArchive, Date().timeIntervalSince(last) < 21600 { continue }
                group.addTask {
                    switch key {
                    case "exams": return (key,try? await Portal.records(s,0))
                    case "assessment": return (key,try? await Portal.records(s,1))
                    case "schedule": return (key,try? await Portal.records(s,2))
                    case "archive": return (key,try? await Portal.transcripts(s))
                    default: return (key,try? await Portal.extra(s,key))
                    }
                }
            }
            for await (key,rows) in group {
                guard generation == rev else { group.cancelAll(); return }
                guard let rows else {
                    if ["exams","assessment"].contains(key) { message = tr("Couldn’t refresh marks. Check your connection or sign in again.","تعذر التحديث. تحقق من الاتصال أو سجّل الدخول من جديد.") }
                    continue
                }
                guard !rows.isEmpty else { continue }
                switch key {
                case "exams": d.exams = rows
                case "assessment": d.assessments = rows
                case "schedule": d.schedule = rows
                case "archive":
                    let newLabels = Set(rows.filter { $0.detail == "Semester average" }.map(\.title))
                    let old = d.archive.filter { !newLabels.contains($0.detail == "Semester average" ? $0.title : $0.detail) }
                    d.archive = rows + old
                    d.lastArchive = Date()
                default:
                    d.services?[key] = rows
                    if key == "dates" { Alerts.reminders(rows,UserDefaults.standard.integer(forKey:"lead")) }
                }
                commit(d)
            }
        }
        guard rev == generation else { return }
        if alerts { Alerts.update(s,d.exams,d.assessments); Alerts.schedule() }
        if let bytes = try? await Portal.photo(s),rev == generation {
            d.portrait = bytes
            photo = UIImage(data:bytes)
            commit(d)
        }
    }
    func service(_ key:String) async {
        guard let s = session,["transport","housing","absence","leave","debts"].contains(key) else { return }
        let rev = generation
        do {
            let rows = try await Portal.extra(s,key)
            guard generation == rev,var d = data else { return }
            d.services?[key] = rows
            commit(d)
        } catch { if generation == rev { message = tr("Service unavailable.","الخدمة غير متاحة.") } }
    }
    func logout() {
        generation += 1
        session = nil
        data = nil
        photo = nil
        busy = false
        message = ""
        preview = false
        Alerts.reset()
        alerts = false
        if saved {
            do { try FileManager.default.removeItem(at:file); saved = false }
            catch { message = tr("Couldn’t erase saved records. Retry.","تعذر حذف السجلات.") }
        }
    }
}
