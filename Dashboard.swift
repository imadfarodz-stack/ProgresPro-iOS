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
struct Ticket:Shape {
    func path(in r:CGRect) -> Path {
        var p = RoundedRectangle(cornerRadius:26).path(in:r)
        for x in [r.minX,r.maxX] {
            p.addEllipse(in:CGRect(x:x-8,y:r.height*0.72-8,width:16,height:16))
        }
        return p
    }
}
struct Dashboard:View {
    let d:Semester
    @EnvironmentObject var store:Store
    @Environment(\.accessibilityReduceMotion) var reduce
    @AppStorage("arabic") var ar = false
    @AppStorage("dark") var dark = false
    @AppStorage("quick") var quick = "archive,groups,absence,calculator"
    @Namespace var pill
    @State var page:Page = Page(rawValue:previewPage) ?? .home
    @State var assessment = false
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
                    case .marks:
                        heading(page.title)
                        Picker("",selection:$assessment) {
                            Text(tr("Exam grades","الامتحانات")).tag(false)
                            Text(tr("Assessment","التقييم المستمر")).tag(true)
                        }.pickerStyle(.segmented)
                        Rows(rows:d.listed(assessment),action:{ entry in
                            if entry.score != nil { selected = entry; open("detail") }
                            else { selected = entry; open("calculator") }
                        }).id(assessment).transition(.move(edge:.bottom))
                        service("calculator")
                        service("rewind")
                    case .card: StudentCard(d:d)
                    case .schedule:
                        heading(page.title)
                        service("dates")
                        Rows(rows:d.schedule)
                    case .more:
                        heading(page.title)
                        ForEach(["profile","archive","groups","dates","calculator","rewind","courses","other","skins","settings","about"],id:\.self) { service($0) }
                        signOut
                    }
                }.padding(.horizontal,20).padding(.vertical,14)
                .animation(reduce ? nil : .smooth(duration:0.32),value:assessment)
            }.refreshable { await store.refresh() }
            .id(page).transition(.move(edge:.bottom))
            .clipped()
            HStack(spacing:0) {
                ForEach(Page.allCases,id:\.self) { tab in
                    Button {
                        withAnimation(reduce ? nil : .smooth(duration:0.32)) { page = tab }
                    } label: {
                        HStack(spacing:6) {
                            Image(systemName:tab.icon).font(.system(size:19,weight:.medium))
                            if page == tab { Text(tab.title).font(.footnote.bold()).lineLimit(1).minimumScaleFactor(0.63) }
                        }.frame(maxWidth:.infinity,minHeight:48)
                        .foregroundStyle(page == tab ? pine : .white)
                        .background { if page == tab { Capsule().fill(mint).matchedGeometryEffect(id:"pill",in:pill) } }
                    }.frame(minWidth:page == tab ? 98 : 38)
                    .accessibilityLabel(tab.title).accessibilityAddTraits(page == tab ? .isSelected : [])
                }
            }.padding(6).background(pine,in:Capsule()).padding(.horizontal,10).padding(.vertical,5)
        }
        .sheet(item:$sheet,onDismiss:{selected = nil}) { place in
            NavigationStack {
                Group {
                    switch place.id {
                    case "profile":
                        List {
                            Text(name).font(.title2.bold())
                            Text(d.school)
                            Text(program)
                            Text(d.year)
                            signOut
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
                    case "skins": SkinsView()
                    case "settings","alerts","quick","about": Preferences(key:place.id)
                    case "other":
                        List {
                            ForEach(["years","absence","debts","leave","housing","transport"],id:\.self) { key in
                                NavigationLink(label(key)) { ServiceView(d:store.data ?? d,key:key).navigationTitle(label(key)) }
                            }
                        }
                    default: ServiceView(d:store.data ?? d,key:place.id)
                    }
                }.navigationTitle(label(place.id)).navigationBarTitleDisplayMode(.inline)
                .toolbar { ToolbarItem(placement:.confirmationAction) { Button(tr("Done","تم")) { sheet = nil } } }
            }.environmentObject(store).presentationDetents([.medium,.large]).presentationDragIndicator(.visible)
        }
        .confirmationDialog(tr("Sign out and remove saved records?","تسجيل الخروج وحذف البيانات المحفوظة؟"),isPresented:$confirm,titleVisibility:.visible) {
            Button(tr("Sign out","تسجيل الخروج"),role:.destructive) { store.logout() }
        }
        .onChange(of:ar) { _,_ in if !store.preview { Snapshot.publish(d) } }
        .onAppear {
            if store.preview && previewPage == "assessment" { page = .marks; assessment = true }
            if store.preview && ["rewind","calculator","skins","dates","archive"].contains(previewPage) { open(previewPage) }
        }
    }
    @State private var selected:Entry?
    private var signOut:some View {
        Button(tr("Sign out","تسجيل الخروج"),role:.destructive) {
            if sheet != nil {
                sheet = nil
                Task { try? await Task.sleep(for:.milliseconds(420)); confirm = true }
            } else { confirm = true }
        }.padding()
    }
    func heading(_ title:String) -> some View {
        Text(title).font(.largeTitle.bold()).frame(maxWidth:.infinity,alignment:.leading)
    }
    func service(_ key:String) -> some View {
        Button { open(key) } label: {
            HStack(spacing:14) {
                Image(systemName:symbol(key)).foregroundStyle(emerald)
                Text(label(key)).font(.body.weight(.medium))
                Spacer()
                Image(systemName:"chevron.forward").font(.caption)
            }.padding(.horizontal,16).frame(minHeight:49).background(Color.secondary.opacity(0.09),in:RoundedRectangle(cornerRadius:17))
        }.buttonStyle(.plain)
    }
    func tile(_ cc:Bool) -> some View {
        Button {
            assessment = cc
            withAnimation(reduce ? nil : .smooth(duration:0.35)) { page = .marks }
        } label: {
            VStack(alignment:.leading,spacing:6) {
                HStack {
                    Image(systemName:cc ? "pencil" : "graduationcap")
                    Spacer()
                    Image(systemName:ar ? "arrow.up.left" : "arrow.up.right").font(.caption)
                }.foregroundStyle(emerald)
                Text(cc ? tr("Assessment","التقييم المستمر") : tr("Exam grades","علامات الامتحانات")).font(.subheadline.bold()).lineLimit(1).minimumScaleFactor(0.68)
                Text("\((cc ? d.assessments : d.exams).filter{ !$0.value.isEmpty }.count) " + tr("released","منشورة")).font(.caption).foregroundStyle(.secondary)
            }.padding(14).background(LinearGradient(colors:[mint.opacity(cc ? 0.15 : 0.32),Color.secondary.opacity(0.08)],startPoint:.topLeading,endPoint:.bottomTrailing),in:RoundedRectangle(cornerRadius:21))
        }.buttonStyle(.plain)
    }
    var home:some View {
        Group {
            HStack {
                Button { open("profile") } label: {
                    HStack {
                        if let photo = store.photo {
                            Image(uiImage:photo).resizable().scaledToFill().frame(width:43,height:43).clipShape(Circle())
                        } else {
                            Text(name.split(separator:" ").prefix(2).map{String($0.prefix(1))}.joined()).bold().foregroundStyle(mint).frame(width:43,height:43).background(pine,in:Circle())
                        }
                        VStack(alignment:.leading) {
                            Text(tr("Welcome back","مرحبًا بعودتك")).font(.caption).foregroundStyle(.secondary)
                            Text(name+" ⌄").font(.subheadline.bold()).lineLimit(1)
                        }
                    }
                }.buttonStyle(.plain)
                Spacer()
                Button { open("alerts") } label: { Image(systemName:store.alerts ? "bell.badge" : "bell").frame(width:40,height:40).background(.quaternary,in:Circle()) }
                Button { dark.toggle() } label: { Image(systemName:dark ? "sun.max" : "moon").frame(width:40,height:40).background(.quaternary,in:Circle()) }
            }
            HStack {
                Text(tr("Overview","نظرة عامة")).font(.title.bold())
                Spacer()
                Text(d.year).font(.caption)
            }
            VStack(spacing:0) {
                HStack(spacing:2) {
                    VStack(alignment:.leading,spacing:4) {
                        Text(tr("Released marks","العلامات المنشورة")).font(.subheadline.bold())
                        Text("\(d.count)").font(.system(size:52,weight:.bold)).contentTransition(.numericText()).animation(.smooth,value:d.count)
                        Text(program).font(.footnote).lineLimit(2)
                    }
                    Spacer(minLength:0)
                    Cap(spinning:store.busy,onHold:{ open("skins") }).frame(width:135,height:120)
                }.padding(.horizontal,16).frame(height:144)
                Rectangle().fill(pine.opacity(0.18)).frame(height:1)
                HStack {
                    Text(tr("Exams","الامتحانات")+" · \(d.exams.filter{ !$0.value.isEmpty }.count)")
                    Spacer()
                    Text(tr("Assignments","الفروض")+" · \(d.assessments.filter{ !$0.value.isEmpty }.count)")
                }.font(.footnote.bold()).padding(.horizontal,18).frame(height:55)
            }.foregroundStyle(pine).background(mint).mask(Ticket().fill(style:FillStyle(eoFill:true)).clipped())
            HStack { tile(false); tile(true) }
            HStack {
                Text(tr("Quick access","وصول سريع")).font(.title3.bold())
                Spacer()
                Button(tr("Edit","تعديل")) { open("quick") }
            }
            LazyVGrid(columns:[GridItem(.flexible()),GridItem(.flexible())],spacing:10) {
                ForEach(quick.split(separator:",").map(String.init),id:\.self) { key in
                    Button { open(key) } label: {
                        VStack(alignment:.leading,spacing:8) {
                            Image(systemName:symbol(key)).foregroundStyle(emerald)
                            Text(label(key)).font(.footnote.bold()).lineLimit(1).minimumScaleFactor(0.75)
                        }.padding(14).frame(maxWidth:.infinity,alignment:.leading).background(Color.secondary.opacity(0.09),in:RoundedRectangle(cornerRadius:18))
                    }.buttonStyle(.plain)
                }
            }
            Button { withAnimation { page = .card } } label: {
                Label(tr("Student card","بطاقة الطالب"),systemImage:Page.card.icon).font(.subheadline.bold())
                    .frame(maxWidth:.infinity,minHeight:48).background(Color.secondary.opacity(0.09),in:RoundedRectangle(cornerRadius:18))
            }
        }
    }
}
