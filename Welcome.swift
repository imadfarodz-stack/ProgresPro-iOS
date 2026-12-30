import SwiftUI

struct BrandP: Shape {
    func path(in r:CGRect) -> Path {
        var p = Path()
        p.move(to:CGPoint(x:3,y:15))
        p.addLine(to:CGPoint(x:13,y:2))
        p.addLine(to:CGPoint(x:34,y:2))
        p.addCurve(to:CGPoint(x:43,y:19),control1:CGPoint(x:44,y:2),control2:CGPoint(x:48,y:10))
        p.addQuadCurve(to:CGPoint(x:27,y:32),control:CGPoint(x:36,y:32))
        p.addLine(to:CGPoint(x:19,y:32))
        p.addLine(to:CGPoint(x:27,y:21))
        p.addLine(to:CGPoint(x:31,y:21))
        p.addCurve(to:CGPoint(x:30,y:15),control1:CGPoint(x:35,y:21),control2:CGPoint(x:35,y:15))
        p.closeSubpath()
        p.move(to:CGPoint(x:3,y:42))
        p.addLine(to:CGPoint(x:3,y:18))
        p.addLine(to:CGPoint(x:21,y:18))
        p.closeSubpath()
        return p.applying(CGAffineTransform(scaleX:r.width/46,y:r.height/44))
    }
}
struct Root: View {
    @StateObject private var store = Store()
    @AppStorage("arabic") private var ar = false
    @AppStorage("dark") private var dark = false
    @AppStorage("seen") private var seen = false
    @Environment(\.scenePhase) private var phase
    @Environment(\.accessibilityReduceMotion) private var reduce
    @State private var intro = true
    @State private var success = false
    @State private var draw:CGFloat = 0
    @State private var fill = false
    @State private var logged = false
    var body: some View {
        ZStack {
            Color(uiColor:.systemBackground).ignoresSafeArea()
            if intro {
                ZStack {
                    BrandP().trim(from:0,to:draw).stroke(emerald,lineWidth:2)
                    BrandP().fill(emerald).mask {
                        Rectangle().frame(width:180,height:180).rotationEffect(.degrees(-30)).offset(y:fill ? 0 : 160)
                    }
                }.frame(width:86,height:86)
            } else if success {
                ZStack(alignment:.bottom) {
                    RadialGradient(colors:[mint.opacity(0.52),.clear],center:.center,startRadius:0,endRadius:180)
                    Cap(entrance:true)
                    Image(systemName:"checkmark.circle.fill").font(.system(size:40)).foregroundStyle(emerald)
                }.frame(width:300,height:300).transition(.scale(scale:0.82))
            } else if let d = store.data, logged {
                Dashboard(d:d).environmentObject(store).transition(.move(edge:.bottom))
            } else {
                Welcome(store:store,showTour:!seen && !store.saved).id(ar).transition(.move(edge:.bottom))
            }
        }
        .environment(\.layoutDirection,ar ? .rightToLeft : .leftToRight)
        .environment(\.locale,Locale(identifier:ar ? "ar" : "en"))
        .preferredColorScheme(dark ? .dark : .light)
        .animation(reduce ? nil : .smooth(duration:0.38),value:success)
        .animation(reduce ? nil : .smooth(duration:0.34),value:logged)
        .task {
            if previewPage == "sign-in" { seen = true }
            if previewPage == "arabic" { ar = true }
            if store.preview || reduce { logged = store.data != nil; intro = false; return }
            withAnimation(.easeInOut(duration:0.55)) { draw = 1 }
            try? await Task.sleep(for:.milliseconds(540))
            withAnimation(.easeInOut(duration:0.38)) { fill = true }
            try? await Task.sleep(for:.milliseconds(480))
            withAnimation(.smooth(duration:0.3)) { intro = false }
        }
        .task(id:store.data != nil) {
            guard store.data != nil else { logged = false; success = false; return }
            if !store.preview && !reduce {
                success = true
                try? await Task.sleep(for:.milliseconds(1050))
                if Task.isCancelled { return }
            }
            logged = true
            success = false
        }
        .onChange(of:phase) { _,new in
            if new == .background && store.alerts { Alerts.schedule() }
        }
        .overlay { if phase != .active { Color(uiColor:.systemBackground).ignoresSafeArea() } }
    }
}

private struct Welcome:View {
    @ObservedObject var store:Store
    @State var showTour:Bool
    @AppStorage("seen") private var seen = false
    @AppStorage("arabic") private var ar = false
    @State private var slide = 0
    @State private var number = ""
    @State private var password = ""
    @State private var visible = false
    @State private var another = false
    @State private var remove = false
    @Environment(\.accessibilityReduceMotion) private var reduce
    private var pages:[(String,String,String)] { [
        ("bell.badge",tr("Mark alerts","إشعارات العلامات"),tr("Get notified when marks change.","تابع نشر العلامات وتعديلها.")),
        ("chart.bar",tr("Your courses","موادك"),tr("See exams and assessments, including pending marks.","تابع نتائج الامتحانات والتقييم المستمر.")),
        ("person.text.rectangle",tr("Offline student card","بطاقة الطالب دون إنترنت"),tr("Open your saved records without a connection.","افتح سجلاتك المحفوظة دون اتصال.")),
        ("calendar",tr("Exam reminders","تذكير بالامتحانات"),tr("Plan around your next exam.","خطط للامتحان القادم."))] }
    var body:some View {
        GeometryReader { geo in
            ScrollView {
                VStack(spacing:15) {
                    HStack {
                        Text("PROGRES PRO").font(.custom("ChakraPetch-Bold",size:21))
                        Spacer()
                        Button(ar ? "English" : "العربية") { ar.toggle() }
                    }
                    Spacer(minLength:2)
                    Cap(entrance:true).frame(height:min(260,max(150,geo.size.height*0.29)))
                    if showTour {
                        TabView(selection:$slide) {
                            ForEach(0..<4,id:\.self) { i in
                                VStack(spacing:10) {
                                    Image(systemName:pages[i].0).font(.largeTitle).foregroundStyle(emerald)
                                        .symbolEffect(.bounce,value:slide == i)
                                    Text(pages[i].1).font(.title.bold())
                                    Text(pages[i].2).foregroundStyle(.secondary).multilineTextAlignment(.center)
                                }.tag(i)
                            }
                        }.tabViewStyle(.page(indexDisplayMode:.never)).frame(height:185)
                        HStack {
                            ForEach(0..<4,id:\.self) { i in
                                Capsule().fill(i == slide ? emerald : Color.secondary.opacity(0.26)).frame(width:i == slide ? 24 : 7,height:7)
                            }
                        }
                    } else {
                        Text(tr("Welcome back","مرحبًا بعودتك")).font(.largeTitle.bold())
                        if store.saved && !another {
                            Button { Task { await store.unlock() } } label: {
                                VStack(spacing:12) {
                                    Image(systemName:"faceid").font(.system(size:54))
                                    Text(tr("Open saved account","فتح الحساب المحفوظ"))
                                }.frame(maxWidth:.infinity).padding().background(mint.opacity(0.18),in:RoundedRectangle(cornerRadius:22))
                            }
                            Button(tr("Use another account","استخدام حساب آخر")) { another = true }
                            Button(tr("Remove saved account","حذف الحساب المحفوظ"),role:.destructive) { remove = true }
                        } else {
                            TextField(tr("Registration number","رقم التسجيل"),text:$number).keyboardType(.numberPad)
                                .padding().background(.quaternary,in:RoundedRectangle(cornerRadius:18))
                            HStack {
                                if visible { TextField(tr("Password","كلمة المرور"),text:$password) }
                                else { SecureField(tr("Password","كلمة المرور"),text:$password) }
                                Button { visible.toggle() } label: { Image(systemName:visible ? "eye.slash" : "eye") }
                            }.padding().background(.quaternary,in:RoundedRectangle(cornerRadius:18))
                            if store.saved { Button(tr("Back","رجوع")) { another = false } }
                        }
                        if !store.message.isEmpty { Text(store.message).font(.footnote) }
                    }
                    Spacer(minLength:12)
                    if showTour || !store.saved || another {
                        Button {
                            if showTour {
                                if slide < 3 { slide += 1 }
                                else { seen = true; showTour = false }
                            } else {
                                let n = number.trimmingCharacters(in:.whitespacesAndNewlines), p = password
                                password = ""
                                visible = false
                                Task { await store.login(n,p) }
                            }
                        } label: {
                            Group {
                                if store.busy { ProgressView().tint(.white) }
                                else { Text(showTour && slide < 3 ? tr("Next","التالي") : tr("Sign in","تسجيل الدخول")).bold() }
                            }.frame(maxWidth:.infinity,minHeight:56).foregroundStyle(.white)
                            .background(showTour ? Color.black : pine,in:Capsule())
                        }.buttonStyle(SweepButton()).disabled(!showTour && (number.isEmpty || password.isEmpty))
                    }
                }.padding(22).frame(minHeight:geo.size.height)
                .textInputAutocapitalization(.never).autocorrectionDisabled().disabled(store.busy)
                .animation(reduce ? nil : .smooth(duration:0.35),value:slide)
                .animation(reduce ? nil : .smooth(duration:0.38),value:showTour)
                .animation(reduce ? nil : .smooth(duration:0.3),value:another)
            }
        }.confirmationDialog(tr("Remove saved account?","حذف الحساب؟"),isPresented:$remove) {
            Button(tr("Remove","حذف"),role:.destructive) { store.logout() }
        }
    }
}

private struct SweepButton:ButtonStyle {
    @Environment(\.accessibilityReduceMotion) private var reduce
    @State private var passed = false
    func makeBody(configuration:Configuration) -> some View {
        configuration.label.overlay {
            if !reduce {
                GeometryReader { frame in
                    LinearGradient(colors:[.clear,.white.opacity(0.34),.clear],startPoint:.leading,endPoint:.trailing)
                        .frame(width:frame.size.width*0.34,height:frame.size.height*2)
                        .rotationEffect(.degrees(21))
                        .offset(x:frame.size.width*(passed ? 1.3 : -0.55),y:-frame.size.height/2)
                }.clipShape(Capsule()).allowsHitTesting(false)
            }
        }.scaleEffect(configuration.isPressed && !reduce ? 0.96 : 1)
        .animation(.smooth(duration:0.17),value:configuration.isPressed)
        .onAppear { withAnimation(.easeInOut(duration:0.78).delay(0.45)) { passed = true } }
    }
}
