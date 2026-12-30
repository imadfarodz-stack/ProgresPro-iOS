import SwiftUI
import Charts
import LocalAuthentication

func label(_ key:String) -> String {
    switch key {
    case "language": return tr("Language","اللغة")
    case "appearance": return tr("Appearance","المظهر")
    case "lock": return tr("Device lock","قفل الجهاز")
    case "widget": return tr("Marks widget","أداة العلامات")
    case "campus": return tr("Campus services","الخدمات الجامعية")
    case "card": return tr("Student card","بطاقة الطالب")
    case "schedule": return tr("Weekly timetable","جدول التوقيت")
    case "compare": return tr("Compare semesters","مقارنة السداسيات")
    case "feedback": return tr("Feedback","أرسل ملاحظاتك")
    case "refresh": return tr("Refresh timetable","تحديث الجدول")
    case "profile": return tr("Profile","الملف الشخصي")
    case "archive": return tr("Academic transcripts","كشوف النقاط")
    case "groups": return tr("My group","فوجي")
    case "dates": return tr("Exam timetable","جدول الامتحانات")
    case "calculator": return tr("Grade calculator","حاسبة المعدل")
    case "rewind": return tr("Semester rewind","حصيلة السداسي")
    case "courses": return tr("Courses","المواد")
    case "other": return tr("Student services","خدمات الطالب")
    case "skins": return tr("Cap styles","أنماط القبعة")
    case "settings": return tr("Settings","الإعدادات")
    case "about": return tr("About Progres Pro","حول التطبيق")
    case "alerts": return tr("Phone notifications","إشعارات الهاتف")
    case "quick": return tr("Home shortcuts","اختصارات الرئيسية")
    case "years": return tr("Enrollments","التسجيلات")
    case "absence": return tr("Absences","الغيابات")
    case "debts": return tr("Debts","الديون")
    case "housing": return tr("Residence","الإقامة")
    case "leave": return tr("Academic leave","العطلة الأكاديمية")
    case "transport": return tr("Transport","النقل")
    default: return tr("Mark details","تفاصيل العلامة")
    }
}
func symbol(_ key:String) -> String {
    ["language":"globe","appearance":"sun.max","lock":"faceid","widget":"square.grid.2x2",
     "campus":"building.columns","card":"person.text.rectangle","schedule":"calendar",
     "compare":"chart.bar","feedback":"pencil","profile":"person.circle","archive":"folder","groups":"person.2","dates":"calendar","calculator":"function",
     "rewind":"chart.bar","courses":"book","other":"square.grid.2x2","skins":"graduationcap","settings":"gear",
     "refresh":"arrow.counterclockwise","alerts":"bell","quick":"house","about":"info.circle","absence":"exclamationmark.circle"][key] ?? "doc"
}
struct Rows:View {
    let rows:[Entry]
    var action:((Entry)->Void)? = nil
    var body:some View {
        LazyVStack(spacing:0) {
            if rows.isEmpty { Text(tr("No records available","لا توجد بيانات")).foregroundStyle(.secondary).padding() }
            ForEach(rows) { row in
                Group {
                    HStack {
                        if row.detail != "Semester average" { CourseIcon(name:row.title) }
                        VStack(alignment:.leading,spacing:4) {
                            Text(row.title == "Transport" ? label("transport") : row.title).font(face(16,600))
                            Text(row.detail == "Semester average" ? tr("Semester average","معدل السداسي") : row.detail).font(.footnote).foregroundStyle(.secondary)
                        }
                        Spacer()
                        Text(row.value.isEmpty ? "—" : row.value).font(face(17,600)).monospacedDigit()
                            .foregroundStyle(row.score.map { $0 < 10 } == true && action != nil ? Color.red : Color.primary)
                    }.padding(.vertical,14).contentShape(Rectangle())
                }.onTapGesture { action?(row) }
                Divider()
            }
        }.padding(.horizontal,15).overlay(RoundedRectangle(cornerRadius:20).stroke(rule).allowsHitTesting(false))
    }
}
struct ExamPreview:View {
    let entry:Entry
    let date:Date
    var body:some View {
        TimelineView(.periodic(from:.now,by:60)) { clock in
            let minutes = max(0,Int(date.timeIntervalSince(clock.date)/60))
            let days = minutes/1440
            let hours = minutes/60%24
            VStack(alignment:.leading,spacing:6) {
                Text(tr("Next exam","الامتحان القادم")).font(face(14,600))
                if days > 0 {
                    Text("\(days)"+tr("d ","يوم ")+"\(hours)"+tr("h","س")).font(face(39,600))
                } else {
                    Text(date,style:.timer).font(face(38,600)).monospacedDigit()
                }
                Text(entry.title).font(face(18,600))
                Text(date,format:.dateTime.weekday().day().month().year().hour().minute()).font(face(14))
            }.frame(maxWidth:.infinity,alignment:.leading).padding(18).foregroundStyle(deep).background(mint,in:RoundedRectangle(cornerRadius:22))
        }
    }
}
struct ServiceView:View {
    @EnvironmentObject var store:Store
    let d:Semester
    let key:String
    @AppStorage("lead") var lead = 0
    @State private var year = ""
    var body:some View {
        ScrollView {
            VStack(spacing:15) {
                if key == "archive" {
                    let years = Array(Set(d.archive.map { String(($0.detail == "Semester average" ? $0.title : $0.detail).prefix(9)) })).sorted(by:>)
                    if years.count > 1 {
                        Picker(tr("Year","السنة"),selection:$year) {
                            Text(tr("All years","كل السنوات")).tag("")
                            ForEach(years,id:\.self) { Text($0).tag($0) }
                        }
                    }
                    Rows(rows:d.archive.filter { year.isEmpty || $0.title.hasPrefix(year) || $0.detail.hasPrefix(year) })
                } else if key == "courses" {
                    Rows(rows:d.listed(false).map { row in
                        let weight = d.rows("courses").first(where:{ $0.title == row.title })?.weight
                        return Entry(row.title,row.detail,weight.map { "× "+$0.formatted() } ?? "")
                    })
                } else {
                    let rows = (store.data ?? d).rows(key)
                    if key == "dates" {
                        if let next = rows.first(where:{ ($0.date ?? .distantPast) > Date() }),let when = next.date {
                            ExamPreview(entry:next,date:when)
                        }
                        Text(tr("Remind me before each exam","ذكّرني قبل كل امتحان"))
                        Segments(items:[tr("Off","إيقاف"),tr("1 hour","ساعة"),tr("3 hours","٣ ساعات"),tr("1 day","يوم")],
                                 selection:Binding(get:{ [0,60,180,1440].firstIndex(of:lead) ?? 0 },
                                                   set:{ n in Task { await store.setLead([0,60,180,1440][n]) } }))
                        Text(tr("All exam dates","كل مواعيد الامتحانات")).font(face(14)).foregroundStyle(muted).frame(maxWidth:.infinity,alignment:.leading)
                    }
                    Rows(rows:rows)
                }
            }.padding()
        }.task(id:key) {
            while store.busy && !Task.isCancelled { try? await Task.sleep(for:.milliseconds(350)) }
            if !Task.isCancelled { await store.service(key) }
        }
    }
}
struct SkinsView:View {
    @AppStorage("skin") private var skin = 0
    let done:()->Void
    var body:some View {
        ScrollView {
            LazyVGrid(columns:[GridItem(.flexible(),spacing:10),GridItem(.flexible())],spacing:10) {
                ForEach(Skins.fabric.indices,id:\.self) { i in
                    Button {
                        skin = i
                        done()
                    } label: {
                        VStack(spacing:3) {
                            CapArt(pose:HatPose(),style:i).frame(height:94)
                            HStack(spacing:5) {
                                if i == skin { Image(systemName:"checkmark").foregroundStyle(emerald) }
                                Text(Skins.names[i]).font(face(15,600))
                            }
                        }.padding(.top,4).padding(.bottom,12).frame(maxWidth:.infinity)
                            .background(i == skin ? Color.pair(0xe4f1eb,0x20362e) : soft,in:RoundedRectangle(cornerRadius:21))
                            .overlay(RoundedRectangle(cornerRadius:21).stroke(i == skin ? emerald : Color.clear))
                    }.buttonStyle(.plain).accessibilityAddTraits(i == skin ? .isSelected : [])
                }
            }.padding(.horizontal,20).padding(.vertical,8)
        }
    }
}
struct LockSwitch:View {
    @AppStorage("lock") private var lock = true
    @State private var denied = false
    var body:some View {
        Toggle(isOn:Binding(get:{lock},set:{ newValue in
            Task {
                if newValue { lock = true }
                else if (try? await LAContext().evaluatePolicy(.deviceOwnerAuthentication,localizedReason:tr("Disable app lock","إيقاف قفل التطبيق"))) == true { lock = false }
                else { denied = true }
            }
        })) {
            HStack(spacing:12) {
                Image(systemName:"faceid").frame(width:33,height:33).background(soft,in:RoundedRectangle(cornerRadius:10))
                Text(label("lock")).font(face(16))
            }
        }.tint(.green).frame(minHeight:53)
        .alert(tr("Authentication cancelled.","تم إلغاء التحقق."),isPresented:$denied) { Button(tr("OK","حسنًا"),role:.cancel) {} }
    }
}
struct Preferences:View {
    let key:String
    @EnvironmentObject var store:Store
    @AppStorage("quick") var quick = "archive,groups,absence,calculator"
    @AppStorage("interval") var interval = 60
    var body:some View {
        Form {
            if key == "alerts" {
                Section {
                    Toggle(tr("Mark alerts","إشعارات العلامات"),isOn:Binding(get:{store.alerts},set:{ on in Task { await store.toggleAlerts(on) } }))
                    if store.alerts {
                        Picker(tr("Check interval","فترة التحقق"),selection:$interval) {
                            ForEach([15,30,60,180],id:\.self) { Text("\($0) "+tr("min","دقيقة")).tag($0) }
                        }.onChange(of:interval) { _,_ in Alerts.schedule() }
                    }
                    if !store.message.isEmpty { Text(store.message).font(.footnote) }
                } footer: {
                    Text(tr("Alerts keep your university session in Keychain. iOS decides when checks run.","تُحفظ جلسة الجامعة في سلسلة المفاتيح للإشعارات. يحدّد النظام وقت التحقق."))
                }
            } else if key == "quick" {
                ForEach(["archive","groups","absence","calculator","dates","rewind","courses","skins"],id:\.self) { id in
                    Toggle(label(id),isOn:Binding(get:{ quick.split(separator:",").contains(Substring(id)) },set:{ on in
                        var list = quick.split(separator:",").map(String.init).filter { $0 != id }
                        if on { list.append(id) }
                        quick = list.joined(separator:",")
                    }))
                }
            } else {
                Text("Progres Pro · 4.7.8 iOS")
                Link(tr("Developed by @imad.aep","تطوير @imad.aep"),destination:URL(string:"https://www.instagram.com/imad.aep/")!)
                Link(tr("Send feedback","إرسال ملاحظات"),destination:URL(string:"mailto:imadfarodz@gmail.com")!)
                Text(tr("Independent client. Sign-in goes to the university. Saved records stay on this device. Signing out removes the local copy.","تطبيق مستقل. تسجيل الدخول عبر الجامعة. تبقى السجلات على جهازك وتُحذف عند تسجيل الخروج."))
                Text(tr("The card is a personal copy. Use your university card for identification.","البطاقة نسخة شخصية. استخدم بطاقة الجامعة لإثبات الهوية."))
                Button(tr("Remove saved records and sign out","حذف البيانات وتسجيل الخروج"),role:.destructive) { store.logout() }
            }
        }.tint(.green)
    }
}
struct Calculator:View {
    let d:Semester
    let initial:String?
    @State private var course = ""
    @State private var targetMode = 0
    @State private var exam = 10.0
    @State private var cc = 10.0
    @State private var weight = 0.6
    @State private var goal = 10.0
    var names:[String] { Array(Set(d.listed(false).map(\.title))).sorted() }
    private var result:String {
        if targetMode == 1 { return String(format:"%.2f / 20",exam*weight+cc*(1-weight)) }
        if weight == 0 { return cc >= goal ? tr("Target reached","تم بلوغ الهدف") : tr("Target out of reach","الهدف غير ممكن") }
        let needed = max(0,(goal-cc*(1-weight))/weight)
        if needed > 20.0000001 { return tr("Target out of reach","الهدف غير ممكن") }
        return String(format:"%.2f / 20",ceil(needed*100-0.0000001)/100)
    }
    func load(_ name:String) {
        exam = d.exams.first { $0.title == name }?.score ?? 10
        cc = d.assessments.first { $0.title == name }?.score ?? 10
        weight = d.rows("courses").first { $0.title == name }?.fraction ?? 0.6
    }
    private func slider(_ name:String,_ value:Binding<Double>,_ percent:Bool = false) -> some View {
        VStack {
            HStack {
                Text(name)
                Spacer()
                Text(percent ? String(format:"%.0f%%",value.wrappedValue*100) : String(format:"%.2f",value.wrappedValue)).monospacedDigit().font(face(15,600)).padding(8).background(tileColor,in:RoundedRectangle(cornerRadius:12))
            }
            Slider(value:value,in:0...(percent ? 1.0 : 20.0),step:percent ? 0.01 : 0.25)
        }
    }
    var body:some View {
        ScrollView {
            VStack(spacing:14) {
                Segments(items:[tr("Exam target","الهدف"),tr("Final average","المعدل")],selection:$targetMode)
                VStack(alignment:.leading,spacing:7) {
                    Text(targetMode == 0 ? tr("Minimum exam mark","أدنى علامة امتحان") : tr("Final average","المعدل النهائي"))
                        .font(face(15,600)).foregroundStyle(Color(hex:0x09694f))
                    Text(result).font(face(36,600)).monospacedDigit().minimumScaleFactor(0.55).lineLimit(1)
                    if targetMode == 0 {
                        Text(tr("For a final average of ","للحصول على معدل ")+String(format:"%.2f / 20",goal)).font(face(14))
                    }
                }.frame(maxWidth:.infinity,alignment:.leading).padding(17).foregroundStyle(pine)
                    .background(Color(hex:0xe4f1eb),in:RoundedRectangle(cornerRadius:22))
                if targetMode == 0 { slider(tr("Target average","المعدل المطلوب"),$goal) }
                else { slider(tr("Exam mark","علامة الامتحان"),$exam) }
                slider(tr("Assessment mark","علامة التقييم"),$cc)
                slider(tr("Exam weight","نسبة الامتحان"),$weight,true)
                Text(tr("Use your course’s actual weights. The rest of the grade is the assessment.","استخدم النسبة المعتمدة للمادة. النسبة المتبقية للتقييم المستمر.")).font(face(13,400)).foregroundStyle(muted)
                Picker(tr("Course","المادة"),selection:$course) {
                    Text(tr("Custom","مخصص")).tag("")
                    ForEach(names,id:\.self) { Text($0).tag($0) }
                }.onChange(of:course) { _,v in load(v) }
            }.padding()
        }.onAppear { course = initial ?? names.first ?? "" }
    }
}
struct Rewind:View {
    let d:Semester
    @State private var term = ""
    @State var tab = 0
    var terms:[Entry] { d.archive.filter { $0.detail == "Semester average" } }
    var body:some View {
        ScrollView {
            if terms.isEmpty { Rows(rows:[]) }
            else {
                let key = term.isEmpty ? terms[0].title : term
                let rows = d.archive.filter { $0.detail == key && $0.score != nil }.sorted { ($0.score ?? 0) > ($1.score ?? 0) }
                Picker("",selection:Binding(get:{key},set:{term = $0})) {
                    ForEach(terms) { Text($0.title).tag($0.title) }
                }
                Segments(items:[tr("Summary","ملخص"),label("courses"),tr("Progress","التقدم")],selection:$tab)
                if tab == 0 {
                    let score = terms.first { $0.title == key }?.score
                    VStack(spacing:14) {
                        Text(tr("Semester average","معدل السداسي"))
                        SemesterGauge(score:score)
                        Text("\(rows.filter { ($0.score ?? 0) >= 10 }.count) / \(rows.count) "+tr("at least 10","بعلامة ١٠ أو أكثر"))
                    }.frame(maxWidth:.infinity).padding().foregroundStyle(pine).background(mint,in:RoundedRectangle(cornerRadius:24))
                    Text(tr("Highest mark","أعلى علامة")).font(face(14)).foregroundStyle(muted).frame(maxWidth:.infinity,alignment:.leading)
                    Rows(rows:Array(rows.prefix(1)))
                } else if tab == 1 { Rows(rows:rows) }
                else {
                    Chart(Array(terms.reversed())) { row in
                        if let value = row.score { BarMark(x:.value("Term",row.title),y:.value("Average",value)).foregroundStyle(emerald) }
                    }.chartYScale(domain:0...20).frame(height:210).padding()
                }
            }
        }.padding()
    }
}

private struct SemesterGauge:View {
    let score:Double?
    @State private var ready = false
    @Environment(\.accessibilityReduceMotion) var reduce
    var body:some View {
        let value = min(1,max(0,(score ?? 0)/20))
        ZStack {
            Circle().trim(from:0,to:0.69).stroke(deep.opacity(0.18),style:StrokeStyle(lineWidth:9,lineCap:.round))
                .rotationEffect(.degrees(146))
            Circle().trim(from:0,to:ready ? CGFloat(value*0.69) : 0)
                .stroke(deep,style:StrokeStyle(lineWidth:9,lineCap:.round)).rotationEffect(.degrees(146))
            Text(score.map { String(format:"%.2f",$0) } ?? "—").font(face(36,600)).monospacedDigit()
        }.frame(width:174,height:174).padding(.bottom,-30)
        .onAppear { withAnimation(reduce ? nil : .easeOut(duration:0.65)) { ready = true } }
    }
}
