import Foundation

struct Entry: Codable, Identifiable {
    var id = UUID()
    var date: Date?
    var weight: Double?
    var fraction: Double?
    var score: Double? { Double(value.replacingOccurrences(of:",",with:".")) }
    let title: String
    let detail: String
    let value: String
    init(_ title: String, _ detail: String, _ value: String) {
        self.title = title
        self.detail = detail
        self.value = value
    }
}
struct Semester: Codable {
    var enrollment = ""
    var services: [String:[Entry]]? = [:]
    var portrait: Data?
    var first: String?, last: String?, firstAr: String?, lastAr: String?
    var nameAr: String?
    var programAr: String?
    var schoolAr: String?
    var lastArchive: Date?
    func rows(_ key:String) -> [Entry] { services?[key] ?? [] }
    func listed(_ cc:Bool) -> [Entry] {
        var result = cc ? assessments : exams
        let pool = rows("courses") + exams + assessments + schedule
        for course in pool where !course.title.isEmpty {
            let key = course.title.lowercased()
            let fromSchedule = schedule.contains { $0.id == course.id }
            if result.contains(where: { $0.title.lowercased() == key && ($0.detail == course.detail || $0.detail.isEmpty || course.detail.isEmpty || fromSchedule) }) { continue }
            result.append(Entry(course.title,fromSchedule ? "" : course.detail,""))
        }
        return result
    }
    var name, school, program, year, number: String
    var exams = [Entry](), assessments = [Entry](), schedule = [Entry](), archive = [Entry]()
    var count: Int { (exams + assessments).filter { !$0.value.isEmpty }.count }
}
struct Session: Codable {
    struct Year: Codable { let id, label:String }
    let offer, level, yearID:String
    let token, uuid, enrollment: String
    let years: [Year]
}
private typealias Row = [String: Any]
private extension Dictionary where Key == String, Value == Any {
    func pick(_ fields: String...) -> String {
        for field in fields {
            guard let item = self[field], item is String || item is NSNumber else { continue }
            let s = String(describing: item).trimmingCharacters(in: .whitespacesAndNewlines)
            if !s.isEmpty && s != "null" { return s }
        }
        return ""
    }
    var course: String {
        pick("mcLibelleFr","rattachementMcMcLibelleFr","matiere","matiereFr","name","mcLibelle","libelleMc","mcLibelleAr","matiereAr")
    }
}
private final class NoRedirect: NSObject, URLSessionTaskDelegate {
    func urlSession(_ session: URLSession, task: URLSessionTask,
                    willPerformHTTPRedirection response: HTTPURLResponse,
                    newRequest request: URLRequest, completionHandler: @escaping (URLRequest?) -> Void) {
        completionHandler(nil)
    }
}
enum Portal {
    enum Problem: LocalizedError {
        case login, expired, unavailable
        var errorDescription: String? {
            switch self {
            case .login: return "Check your registration number and password."
            case .expired: return "Session expired. Sign in again to refresh."
            case .unavailable: return "University records are unavailable. Try again later."
            }
        }
    }
    private static let client = URLSession(configuration: .ephemeral, delegate: NoRedirect(), delegateQueue: nil)
    private static func request<T>(_ path: String, token: String = "", login: [String:String]? = nil) async throws -> T {
        guard let url = URL(string: "https://progres.mesrs.dz/api/" + path) else { throw Problem.unavailable }
        var r = URLRequest(url: url, cachePolicy: .reloadIgnoringLocalCacheData, timeoutInterval: 15)
        r.httpShouldHandleCookies = false
        r.setValue("application/json", forHTTPHeaderField: "Accept")
        if let login {
            r.httpMethod = "POST"
            r.setValue("application/json", forHTTPHeaderField: "Content-Type")
            r.httpBody = try JSONEncoder().encode(login)
        } else {
            r.setValue(token, forHTTPHeaderField: "Authorization")
        }
        let (data, response) = try await client.data(for: r)
        let code = (response as? HTTPURLResponse)?.statusCode ?? 0
        if code == 401 || code == 403 { throw login == nil ? Problem.expired : Problem.login }
        guard (200...299).contains(code), let result = try JSONSerialization.jsonObject(with: data) as? T else { throw Problem.unavailable }
        return result
    }
    static func signIn(_ user: String, _ password: String) async throws -> (Session, Semester) {
        let auth: Row = try await request("authentication/v1/", login: ["username":user,"password":password])
        let key = auth.pick("token"), uuid = auth.pick("uuid")
        guard !key.isEmpty, uuid.range(of:"^[a-zA-Z0-9_-]{1,128}$",options:.regularExpression) != nil else { throw Problem.login }
        let rows: [Row] = try await request("infos/bac/\(uuid)/dias",token:key)
        let cards = rows.filter { (Int($0.pick("id")) ?? 0) > 0 }.sorted {
            (Int($0.pick("anneeAcademiqueId")) ?? 0, $0.pick("anneeAcademiqueCode")) >
            (Int($1.pick("anneeAcademiqueId")) ?? 0, $1.pick("anneeAcademiqueCode"))
        }
        guard let c = cards.first else { throw Problem.unavailable }
        let session = Session(offer:c.pick("ouvertureOffreFormationId"),level:c.pick("niveauId"),yearID:c.pick("anneeAcademiqueId"),token:key,uuid:uuid,enrollment:c.pick("id"),years:cards.map { Session.Year(id:$0.pick("id"),label:$0.pick("anneeAcademiqueCode")) })
        let person = c.merging(auth) { a,_ in a }
        let parts = [person.pick("individuPrenomLatin","prenomLatin","prenom","firstName","individuPrenomArabe"),person.pick("individuNomLatin","nomLatin","nom","lastName","individuNomArabe")]
        let name = parts.filter{ !$0.isEmpty }.joined(separator:" ")
        var profile = Semester(name:name.isEmpty ? "Student" : name,school:c.pick("llEtablissementLatin","llEtablissementArabe"),program:c.pick("ofLlFiliere","ofLlFiliereArabe"),year:c.pick("anneeAcademiqueCode"),number:c.pick("studentNumber","numeroMatricule","matriculeEtudiant","matricule","Matricule","numeroInscription"))
        let reference = profile.number.uppercased().filter { !$0.isWhitespace && $0 != "-" }
        if reference.range(of:"^UN[0-9]{4}(19|20)[0-9]{14}$",options:.regularExpression) != nil {
            profile.number = String(reference.suffix(12))
        }
        profile.first = parts[0]; profile.last = parts[1]
        let arabicParts = [person.pick("individuPrenomArabe","prenomArabe"),person.pick("individuNomArabe","nomArabe")]
        profile.firstAr = arabicParts[0]; profile.lastAr = arabicParts[1]
        profile.nameAr = arabicParts.joined(separator:" ").trimmingCharacters(in:.whitespaces)
        profile.schoolAr = c.pick("llEtablissementArabe")
        profile.programAr = c.pick("ofLlFiliereArabe")
        profile.services?["years"] = cards.map { Entry($0.pick("anneeAcademiqueCode"), $0.pick("ofLlFiliere","ofLlFiliereArabe"), $0.pick("niveauLibelleCourtLt")) }
        profile.portrait = imageData(person.pick("photo","photoEtudiant","photoBase64"))
        return (session,profile)
    }
    static func records(_ s: Session, _ kind: Int) async throws -> [Entry] {
        let paths = ["planningSession/dia/\(s.enrollment)/noteExamens","controleContinue/dia/\(s.enrollment)/notesCC","seanceEmploi/inscription/\(s.enrollment)"]
        let rows: [Row] = try await request("infos/"+paths[kind],token:s.token)
        return rows.compactMap { r in
            guard ["",s.enrollment].contains(r.pick("id_dia")), !r.course.isEmpty else { return nil }
            if kind == 2 {
                let detail = [r.pick("jourLibelleFr","jourLibelleAr"),r.pick("refLieuDesignation"),r.pick("groupe")].filter{ !$0.isEmpty }.joined(separator:" · ")
                return Entry(r.course, detail, String(r.pick("plageHoraireHeureDebut").prefix(5)))
            }
            return Entry(r.course,r.pick("llPeriode","periodeLibelleFr","libellePeriode","periodeLibelleAr"),r.pick(kind == 0 ? "noteExamen" : "note"))
        }
    }
    static func transcripts(_ s: Session) async throws -> [Entry] {
        var result = [Entry]()
        var hasResponse = false
        for item in s.years {
            let id = item.id, year = item.label
            guard let terms: [Row] = try? await request("infos/bac/\(s.uuid)/dias/\(id)/periode/bilans",token:s.token) else { continue }
            hasResponse = true
            for t in terms where ["",id].contains(t.pick("id_dia")) {
                let label = year + " · " + t.pick("periodeLibelleFr","periodeLibelleLongLt","llPeriode","periodeLibelleAr")
                result.append(Entry(label,"Semester average",t.pick("moyenneSemestre","moyenne")))
                for unit in (t["bilanUes"] as? [Row]) ?? [t] {
                    for c in (unit["bilanMcs"] as? [Row]) ?? [] {
                        var row = Entry(c.course,label,c.pick("moyenneGenerale","moyenne"))
                        row.weight = Double(c.pick("coefficient"))
                        result.append(row)
                    }
                }
            }
        }
        guard hasResponse else { throw Problem.unavailable }
        return result
    }
}

import UIKit
import ImageIO

extension Portal {
    static func examDate(_ raw:String,_ time:String) -> Date? {
        guard let zone = TimeZone(identifier:"Africa/Algiers") else { return nil }
        let f = DateFormatter()
        f.locale = Locale(identifier:"en_US_POSIX")
        f.timeZone = zone
        var day = String(raw.prefix(10))
        if let n = Double(raw), raw.count >= 10 {
            f.dateFormat = "yyyy-MM-dd"
            day = f.string(from:Date(timeIntervalSince1970:n > 1e11 ? n/1000 : n))
        }
        if time.isEmpty { return raw.contains("T") ? ISO8601DateFormatter().date(from:raw) : nil }
        for format in ["yyyy-MM-dd","dd/MM/yyyy","dd-MM-yyyy","yyyy/MM/dd"] {
            f.dateFormat = format + " H:mm"
            if let date = f.date(from:day+" "+time.split(separator:":").prefix(2).joined(separator:":")) { return date }
        }
        return nil
    }
    static func extra(_ s:Session,_ key:String) async throws -> [Entry] {
        let bac = "bac/\(s.uuid)/"
        let path:String
        switch key {
        case "groups": path = "dia/\(s.enrollment)/groups"
        case "dates","courses":
            guard Int(s.offer) != nil, Int(s.level) != nil else { throw Problem.unavailable }
            let part = s.offer+"/niveau/"+s.level
            path = key == "dates" ? "Examens/"+part+"/examens" : "offreFormation/"+part+"/Coefficients"
        case "debts": path = "dettes/"+s.uuid
        case "housing": path = bac+"demandesHebregement"
        case "transport": path = "demandeTransport/"+s.uuid+"/"+s.enrollment
        case "absence": path = "controleContinue/dia/"+s.enrollment+"/notesCC"
        case "leave":
            guard Int(s.yearID) != nil else { throw Problem.unavailable }
            path = bac+"anneeAcademique/"+s.yearID+"/congeacademique"
        default: throw Problem.unavailable
        }
        let rows:[Row] = try await request("infos/"+path,token:s.token)
        var output:[Entry] = []
        for r in rows where ["",s.enrollment].contains(r.pick("id_dia","dossierInscriptionId","diaId")) {
            let period = r.pick("periodeLibelleFr","llPeriode","libellePeriode","periodeLibelleAr")
            switch key {
            case "groups": output.append(Entry(r.pick("nomGroupePedagogique"),r.pick("periodeLibelleLongLt","periodeLibelleLongAr"),r.pick("nomSection")))
            case "dates":
                let day = r.pick("dateExamen"), time = r.pick("heureDebut")
                var row = Entry(r.course,day,String(time.prefix(5)))
                row.date = examDate(day,time)
                output.append(row)
            case "courses":
                var row = Entry(r.course,period,"")
                row.weight = Double(r.pick("coefficient","mcCoefficient"))
                let e = Double(r.pick("coefficientExamen")) ?? 0
                let a = Double(r.pick("coefficientControleContinu")) ?? 0
                let m = Double(r.pick("coefficientControleIntermediaire")) ?? 0
                if e+a > 0 && m == 0 { row.fraction = e/(e+a) }
                output.append(row)
            case "absence":
                if ["1","true"].contains(r.pick("absent")) { output.append(Entry(r.course,period,r.pick("dateEvaluation"))) }
            case "debts":
                for item in (r["dette"] as? [Row]) ?? [] {
                    output.append(Entry(item.pick("mcFr","mcAr"),r.pick("annee"),item.pick("md","m")))
                }
            case "housing": output.append(Entry(r.pick("llResidanceLatin","llResidanceArabe"),r.pick("llDouLatin","llDouArabe"),""))
            case "transport":
                if let paid = r["transportPayed"] as? Bool { output.append(Entry("Transport","",paid ? "✓" : "—")) }
            default: output.append(Entry(r.pick("libelleSituation","resultat"),r.pick("dateDebutAccordee"),r.pick("dateFinAccordee")))
            }
        }
        if key == "dates" { output.sort { ($0.date ?? .distantFuture) < ($1.date ?? .distantFuture) } }
        return output.filter { !$0.title.isEmpty }
    }
    private static func imageData(_ input:String) -> Data? {
        let payload = input.components(separatedBy:",").last ?? ""
        guard payload.count < 12000000, !payload.isEmpty else { return nil }
        return normalized(Data(base64Encoded:payload,options:.ignoreUnknownCharacters))
    }
    private static func normalized(_ data:Data?) -> Data? {
        guard let data, data.count <= 8388608,
              let source = CGImageSourceCreateWithData(data as CFData,nil) else { return nil }
        let options:[CFString:Any] = [kCGImageSourceThumbnailMaxPixelSize:512,
                                      kCGImageSourceCreateThumbnailFromImageAlways:true,
                                      kCGImageSourceCreateThumbnailWithTransform:true]
        guard let cg = CGImageSourceCreateThumbnailAtIndex(source,0,options as CFDictionary) else { return nil }
        return UIImage(cgImage:cg).jpegData(compressionQuality:0.88)
    }
    static func photo(_ s:Session) async throws -> Data? {
        guard let url = URL(string:"https://api-webetu.mesrs.dz/api/infos/image/"+s.uuid) else { return nil }
        var req = URLRequest(url:url,timeoutInterval:10)
        req.httpShouldHandleCookies = false
        req.setValue(s.token,forHTTPHeaderField:"Authorization")
        req.setValue("application/json, text/plain, image/*",forHTTPHeaderField:"Accept")
        let (bytes,response) = try await client.data(for:req)
        guard (response as? HTTPURLResponse)?.statusCode == 200,bytes.count <= 12000000 else { return nil }
        if let img = normalized(bytes) { return img }
        if let row = try? JSONSerialization.jsonObject(with:bytes) as? Row { return imageData(row.pick("photo","image","data","base64")) }
        return imageData((try? JSONDecoder().decode(String.self,from:bytes)) ?? String(decoding:bytes,as:UTF8.self))
    }
}
