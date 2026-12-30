import SwiftUI

enum Page:String,CaseIterable {
    case home,marks,card,schedule,more
    var title:String {
        switch self {
        case .home: return tr("Home","الرئيسية")
        case .marks: return tr("Marks","العلامات")
        case .card: return tr("Card","البطاقة")
        case .schedule: return tr("Schedule","الجدول")
        case .more: return tr("More","المزيد")
        }
    }
    var icon:String {
        switch self {
        case .home: return "house"
        case .marks: return "chart.bar"
        case .card: return "person.text.rectangle"
        case .schedule: return "calendar"
        case .more: return "square.grid.2x2"
        }
    }
}
struct Destination:Identifiable {
    let id:String
}
struct Dashboard:View {
    let d:Semester
    var landing = false
    @EnvironmentObject var store:Store
    @Environment(\.accessibilityReduceMotion) var reduce
    @AppStorage("arabic") var ar = false
    @AppStorage("dark") var dark = false
    @AppStorage("quick") var quick = "archive,groups,absence,calculator"
    @Namespace var pill
    @State var page:Page = Page(rawValue:previewPage) ?? .home
    @State private var mode = 1
    @State private var zoom:CardZoom?
    @State private var refreshing = false
    @State private var transition:AnyTransition = .opacity
    @State private var weekday = -1
    @AppStorage("skin") var skin = 0
    @Environment(\.openURL) private var openURL
    @State var confirm = false
    @State var sheet:Destination?
    var name:String { ar && d.nameAr?.isEmpty == false ? d.nameAr ?? d.name : d.name }
    var program:String { ar && d.programAr?.isEmpty == false ? d.programAr ?? d.program : d.program }
    func open(_ id:String) { sheet = Destination(id:id) }
    var body:some View {
        VStack(spacing:0) {
            if !store.message.isEmpty {
                Button { store.message = "" } label: { Text(store.message).font(.footnote).padding(6) }
            }
            ScrollView {
                VStack(spacing:14) {
                    switch page {
                    case .home: home
                    case .marks: marks
                    case .card: StudentCard(d:d,zoom:$zoom)
                    case .schedule: schedule
                    case .more: more
                    }
                }.padding(.horizontal,22).padding(.vertical,15)
            }.refreshable { await refresh() }
            .background(paper).id(page).transition(transition)
            .clipped()
            navigation
        }
        .background(paper).foregroundStyle(ink)
        .overlay {
            if let zoom { EnlargedCard(card:zoom) { self.zoom = nil } }
        }
        .sheet(item:$sheet,onDismiss:{selected = nil}) { place in
            VStack(spacing:0) {
                HStack {
                    Text(label(place.id)).font(face(23,600)).tracking(ar ? 0 : -0.8)
                    Spacer()
                    Button { sheet = nil } label: {
                        Image(systemName:"xmark").font(.system(size:16,weight:.medium)).foregroundStyle(ink)
                            .frame(width:39,height:39).background(tileColor,in:Circle())
                    }.accessibilityLabel(tr("Close","إغلاق"))
                }.padding(.horizontal,20).padding(.top,22).padding(.bottom,10)
                NavigationStack {
                Group {
                    switch place.id {
                    case "profile":
                        ScrollView {
                            VStack(spacing:18) {
                                portrait.scaleEffect(1.4).padding(.top,14)
                                Text(name).font(face(22,600))
                                VStack(spacing:12) {
                                    LabeledContent(tr("University","الجامعة"),value:ar ? (d.schoolAr ?? d.school) : d.school)
                                    Divider()
                                    LabeledContent(tr("Program","الشعبة"),value:program)
                                    Divider()
                                    LabeledContent(tr("Academic year","السنة الجامعية"),value:d.year)
                                }.padding(17).overlay(RoundedRectangle(cornerRadius:22).stroke(rule))
                                Button { sheet = nil; go(.card) } label: {
                                    Label(label("card"),systemImage:Page.card.icon).frame(maxWidth:.infinity,minHeight:52).background(soft,in:Capsule())
                                }
                                signOut
                            }.padding(.horizontal,20)
                        }
                    case "detail":
                        if let row = selected {
                            VStack(spacing:24) {
                                Text(row.title).font(.title2.bold())
                                Text(row.detail)
                                Text(row.value + " / 20").font(.largeTitle.bold()).foregroundStyle(emerald)
                            }
                        }
                    case "calculator": Calculator(d:d,initial:selected?.title)
                    case "rewind": Rewind(d:d)
                    case "compare": Rewind(d:d,tab:2)
                    case "language","appearance":
                        VStack(spacing:8) {
                            if place.id == "language" {
                                choice("English",checked:!ar) { ar = false }
                                choice("العربية",checked:ar) { ar = true }
                            } else {
                                choice(tr("Light","فاتح"),checked:!dark) { dark = false }
                                choice(tr("Dark","داكن"),checked:dark) { dark = true }
                            }
                            Spacer()
                        }.padding(.horizontal,20)
                    case "widget":
                        VStack(alignment:.leading,spacing:20) {
                            VStack(alignment:.leading,spacing:5) {
                                Text(tr("Released marks","العلامات المنشورة")).font(face(15,600))
                                Text("\(d.count)").font(face(44,600))
                            }.padding(20).frame(maxWidth:.infinity,alignment:.leading).foregroundStyle(deep).background(mint,in:RoundedRectangle(cornerRadius:24))
                            Text(tr("Add the Progres Pro widget from the iPhone Home Screen to see your released marks count.","أضف أداة بروغرس برو من الشاشة الرئيسية لعرض عدد العلامات المنشورة."))
                            Spacer()
                        }.padding(22)
                    case "skins": SkinsView { sheet = nil }
                    case "alerts","quick","about": Preferences(key:place.id)
                    case "other","campus":
                        List {
                            ForEach(place.id == "campus" ? ["housing","transport"] : ["years","groups","dates","courses","archive","absence","debts","leave","housing","transport"],id:\.self) { key in
                                NavigationLink(label(key)) { ServiceView(d:store.data ?? d,key:key).navigationTitle(label(key)).toolbar(.visible,for:.navigationBar) }
                            }
                        }
                    default: ServiceView(d:store.data ?? d,key:place.id)
                    }
                }.toolbar(.hidden,for:.navigationBar)
                }.frame(maxHeight:.infinity)
            }.environmentObject(store).background(paper).presentationBackground(paper)
            .presentationDetents([.fraction(place.id == "skins" ? 0.83 : 0.65),.large]).presentationDragIndicator(.visible)
            .presentationCornerRadius(30)
        }
        .confirmationDialog(tr("Sign out and remove saved records?","تسجيل الخروج وحذف البيانات المحفوظة؟"),isPresented:$confirm,titleVisibility:.visible) {
            Button(tr("Sign out","تسجيل الخروج"),role:.destructive) { store.logout() }
        }
        .onChange(of:ar) { _,_ in if !store.preview { Snapshot.publish(d) } }
        .onAppear {
            if store.preview && previewPage == "assessment" { page = .marks; mode = 2 }
            if store.preview && ["rewind","calculator","skins","dates","archive","profile"].contains(previewPage) {
                if ["rewind","calculator","archive"].contains(previewPage) { page = .more }
                if previewPage == "dates" { page = .schedule }
                open(previewPage)
            }
            if store.preview && previewPage == "expanded" { page = .card }
        }
    }
    @State private var selected:Entry?
    private var signOut:some View {
        Button(tr("Sign out","تسجيل الخروج"),role:.destructive) {
            if sheet != nil {
                sheet = nil
                Task { try? await Task.sleep(for:.milliseconds(420)); confirm = true }
            } else { confirm = true }
        }.font(face(17,600)).frame(maxWidth:.infinity,minHeight:54)
            .background(Color.red.opacity(0.07),in:RoundedRectangle(cornerRadius:19))
    }
    private func go(_ next:Page,fromBottom:Bool = false) {
        guard next != page else { return }
        let list = Page.allCases
        let forward = (list.firstIndex(of:next) ?? 0) > (list.firstIndex(of:page) ?? 0)
        let rise = fromBottom && next == .marks
        transition = reduce ? .identity : .asymmetric(
            insertion:.move(edge:rise ? .bottom : forward ? .trailing : .leading),
            removal:rise ? .opacity : .move(edge:forward ? .leading : .trailing))
        withAnimation(reduce ? nil : .timingCurve(0.2,0.77,0.19,1,duration:rise ? 0.365 : 0.305)) { page = next }
    }
    @MainActor private func refresh() async {
        refreshing = true
        await store.refresh()
        refreshing = false
    }
    private var navigation:some View {
        GeometryReader { g in
            let active = g.size.width*0.37
            HStack(spacing:0) {
                ForEach(Page.allCases,id:\.self) { tab in
                    Button { go(tab) } label: {
                        HStack(spacing:7) {
                            Image(systemName:tab.icon).font(.system(size:21,weight:.medium))
                            if page == tab {
                                Text(tab.title).font(face(16,600)).lineLimit(1).minimumScaleFactor(0.64).transition(.opacity)
                            }
                        }.frame(width:tab == page ? active : (g.size.width-active)/4,height:54)
                            .foregroundStyle(page == tab ? deep : Color(hex:0xd6e7df))
                            .background { if page == tab { Capsule().fill(Color(hex:0xa9e6c9)).matchedGeometryEffect(id:"pill",in:pill) } }
                            .contentShape(Capsule())
                    }.buttonStyle(.plain).accessibilityLabel(tab.title).accessibilityAddTraits(page == tab ? .isSelected : [])
                }
            }.animation(reduce ? nil : .timingCurve(0.22,0.59,0.19,1,duration:0.345),value:page)
        }.frame(height:54).padding(6).background(pine,in:Capsule()).padding(.horizontal,10).padding(.vertical,5)
    }
    private func circle(_ icon:String,_ caption:String,_ action:@escaping ()->Void) -> some View {
        Button(action:action) {
            Image(systemName:icon).font(.system(size:20,weight:.medium)).frame(width:43,height:43).background(tileColor,in:Circle())
        }.buttonStyle(.plain).accessibilityLabel(caption)
    }
    private var theme:some View { circle(dark ? "sun.max" : "moon",tr("Switch appearance","تغيير المظهر")) { dark.toggle() } }
    private func heading(_ title:String) -> some View {
        Text(title).font(face(39,600)).tracking(ar ? 0 : -1.8).lineLimit(1).minimumScaleFactor(0.68).frame(maxWidth:.infinity,alignment:.leading)
    }
    private var greeting:String {
        switch Calendar.current.component(.hour,from:Date()) {
        case 5..<12: return tr("Good morning","صباح الخير")
        case 12..<18: return tr("Good afternoon","مساء الخير")
        default: return tr("Good evening","مساء الخير")
        }
    }
    private var portrait:some View {
        Group {
            if let photo = store.photo {
                Image(uiImage:photo).resizable().scaledToFill()
            } else {
                Text(name.split(separator:" ").prefix(2).map { String($0.prefix(1)) }.joined())
                    .font(face(17,600)).foregroundStyle(mint)
            }
        }.frame(width:45,height:45).background(deep).clipShape(Circle())
    }
    private var profile:some View {
        Button { open("profile") } label: {
            HStack(spacing:11) {
                portrait
                VStack(alignment:.leading,spacing:3) {
                    if page == .home { Text(greeting).font(face(14,400)).foregroundStyle(muted) }
                    HStack(spacing:5) {
                        Text(name).font(face(17,600)).lineLimit(1).minimumScaleFactor(0.72)
                        if page == .home { Image(systemName:"chevron.down").font(.caption2) }
                    }
                    if page == .more { Text(d.year).font(face(13)).foregroundStyle(muted) }
                }
                Spacer(minLength:0)
                if page == .more { Image(systemName:"chevron.forward").font(.caption) }
            }.contentShape(Rectangle())
        }.buttonStyle(.plain)
    }
    private func tile(_ cc:Bool) -> some View {
        Button {
            mode = cc ? 2 : 1
            go(.marks,fromBottom:true)
        } label: {
            VStack(alignment:.leading,spacing:4) {
                HStack {
                    Image(systemName:cc ? "pencil" : "graduationcap").font(.system(size:21))
                    Spacer()
                    Image(systemName:ar ? "arrow.up.left" : "arrow.up.right").font(.system(size:16))
                }.foregroundStyle(emerald).padding(.bottom,4)
                Text(cc ? tr("Assessment","التقييم المستمر") : tr("Exam grades","علامات الامتحانات")).font(face(18,600)).tracking(ar ? 0 : -0.5).lineLimit(1).minimumScaleFactor(0.69)
                Text("\((cc ? d.assessments : d.exams).filter{ !$0.value.isEmpty }.count) "+tr("released","منشورة")).font(face(14)).foregroundStyle(muted)
            }.padding(.horizontal,15).frame(maxWidth:.infinity,minHeight:101)
                .background(cc ? tileColor : Color.pair(0xe4f1eb,0x20362e),in:RoundedRectangle(cornerRadius:22))
        }.buttonStyle(.plain)
    }
    private var ticket:some View {
        let exams = d.exams.filter { !$0.value.isEmpty }.count
        let assignments = d.assessments.filter { !$0.value.isEmpty }.count
        return VStack(spacing:0) {
            HStack(spacing:0) {
                VStack(alignment:.leading,spacing:4) {
                    Text(tr("Released marks","العلامات المنشورة")).font(face(15,600)).frame(height:23)
                    Text("\(d.count)").font(.custom("ProgresInter-SemiBold",fixedSize:54)).frame(height:62).contentTransition(.numericText()).animation(reduce ? nil : .smooth(duration:0.4),value:d.count)
                    Text(program).font(face(12)).frame(height:19)
                }.lineLimit(1).minimumScaleFactor(0.68).padding(.leading,20)
                Spacer(minLength:0)
                GeometryReader { g in
                    Cap(spinning:refreshing,onHold:{ open("skins") }).capFrame("end").opacity(landing ? 0 : 1)
                }.containerRelativeFrame(.horizontal) { length,_ in min(181,max(111,(length-44)*0.44)) }
                .frame(height:131)
            }.frame(height:135)
            ZStack {
                GeometryReader { g in
                    Path { p in p.move(to:CGPoint(x:0,y:1));p.addLine(to:CGPoint(x:g.size.width,y:1)) }
                        .stroke(deep.opacity(0.32),style:StrokeStyle(lineWidth:1,dash:[3,2]))
                }
                GeometryReader { g in
                    Path { p in
                        p.addEllipse(in:CGRect(x:-8.5,y:-7.5,width:17,height:17))
                        p.addEllipse(in:CGRect(x:g.size.width-8.5,y:-7.5,width:17,height:17))
                    }.fill(paper)
                }
            }.frame(height:2)
            VStack(spacing:10) {
                HStack {
                    Text(tr("Exams","الامتحانات")+" · \(exams)")
                    Spacer()
                    Text(tr("Assignments","الفروض")+" · \(assignments)")
                }.font(face(13,600))
                GeometryReader { g in
                    let gap:CGFloat = exams*assignments > 0 ? 4 : 0
                    HStack(spacing:gap) {
                        if exams > 0 { Capsule().fill(deep).frame(width:(g.size.width-gap)*CGFloat(exams)/CGFloat(max(1,d.count))) }
                        if assignments > 0 { Capsule().fill(Color(hex:0x377b64)) }
                        if d.count == 0 { Capsule().fill(deep.opacity(0.13)) }
                    }
                }.frame(height:7)
            }.padding(.horizontal,20).padding(.top,13).padding(.bottom,17)
        }.foregroundStyle(deep).background(mint).clipShape(RoundedRectangle(cornerRadius:27))
        .onTapGesture { mode = 0; go(.marks,fromBottom:true) }
    }
    private var home:some View {
        VStack(spacing:11) {
            HStack(spacing:8) {
                profile
                circle(store.alerts ? "bell.badge" : "bell",label("alerts")) { open("alerts") }
                theme
            }
            HStack(alignment:.firstTextBaseline) {
                Text(tr("Overview","نظرة عامة")).font(face(28,600)).tracking(ar ? 0 : -1.2)
                Spacer()
                Text(d.year).font(face(13)).foregroundStyle(muted)
            }.padding(.top,5)
            ticket
            HStack(spacing:11) { tile(false); tile(true) }
            HStack {
                Text(tr("Quick access","وصول سريع")).font(face(22,600)).tracking(ar ? 0 : -0.65)
                Spacer()
                Button(tr("Edit","تعديل")) { open("quick") }.font(face(15,600))
            }.padding(.top,13)
            LazyVGrid(columns:[GridItem(.flexible(),spacing:11),GridItem(.flexible())],spacing:10) {
                ForEach(quick.split(separator:",").map(String.init),id:\.self) { key in
                    Button { open(key) } label: {
                        VStack(alignment:.leading,spacing:9) {
                            Image(systemName:symbol(key)).font(.system(size:19)).foregroundStyle(emerald)
                            Text(key == "calculator" ? tr("Calculator","الحاسبة") : key == "archive" ? tr("Transcripts","كشوف النقاط") : label(key)).font(face(16,600)).lineLimit(1).minimumScaleFactor(0.7)
                        }.padding(.horizontal,15).frame(maxWidth:.infinity,minHeight:75,alignment:.leading).background(soft,in:RoundedRectangle(cornerRadius:19))
                    }.buttonStyle(.plain)
                }
            }
            Button { go(.card) } label: {
                Label { Text(Page.card.title).font(face(17,600)) } icon: { Image(systemName:Page.card.icon).foregroundStyle(emerald) }
                    .frame(maxWidth:.infinity,minHeight:52).background(soft,in:Capsule())
            }.buttonStyle(.plain)
        }
    }
    private var marks:some View {
        VStack(spacing:16) {
            HStack {
                heading(page.title)
                circle("chart.bar",label("rewind")) { open("rewind") }
                circle("arrow.counterclockwise",tr("Refresh","تحديث")) { Task { await refresh() } }
            }
            Segments(items:[tr("All","الكل"),tr("Exams","امتحانات"),tr("Assignments","فروض")],selection:$mode)
            VStack(alignment:.leading,spacing:7) {
                Text([label("courses"),tr("Exam grades","علامات الامتحانات"),tr("Assessment","التقييم المستمر")][mode])
                    .font(face(21,600)).padding(.top,10)
                MarkRows(d:d,mode:mode) { entry in
                    selected = entry
                    open(entry.score == nil ? "calculator" : "detail")
                }
            }.id(mode).transition(.opacity.combined(with:.offset(y:14)))
        }
    }
    private func dayIndex(_ row:Entry) -> Int {
        let name = String(row.detail.split(separator:"·").first ?? "").trimmingCharacters(in:.whitespaces).lowercased()
        let days = [["sunday","dimanche","الأحد","الاحد"],["monday","lundi","الإثنين","الاثنين"],["tuesday","mardi","الثلاثاء"],["wednesday","mercredi","الأربعاء","الاربعاء"],["thursday","jeudi","الخميس"],["friday","vendredi","الجمعة"],["saturday","samedi","السبت"]]
        return days.firstIndex(where:{$0.contains(name)}) ?? -1
    }
    private var schedule:some View {
        let today = Calendar.current.component(.weekday,from:Date())-1
        let active = weekday == -1 ? today : weekday
        let first = Calendar.current.date(byAdding:.day,value:-today,to:Date()) ?? Date()
        let days = ar ? ["أحد","إثن","ثلا","أرب","خمي","جمع","سبت"] : ["Sun","Mon","Tue","Wed","Thu","Fri","Sat"]
        let rows = d.schedule.filter { dayIndex($0) == active || (dayIndex($0) < 0 && active == today) }.sorted { $0.value < $1.value }
        return VStack(spacing:18) {
            HStack {
                heading(page.title)
                circle("calendar",label("dates")) { open("dates") }
            }
            HStack {
                Text(first,format:.dateTime.month(.wide).year()).font(face(22,600))
                Spacer()
                if d.schedule.contains(where:{dayIndex($0) == today}) { Button(tr("Today","اليوم")) { weekday = today }.font(face(15,600)) }
            }
            HStack(spacing:4) {
                ForEach(0..<7,id:\.self) { i in
                    let date = Calendar.current.date(byAdding:.day,value:i,to:first) ?? first
                    Button { weekday = i } label: {
                        VStack(spacing:6) {
                            Text(days[i]).font(face(12))
                            Text(date,format:.dateTime.day()).font(face(17,600))
                            Circle().fill(d.schedule.contains(where:{ dayIndex($0) == i }) ? emerald : .clear).frame(width:5,height:5)
                        }.frame(maxWidth:.infinity,minHeight:72)
                            .foregroundStyle(i == active ? deep : ink).background(i == active ? mint : soft,in:Capsule())
                    }.buttonStyle(.plain)
                }
            }.animation(reduce ? nil : .smooth(duration:0.28),value:active)
            if !rows.isEmpty {
                HStack {
                    Text(today == active ? tr("Today","اليوم") : days[active]).font(face(22,600))
                    Spacer()
                    Text("\(rows.count) "+tr(rows.count == 1 ? "class" : "classes","حصص")).font(face(14)).foregroundStyle(muted)
                }
            }
            ForEach(rows) { row in
                HStack(spacing:13) {
                    Text(row.value).font(face(16,600))
                    CourseIcon(name:row.title)
                    VStack(alignment:.leading,spacing:4) {
                        Text(row.title).font(face(17,600))
                        Text(row.detail).font(face(13)).foregroundStyle(muted)
                    }
                    Spacer()
                }.padding(17).overlay(RoundedRectangle(cornerRadius:21).stroke(rule))
            }
            Text(tr("Exam dates","مواعيد الامتحانات")).font(face(22,600)).frame(maxWidth:.infinity,alignment:.leading)
            if let next = d.rows("dates").first(where:{ ($0.date ?? .distantPast) > Date() }),let date = next.date {
                ExamPreview(entry:next,date:date)
            }
            menu("",["dates","refresh"])

        }.onAppear { if store.preview && weekday == -1 { weekday = 0 } }
    }
    private func choice(_ name:String,checked:Bool,action:@escaping ()->Void) -> some View {
        Button {
            sheet = nil
            action()
        } label: {
            HStack { Text(name); Spacer(); if checked { Image(systemName:"checkmark") } }
                .padding(16).background(soft,in:RoundedRectangle(cornerRadius:16))
        }.buttonStyle(.plain)
    }
    private func menuAction(_ key:String) {
        switch key {
        case "refresh": Task { await refresh() }
        case "card": go(.card)
        case "schedule": go(.schedule)
        case "feedback": openURL(URL(string:"mailto:imadfarodz@gmail.com")!)
        default: open(key)
        }
    }
    private func menu(_ title:String,_ keys:[String]) -> some View {
        VStack(alignment:.leading,spacing:8) {
            if !title.isEmpty { Text(title).foregroundStyle(muted).font(face(15)) }
            VStack(spacing:0) {
                ForEach(keys,id:\.self) { key in
                    if key != keys.first { Divider() }
                    if key == "lock" { LockSwitch() } else {
                    Button { menuAction(key) } label: {
                        HStack(spacing:12) {
                            Image(systemName:symbol(key)).font(.system(size:17)).frame(width:33,height:33)
                                .background(soft,in:RoundedRectangle(cornerRadius:10))
                            Text(label(key)).font(face(16,500))
                            Spacer()
                            if key == "language" { Text(tr("English","العربية")).font(face(13)).foregroundStyle(muted) }
                            if key == "appearance" { Text(dark ? tr("Dark","داكن") : tr("Light","فاتح")).font(face(13)).foregroundStyle(muted) }
                            if key == "skins" { Text(Skins.names[min(max(0,skin),7)]).font(face(13)).foregroundStyle(muted) }
                            Image(systemName:"chevron.forward").font(.caption).foregroundStyle(muted)
                        }.frame(minHeight:53).contentShape(Rectangle())
                    }.buttonStyle(.plain)
                    }
                }
            }.padding(.horizontal,14).overlay(RoundedRectangle(cornerRadius:22).stroke(rule))
        }.padding(.top,5)
    }
    private var more:some View {
        Group {
            HStack { heading(page.title); theme }
            profile.padding(15).overlay(RoundedRectangle(cornerRadius:22).stroke(rule))
            menu(tr("Preferences","التفضيلات"),["language","appearance","lock","alerts","quick","skins"] + (Snapshot.widgetInstalled ? ["widget"] : []))
            menu(tr("University","الجامعة"),["other","campus","card","schedule","calculator","archive","rewind","compare"])
            menu(tr("Application","التطبيق"),["feedback","about"])
            signOut
        }
    }
}

struct Segments:View {
    let items:[String]
    @Binding var selection:Int
    @Namespace private var marker
    @Environment(\.accessibilityReduceMotion) var reduce
    var body:some View {
        HStack(spacing:0) {
            ForEach(items.indices,id:\.self) { i in
                Button {
                    withAnimation(reduce ? nil : .timingCurve(0.2,0.77,0.19,1,duration:0.305)) { selection = i }
                } label: {
                    Text(items[i]).font(face(13,600)).lineLimit(1).minimumScaleFactor(0.69)
                        .frame(maxWidth:.infinity,minHeight:38).foregroundStyle(i == selection ? paper : muted)
                        .background { if selection == i { Capsule().fill(ink).matchedGeometryEffect(id:"selected",in:marker) } }
                        .contentShape(Capsule())
                }.buttonStyle(.plain).accessibilityAddTraits(selection == i ? .isSelected : [])
            }
        }.padding(4).background(soft,in:Capsule())
    }
}

struct CourseIcon:View {
    let name:String
    var look:(String,Int,Int) {
        let text = name.lowercased()
        if text.contains("phys") || text.contains("فيز") { return ("atom",0xdcf4ea,0x09694f) }
        if text.contains("alg") || text.contains("جبر") { return ("curlybraces",0xf7ebd9,0x8c5c19) }
        if text.contains("anal") || text.contains("تحل") { return ("function",0xe6ebff,0x395395) }
        if text.contains("elect") { return ("cpu",0xeee5fc,0x683e9b) }
        if text.contains("prog") { return ("chevron.left.forwardslash.chevron.right",0xffe8d6,0x965020) }
        return ("book",0xe6efef,0x155955)
    }
    var body:some View {
        Image(systemName:look.0).font(.system(size:19,weight:.medium))
            .foregroundStyle(Color(hex:look.2)).frame(width:42,height:42)
            .background(Color(hex:look.1),in:RoundedRectangle(cornerRadius:13))
    }
}
private struct MarkRows:View {
    let d:Semester
    let mode:Int
    let select:(Entry)->Void
    func mark(_ item:Entry?) -> some View {
        Text(item?.value.isEmpty == false ? item!.value : "—").font(face(19,600)).monospacedDigit()
            .foregroundStyle((item?.score ?? 10) < 10 ? Color.red : ink)
            .lineLimit(1).minimumScaleFactor(0.65)
    }
    var body:some View {
        let rows = d.listed(mode == 2)
        LazyVStack(spacing:0) {
            if rows.isEmpty { Text(tr("No records available","لا توجد بيانات")).foregroundStyle(muted).padding() }
            if mode == 0 {
                HStack {
                    Spacer()
                    Text(tr("Exam","امتحان")).frame(width:59)
                    Text(tr("Assessment","تقييم")).frame(width:80)
                }.font(face(12)).foregroundStyle(muted)
            }
            ForEach(rows) { row in
                let other = d.assessments.first { $0.title.lowercased() == row.title.lowercased() && ($0.detail == row.detail || row.detail.isEmpty || $0.detail.isEmpty) }
                HStack(spacing:9) {
                    CourseIcon(name:row.title)
                    VStack(alignment:.leading,spacing:3) {
                        Text(row.title).font(face(16,600)).lineLimit(2).minimumScaleFactor(0.8)
                        Text(mode == 0 ? row.detail : row.score == nil ? tr("Not released","غير منشورة") : mode == 1 ? tr("Exam","امتحان") : tr("Assignment","فرض"))
                            .foregroundStyle(muted).font(face(12,400))
                    }
                    Spacer(minLength:0)
                    if mode == 0 {
                        Button { select(row) } label: { mark(row).frame(width:59,height:44) }
                        Button { select(other ?? row) } label: { mark(other).frame(width:70,height:44) }
                    } else {
                        mark(row)
                        Image(systemName:"chevron.forward").font(.caption2).foregroundStyle(muted)
                    }
                }.buttonStyle(.plain).frame(minHeight:64).contentShape(Rectangle())
                    .onTapGesture { if mode != 0 { select(row) } }
                Divider()
            }
        }
    }
}
