import SwiftUI

struct BrandP:Shape {
    var stem = false
    func path(in r:CGRect) -> Path {
        var p = Path()
        func at(_ x:CGFloat,_ y:CGFloat) -> CGPoint { CGPoint(x:x*r.width/48,y:y*r.height/48) }
        if stem {
            p.move(to:at(3,43)); p.addLine(to:at(3,24)); p.addQuadCurve(to:at(6,21),control:at(3,21))
            p.addLine(to:at(21,21)); p.addLine(to:at(6,43)); p.addQuadCurve(to:at(3,43),control:at(3,46))
        } else {
            p.move(to:at(3,18)); p.addLine(to:at(13,5)); p.addLine(to:at(34,5))
            p.addCurve(to:at(43,22),control1:at(42.7,5),control2:at(48,14.7)); p.addLine(to:at(38,29))
            p.addCurve(to:at(26,35),control1:at(35.3,32.9),control2:at(31,35))
            p.addLine(to:at(16,35)); p.addLine(to:at(24,24)); p.addLine(to:at(28,24))
            p.addCurve(to:at(31,18),control1:at(31.4,24),control2:at(33.4,20.8))
        }
        p.closeSubpath()
        return p
    }
}
private struct Trace:View {
    let start:Date
    var body:some View {
        TimelineView(.animation) { clock in
            let p = min(1,max(0,clock.date.timeIntervalSince(start)/0.596))
            let fill = step((p-0.48)/0.22)
            let leave = pow(max(0,(p-0.84)/0.16),2.0)
            ZStack {
                ForEach([true,false],id:\.self) { stem in
                    BrandP(stem:stem).trim(to:CGFloat(min(1,max(0,stem ? p/0.31 : (p-0.14)/0.48))))
                        .stroke(style:StrokeStyle(lineWidth:3.8-2.1*fill,lineCap:.round,lineJoin:.round)).opacity(1-fill)
                    BrandP(stem:stem).fill().opacity(fill)
                }
            }.foregroundStyle(emerald).frame(width:114,height:114).opacity(1-leave).scaleEffect(1-0.16*leave)
        }
    }
}
struct CapBounds:PreferenceKey {
    static var defaultValue:[String:CGRect] = [:]
    static func reduce(value:inout [String:CGRect],nextValue:()->[String:CGRect]) {
        value.merge(nextValue(),uniquingKeysWith:{ _,b in b })
    }
}
extension View {
    func capFrame(_ name:String) -> some View {
        background(GeometryReader { g in Color.clear.preference(key:CapBounds.self,value:[name:g.frame(in:.named("stage"))]) })
    }
}
private struct Flight:View {
    let from:CGRect, to:CGRect, start:Date
    func frame(_ ms:Double,_ size:CGSize) -> some View {
        let u = step(ms/680), k = step((ms-1740)/650), p = min(1,max(0,ms/2390))
        let midX = size.width/2, midY = size.height/2
        let end = min(to.width/440,to.height/376)/max(0.001,min(from.width/440,from.height/376))
        let factor = 1-0.095*u+0.045*pow(sin(.pi*p),2.0)
        let dx = from.midX+(midX-from.midX)*u+(to.midX-midX)*k
        let dy = from.midY+(midY-from.midY)*u+(to.midY-midY)*k-16*sin(.pi*k)
        let check = step((ms-415)/290)*(1-step((ms-1240)/280))
        let pose = HatPose(angle:2 * .pi*step(p),speed:4*p*(1-p),shine:step((ms-310)/1070))
        return ZStack(alignment:.bottom) {
            RadialGradient(colors:[Color(hex:0x79dfad).opacity(0.8),Color(hex:0x1ce28f).opacity(0.33),.clear],
                           center:.center,startRadius:0,endRadius:size.width*0.52)
                .opacity(0.88*step(ms/675)*(1-step((ms-1310)/570)))
            CapArt(pose:pose).frame(width:from.width,height:from.height)
                .scaleEffect(factor+(end-factor)*k).position(x:dx,y:dy)
            Image(systemName:"checkmark").font(.system(size:27,weight:.bold)).foregroundStyle(deep)
                .frame(width:60,height:60).background(mint,in:Circle()).overlay(Circle().stroke(.white,lineWidth:3))
                .scaleEffect(check).opacity(check).padding(.bottom,40)
        }
    }
    var body:some View {
        GeometryReader { g in
            TimelineView(.animation) { clock in frame(1000*clock.date.timeIntervalSince(start),g.size) }
        }.allowsHitTesting(false)
    }
}

struct Root:View {
    @StateObject private var store = Store()
    @AppStorage("arabic") private var ar = false
    @AppStorage("dark") private var dark = false
    @AppStorage("seen") private var seen = false
    @Environment(\.scenePhase) private var phase
    @Environment(\.accessibilityReduceMotion) private var reduce
    @State private var intro:Date?
    @State private var ready = false
    @State private var flight:Date?
    @State private var reveal = false
    @State private var logged = false
    @State private var bounds:[String:CGRect] = [:]
    private var rehearsing:Bool { ProcessInfo.processInfo.arguments.contains("--rehearsal") }
    private var scene:some View {
        GeometryReader { g in
            let diameter = hypot(g.size.width,g.size.height)*1.16
            ZStack {
                paper.ignoresSafeArea()
                if ready && !logged && (!store.preview || rehearsing) {
                    Welcome(store:store,showTour:!seen && !store.saved,leaving:flight != nil)
                        .id(ar).disabled(flight != nil)
                }
                if let d = store.data {
                    Dashboard(d:d,landing:!logged).environmentObject(store)
                        .mask {
                            if logged { Rectangle() }
                            else { Circle().frame(width:diameter,height:diameter).scaleEffect(reveal ? 1 : 0) }
                        }.allowsHitTesting(logged)
                }
                if let start = flight,let source = bounds["start"] {
                    Flight(from:source,to:bounds["end"] ?? source,start:start)
                }
                if let intro { Trace(start:intro) }
            }.frame(width:g.size.width,height:g.size.height)
        }.coordinateSpace(name:"stage")
        .onPreferenceChange(CapBounds.self) { bounds = $0 }
    }
    var body:some View {
        scene.foregroundStyle(ink).font(face(16))
        .environment(\.layoutDirection,ar ? .rightToLeft : .leftToRight)
        .environment(\.locale,Locale(identifier:ar ? "ar" : "en"))
        .preferredColorScheme(dark ? .dark : .light)
        .task {
            if previewPage == "sign-in" { seen = true }
            if previewPage == "arabic" { ar = true }
            if !store.preview && !reduce && !seen && !store.saved {
                intro = Date()
                try? await Task.sleep(for:.milliseconds(540))
                ready = true
                try? await Task.sleep(for:.milliseconds(56))
                intro = nil
            } else { ready = true }
        }
        .task(id:store.data != nil) {
            guard store.data != nil else { logged = false; reveal = false; flight = nil; return }
            if (!store.preview || rehearsing) && !reduce && bounds["start"] != nil {
                flight = Date()
                try? await Task.sleep(for:.milliseconds(1740))
                guard !Task.isCancelled else { return }
                withAnimation(.easeInOut(duration:0.61)) { reveal = true }
                try? await Task.sleep(for:.milliseconds(650))
                guard !Task.isCancelled else { return }
            }
            logged = true
            flight = nil
        }
        .onChange(of:phase) { _,new in
            if new == .background && store.alerts { Alerts.schedule() }
        }.overlay { if phase != .active { paper.ignoresSafeArea() } }
    }
}

private struct Welcome:View {
    @ObservedObject var store:Store
    @State var showTour:Bool
    let leaving:Bool
    @AppStorage("seen") private var seen = false
    @AppStorage("arabic") private var ar = false
    @State private var slide = 0
    @State private var number = ""
    @State private var password = ""
    @State private var visible = false
    @State private var another = false
    @State private var remove = false
    @State private var arrived = false
    @Environment(\.accessibilityReduceMotion) private var reduce
    @FocusState private var focused:Bool
    @State private var unlocking = false
    private var saved:Bool { store.saved && !another && (store.data == nil || unlocking) }
    private var pages:[String] { [
        tr("Get phone notifications for new exam and assessment marks.","تصلك إشعارات على هاتفك عند نشر علامات الامتحانات والتقييم المستمر."),
        tr("See exam and assessment marks side by side for each course.","قارن علامات الامتحان والتقييم المستمر لكل مادة في مكان واحد."),
        tr("Check your exam dates and set a reminder before each one.","راجع مواعيد امتحاناتك واختر وقت التذكير قبل كل امتحان."),
        tr("Keep your student card handy, even without a connection.","افتح بطاقة الطالب دون إنترنت بعد أول مزامنة.")] }
    private var header:some View {
        HStack {
            HStack(spacing:5) {
                ZStack { BrandP().fill(); BrandP(stem:true).fill() }.foregroundStyle(emerald).frame(width:32,height:32)
                Text("PROGRES").font(.custom("ChakraPetch-Bold",size:22))
                Text("PRO").font(.custom("ChakraPetch-Bold",size:16)).foregroundStyle(emerald)
            }.environment(\.layoutDirection,.leftToRight).lineLimit(1).minimumScaleFactor(0.72)
            Spacer()
            Button {
                if another { another = false }
                else { ar.toggle() }
            } label: {
                Text(another ? tr("Back","رجوع") : ar ? "English" : "العربية")
                    .font(.custom(ar ? "ProgresInter-SemiBold" : "IBMPlexSansArabic-SemiBold",size:14))
                    .frame(width:78,height:42).background(tileColor,in:Capsule())
            }.buttonStyle(.plain)
        }.padding(.horizontal,22).padding(.top,10)
        .offset(y:leaving ? -120 : arrived ? 0 : -15).opacity(arrived ? 1 : 0)
        .animation(reduce ? nil : .easeInOut(duration:0.42),value:leaving)
    }
    private var tour:some View {
        VStack(spacing:12) {
            Text(pages[slide]).font(face(17,400)).foregroundStyle(muted).frame(maxWidth:.infinity,minHeight:60,alignment:.topLeading)
                .id(slide).transition(.opacity)
            HStack(spacing:0) {
                ForEach(0..<4,id:\.self) { i in
                    Button { advance(i) } label: {
                        Capsule().fill(i == slide ? emerald : muted.opacity(0.28))
                            .frame(width:i == slide ? 22 : 7,height:7).frame(width:30,height:32)
                    }
                }
            }
            Button { advance(slide+1) } label: {
                Text(slide == 3 ? tr("Sign in","الدخول") : tr("Next","التالي")).font(face(18,600))
                    .frame(maxWidth:.infinity,minHeight:56)
                    .overlay(alignment:.trailing) { if slide != 3 { Image(systemName:"chevron.forward").padding(.horizontal,18) } }
                    .foregroundStyle(.white).background(Color.black,in:Capsule())
            }.buttonStyle(SweepButton())
        }.padding(.horizontal,22).padding(.bottom,18).transition(.move(edge:.bottom).combined(with:.opacity))
    }
    private func advance(_ i:Int) {
        guard i >= 0 && i <= 4 else { return }
        if i < 4 {
            withAnimation(reduce ? nil : .timingCurve(0.2,0.77,0.19,1,duration:0.275)) { slide = i }
        } else {
            seen = true
            withAnimation(reduce ? nil : .timingCurve(0.19,0.82,0.21,1,duration:0.53)) { showTour = false }
        }
    }
    private var credentials:some View {
        VStack(spacing:10) {
            if saved {
                Button { unlocking = true; Task { await store.unlock(); if store.data == nil { unlocking = false } } } label: {
                    VStack(spacing:9) {
                        Image(systemName:"faceid").font(.system(size:48))
                        Text(tr("Open saved account","فتح الحساب المحفوظ")).font(face(17,600))
                    }.frame(maxWidth:.infinity).padding().background(.white.opacity(0.12),in:RoundedRectangle(cornerRadius:22))
                }
                Button(tr("Use another account","استخدام حساب آخر")) { another = true }
                Button(tr("Remove saved account","حذف الحساب المحفوظ")) { remove = true }
            } else {
                HStack {
                    Image(systemName:"person")
                    TextField("",text:$number,prompt:Text(tr("Registration number","رقم التسجيل")).foregroundColor(.white.opacity(0.9))).keyboardType(.numberPad)
                }.fieldShell()
                HStack {
                    Image(systemName:"lock")
                    let hint = Text(tr("Password","كلمة المرور")).foregroundColor(.white.opacity(0.9))
                    if visible { TextField("",text:$password,prompt:hint) }
                    else { SecureField("",text:$password,prompt:hint) }
                    Button { visible.toggle() } label: { Image(systemName:visible ? "eye.slash" : "eye").frame(width:36,height:44) }
                        .accessibilityLabel(visible ? tr("Hide password","إخفاء كلمة المرور") : tr("Show password","إظهار كلمة المرور"))
                }.fieldShell()
                Button {
                    focused = false
                    let n = number.trimmingCharacters(in:.whitespacesAndNewlines),p = password
                    password = ""; visible = false
                    Task { await store.login(n,p) }
                } label: {
                    ZStack {
                        if leaving { Text(tr("Signed in","تم الدخول")) }
                        else if store.busy { LoadingDots() }
                        else { Text(tr("Sign in","الدخول")) }
                    }.font(face(17,600)).frame(maxWidth:.infinity,minHeight:56)
                        .background(Color.white,in:Capsule()).foregroundStyle(deep)
                }.buttonStyle(SweepButton()).disabled(number.isEmpty || password.isEmpty)
            }
            if !store.message.isEmpty && !leaving { Text(store.message).font(face(14)) }
        }.textInputAutocapitalization(.never).autocorrectionDisabled().focused($focused)
        .foregroundStyle(.white).tint(.white).padding(.horizontal,22).padding(.vertical,30)
        .background(Color.pair(0x08614b,0x103f31).ignoresSafeArea(edges:.bottom))
        .background(alignment:.bottom) { Color.pair(0x08614b,0x103f31).frame(height:1).ignoresSafeArea(edges:.bottom) }
        .clipShape(UnevenRoundedRectangle(topLeadingRadius:30,topTrailingRadius:30))
        .offset(y:leaving ? 380 : 0).animation(reduce ? nil : .easeInOut(duration:0.505),value:leaving)
        .transition(.move(edge:.bottom))
    }
    private func picture(_ height:CGFloat) -> some View {
        let h = showTour ? min(228,height*0.55) : min(height,350)
        return VStack(spacing:0) {
            ZStack(alignment:.bottom) {
                Ellipse().fill(pine.opacity(0.13)).frame(width:160,height:17).blur(radius:9)
                    .opacity(leaving ? 0 : 1).padding(.bottom,h*0.08)
                Cap(entrance:true,tour:showTour).frame(height:h).capFrame("start").opacity(leaving ? 0 : 1)
            }
            if showTour {
                TabView(selection:$slide) {
                    ForEach(0..<4,id:\.self) { i in
                        TourArt(index:i).padding(.horizontal,25).tag(i)
                    }
                }.tabViewStyle(.page(indexDisplayMode:.never)).frame(height:min(165,height*0.43))
                .offset(y:-h*0.08).transition(.scale(scale:0.78).combined(with:.opacity))
            }
        }.frame(maxWidth:.infinity).padding(.horizontal,showTour ? 0 : 20)
    }
    var body:some View {
        GeometryReader { geo in
            ScrollView {
                VStack(spacing:0) {
                    header
                    GeometryReader { area in
                        picture(area.size.height).frame(width:area.size.width,height:area.size.height).onTapGesture { focused = false }
                    }.frame(minHeight:showTour ? 206 : 75)
                    Text(tr("Student portal","بوابة الطالب")).font(face(37,700)).tracking(ar ? 0 : -1.8)
                        .lineLimit(1).minimumScaleFactor(0.68).frame(maxWidth:.infinity,alignment:.leading)
                        .padding(.horizontal,22).padding(.bottom,showTour ? 11 : 22)
                        .opacity(leaving ? 0 : 1).offset(y:leaving ? 92 : 0)
                        .animation(reduce ? nil : .easeInOut(duration:0.505),value:leaving)
                    if showTour { tour } else { credentials }
                }.frame(height:max(showTour ? 576 : 460,geo.size.height))
                .disabled(store.busy).animation(reduce ? nil : .smooth(duration:0.3),value:another)
            }.scrollBounceBehavior(.basedOnSize).scrollDismissesKeyboard(.interactively)
            
        }.background(alignment:.bottom) {
            if !showTour && !leaving { Color.pair(0x08614b,0x103f31).frame(height:1).ignoresSafeArea(edges:.bottom) }
        }.onAppear { withAnimation(reduce ? nil : .easeOut(duration:0.42)) { arrived = true } }
        .confirmationDialog(tr("Remove saved account?","حذف الحساب؟"),isPresented:$remove) {
            Button(tr("Remove","حذف"),role:.destructive) { store.logout() }
        }
        .task {
            #if DEBUG && targetEnvironment(simulator)
            if ProcessInfo.processInfo.arguments.contains("--rehearsal") {
                for i in 1...4 {
                    try? await Task.sleep(for:.milliseconds(1120))
                    guard !Task.isCancelled else { return }
                    advance(i)
                }
                try? await Task.sleep(for:.milliseconds(1000))
                guard !Task.isCancelled else { return }
                store.busy = true
                try? await Task.sleep(for:.milliseconds(650))
                guard !Task.isCancelled else { return }
                store.busy = false
                store.preview = true
                store.data = .sample
            }
            #endif
        }
    }
}
private extension View {
    func fieldShell() -> some View {
        font(face(16,400)).padding(.horizontal,16).frame(minHeight:56)
            .background(.white.opacity(0.125),in:RoundedRectangle(cornerRadius:19))
            .overlay(RoundedRectangle(cornerRadius:19).stroke(.white.opacity(0.2)))
    }
}

private struct LoadingDots:View {
    @Environment(\.accessibilityReduceMotion) var reduce
    var body:some View {
        TimelineView(.animation(paused:reduce)) { clock in
            HStack(spacing:6) {
                ForEach(0..<3,id:\.self) { i in
                    let t = clock.date.timeIntervalSinceReferenceDate*7-Double(i)*0.85
                    Circle().frame(width:7,height:7).offset(y:reduce ? 0 : sin(t)*4)
                }
            }
        }
    }
}

private struct TourArt:View {
    let index:Int
    @Environment(\.accessibilityReduceMotion) private var reduce
    @State private var shown = false
    private func course(_ name:String,_ icon:String,_ first:String,_ last:String,_ color:Color) -> some View {
        HStack {
            Image(systemName:icon).frame(width:33,height:33).background(color.opacity(0.14),in:RoundedRectangle(cornerRadius:11)).foregroundStyle(color)
            Text(name).font(face(16,600))
            Spacer()
            Text(first).frame(width:58)
            Text(last).frame(width:74)
        }.lineLimit(1).minimumScaleFactor(0.62).font(face(17,600))
    }
    @ViewBuilder private var art:some View {
        switch index {
        case 0:
            ZStack {
                ForEach(1...2,id:\.self) { i in
                    RoundedRectangle(cornerRadius:24).fill(mint.opacity(0.83/Double(i)))
                        .padding(.horizontal,CGFloat(i)*17).offset(y:CGFloat(i)*10)
                }
                HStack(spacing:14) {
                    Image(systemName:"bell").font(.title2).foregroundStyle(.white).frame(width:52,height:52)
                        .background(Color(hex:0x09694f),in:RoundedRectangle(cornerRadius:17))
                        .overlay(alignment:.topTrailing) { Circle().fill(.orange).frame(width:14,height:14).offset(x:4,y:-4) }
                    VStack(alignment:.leading,spacing:4) {
                        HStack { Text("Progres Pro").foregroundStyle(emerald); Spacer(); Text(tr("now","الآن")).foregroundStyle(muted) }.font(face(13))
                        Text(tr("New exam mark","علامة امتحان جديدة")).font(face(18,600))
                        Text(tr("Physics 2","الفيزياء ٢")).font(face(15)).foregroundStyle(muted)
                    }
                }.padding(16).background(Color.pair(0xe6f6f0,0x183b2e),in:RoundedRectangle(cornerRadius:26))
            }.fixedSize(horizontal:false,vertical:true)
        case 1:
            VStack(spacing:7) {
                HStack {
                    Text(label("courses")).font(face(20,600)); Spacer()
                    Text(tr("Exam","امتحان")).frame(width:58)
                    Text(tr("Assessment","تقييم")).frame(width:74)
                }.font(face(12)).foregroundStyle(muted)
                course(tr("Physics 2","الفيزياء ٢"),"atom","17.50","15.00",emerald)
                Divider()
                course(tr("Analysis","التحليل"),"function","—","14.50",.indigo)
            }.padding(15).background(paper,in:RoundedRectangle(cornerRadius:24)).overlay(RoundedRectangle(cornerRadius:24).stroke(rule))
        case 2:
            HStack(spacing:15) {
                VStack {
                    Text(tr("JAN","جانفي")).font(face(13,600))
                    Text("14").font(face(32,700))
                }.foregroundStyle(deep).frame(width:66,height:77).background(.white,in:RoundedRectangle(cornerRadius:18))
                VStack(alignment:.leading,spacing:4) {
                    Text(tr("Next exam","الامتحان القادم")).font(face(14))
                    Text(tr("Linear algebra","الجبر الخطي")).font(face(18,600))
                    Text("08:00").font(face(16))
                }.foregroundStyle(.white)
                Spacer()
            }.padding(18).background(deep,in:RoundedRectangle(cornerRadius:24))
                .overlay(alignment:.bottomTrailing) { Label(tr("1 hour before","قبل ساعة"),systemImage:"bell").font(face(13)).foregroundStyle(pine).padding(12).background(Color(hex:0xfcefd5),in:Capsule()).offset(y:19) }
        default:
            ZStack {
                RoundedRectangle(cornerRadius:22).fill(mint.opacity(0.7)).rotationEffect(.degrees(-7))
                VStack {
                    HStack {
                        Text(tr("Student card","بطاقة الطالب")).font(face(17,600))
                        Spacer()
                        if let crest = CardArt.crest { Image(uiImage:crest).resizable().frame(width:32,height:32) }
                    }
                    HStack {
                        Image(systemName:"person").font(.title).frame(width:54,height:61).background(mint,in:RoundedRectangle(cornerRadius:10))
                        VStack(alignment:.leading) {
                            ForEach([95,124,65],id:\.self) { w in Capsule().fill(deep.opacity(0.36)).frame(width:CGFloat(w),height:6) }
                        }
                        Spacer()
                    }
                }.foregroundStyle(pine).padding(14).background(Color(hex:0xdff6f3),in:RoundedRectangle(cornerRadius:22)).rotationEffect(.degrees(5))
            }.frame(height:125).padding(.horizontal,24)
            .overlay(alignment:.bottomTrailing) { Label(tr("Offline","دون إنترنت"),systemImage:"checkmark").foregroundStyle(.white).font(face(14)).padding(12).background(Color(hex:0x09694f),in:Capsule()).offset(y:15) }
        }
    }
    var body:some View {
        art.shadow(color:.black.opacity(0.06),radius:6,y:5)
            .scaleEffect(shown || reduce ? 1 : 0.80).offset(y:shown || reduce ? 0 : 28)
            .onAppear { withAnimation(reduce ? nil : .timingCurve(0.19,0.82,0.21,1,duration:0.43)) { shown = true } }
    }
}
private struct SweepButton:ButtonStyle {
    @Environment(\.accessibilityReduceMotion) private var reduce
    @State private var passed = false
    func makeBody(configuration:Configuration) -> some View {
        configuration.label.overlay {
            if !reduce {
                GeometryReader { frame in
                    LinearGradient(colors:[.clear,.white.opacity(0.28),.clear],startPoint:.leading,endPoint:.trailing)
                        .frame(width:frame.size.width*0.34,height:frame.size.height*2)
                        .rotationEffect(.degrees(21)).offset(x:frame.size.width*(passed ? 1.3 : -0.55),y:-frame.size.height/2)
                }.clipShape(Capsule()).allowsHitTesting(false)
            }
        }.scaleEffect(configuration.isPressed && !reduce ? 0.96 : 1)
        .animation(.smooth(duration:0.17),value:configuration.isPressed)
        .onAppear { withAnimation(.easeInOut(duration:0.78).delay(0.45)) { passed = true } }
    }
}
